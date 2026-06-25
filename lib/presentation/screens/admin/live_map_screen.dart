import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/themes/app_theme.dart';
import '../../../core/utils/gps_validator.dart';
import '../../../domain/entities/attendance_entity.dart';
import '../../providers/admin_provider.dart';

// ═════════════════════════════════════════════════════════════════════════════
// LIVE MAP SCREEN
// Shows today's clock-in locations for all employees on an interactive map.
// Uses flutter_map (OpenStreetMap tiles — no API key required).
// ═════════════════════════════════════════════════════════════════════════════

class LiveMapScreen extends ConsumerStatefulWidget {
  const LiveMapScreen({super.key});

  static const routeName = '/admin/live-map';

  @override
  ConsumerState<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends ConsumerState<LiveMapScreen> {
  final MapController _mapCtrl = MapController();

  /// Factory centre as a LatLng for the map.
  static final LatLng _factoryCentre = LatLng(
    GPSValidator.officeLatitude,
    GPSValidator.officeLongitude,
  );

  AttendanceEntity? _selected;
  bool _showGeofence = true;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(adminAttendanceProvider);

    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      appBar: _buildAppBar(),
      body: switch (state) {
        AdminAttendanceLoading() => const Center(
            child: CircularProgressIndicator(
                color: AppColors.accent, strokeWidth: 2.5)),
        AdminAttendanceError(failure: final f) => _ErrorView(msg: f.message),
        AdminAttendanceLoaded(attendances: final all) =>
          _buildMap(context, all),
      },
    );
  }

  // ── AppBar ─────────────────────────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.darkSurface,
      title: const Text(
        'PETA LIVE ABSENSI',
        style: TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.5,
        ),
      ),
      centerTitle: true,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
        onPressed: () => Navigator.of(context).pop(),
      ),
      actions: [
        // Geofence circle toggle
        IconButton(
          tooltip: _showGeofence ? 'Sembunyikan Geofence' : 'Tampilkan Geofence',
          icon: Icon(
            _showGeofence ? Icons.radar : Icons.radar_outlined,
            color: _showGeofence ? AppColors.accent : Colors.white38,
          ),
          onPressed: () => setState(() => _showGeofence = !_showGeofence),
        ),
        // Recenter
        IconButton(
          tooltip: 'Ke Pusat Pabrik',
          icon: const Icon(Icons.my_location, color: Colors.white),
          onPressed: () => _mapCtrl.move(_factoryCentre, 16),
        ),
        // Refresh
        IconButton(
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh, color: Colors.white),
          onPressed: () => ref.invalidate(adminAttendanceProvider),
        ),
      ],
    );
  }

  // ── Map body ───────────────────────────────────────────────────────────────

  Widget _buildMap(BuildContext context, List<AttendanceEntity> attendances) {
    // Parse clock-in locations from "lat,lng" strings
    final pins = <_MapPin>[];
    for (final a in attendances) {
      final loc = a.checkInLocation;
      if (loc == null || loc.isEmpty) continue;
      final parts = loc.split(',');
      if (parts.length < 2) continue;
      final lat = double.tryParse(parts[0].trim());
      final lng = double.tryParse(parts[1].trim());
      if (lat == null || lng == null) continue;
      pins.add(_MapPin(attendance: a, position: LatLng(lat, lng)));
    }

    final int inArea  = pins.where((p) => _isInGeofence(p.position)).length;
    final int outside = pins.length - inArea;

    return Stack(
      children: [
        // ── FlutterMap ──────────────────────────────────────────────────
        FlutterMap(
          mapController: _mapCtrl,
          options: MapOptions(
            initialCenter: _factoryCentre,
            initialZoom:   15.5,
            minZoom:       10,
            maxZoom:       19,
            onTap: (_, __) => setState(() => _selected = null),
          ),
          children: [
            // OSM tile layer (no API key needed)
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.factory_attendance',
              subdomains: const ['a', 'b', 'c'],
            ),

            // Geofence circle overlay
            if (_showGeofence)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point:       _factoryCentre,
                    radius:      GPSValidator.maxRadiusMeters,
                    useRadiusInMeter: true,
                    color: AppColors.accent.withValues(alpha: 0.08),
                    borderColor: AppColors.accent.withValues(alpha: 0.55),
                    borderStrokeWidth: 2,
                  ),
                ],
              ),

            // Factory centre marker
            MarkerLayer(
              markers: [
                Marker(
                  point:  _factoryCentre,
                  width:  48,
                  height: 48,
                  child: _FactoryCentrePin(),
                ),
              ],
            ),

            // Employee clock-in pins
            MarkerLayer(
              markers: pins.map((p) {
                final isSelected = _selected?.id == p.attendance.id;
                return Marker(
                  point:  p.position,
                  width:  isSelected ? 52 : 40,
                  height: isSelected ? 52 : 40,
                  child: GestureDetector(
                    onTap: () => setState(() => _selected = p.attendance),
                    child: _EmployeePin(
                      attendance: p.attendance,
                      isSelected: isSelected,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),

        // ── Stats bar (top overlay) ──────────────────────────────────────
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: _StatsBar(
            total:   pins.length,
            inArea:  inArea,
            outside: outside,
          ),
        ),

        // ── Selected employee info card (bottom overlay) ─────────────────
        if (_selected != null)
          Positioned(
            bottom: 20,
            left: 16,
            right: 16,
            child: _EmployeeInfoCard(
              attendance: _selected!,
              onDismiss:  () => setState(() => _selected = null),
            ),
          ),

        // ── Empty state if no pins ───────────────────────────────────────
        if (pins.isEmpty)
          Positioned(
            top: 80,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.darkCard.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: const Text(
                  'Belum ada absensi dengan lokasi GPS hari ini',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
      ],
    );
  }

  bool _isInGeofence(LatLng pos) {
    final d = GPSValidator.haversineDistance(
      lat1: pos.latitude,
      lon1: pos.longitude,
      lat2: GPSValidator.officeLatitude,
      lon2: GPSValidator.officeLongitude,
    );
    return d <= GPSValidator.maxRadiusMeters;
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// DATA MODEL
// ═════════════════════════════════════════════════════════════════════════════

class _MapPin {
  const _MapPin({required this.attendance, required this.position});
  final AttendanceEntity attendance;
  final LatLng           position;
}

// ═════════════════════════════════════════════════════════════════════════════
// MAP WIDGETS
// ═════════════════════════════════════════════════════════════════════════════

/// Orange factory building icon at the centre of the geofence.
class _FactoryCentrePin extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.accent,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: 0.5),
            blurRadius: 12,
            spreadRadius: 2,
          ),
        ],
      ),
      child: const Icon(Icons.factory_rounded, color: Colors.white, size: 22),
    );
  }
}

/// Coloured circle pin for each employee's clock-in location.
class _EmployeePin extends StatelessWidget {
  const _EmployeePin({
    required this.attendance,
    required this.isSelected,
  });

  final AttendanceEntity attendance;
  final bool             isSelected;

  @override
  Widget build(BuildContext context) {
    final color = switch (attendance.status) {
      AttendanceStatus.present => AppColors.success,
      AttendanceStatus.late    => AppColors.warning,
      AttendanceStatus.absent  => AppColors.error,
      AttendanceStatus.leave   => AppColors.leave,
      AttendanceStatus.halfDay => AppColors.info,
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: isSelected ? Colors.white : color.withValues(alpha: 0.5),
          width: isSelected ? 3 : 2,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isSelected ? 0.7 : 0.3),
            blurRadius: isSelected ? 16 : 8,
            spreadRadius: isSelected ? 2 : 0,
          ),
        ],
      ),
      child: const Icon(Icons.person_rounded, color: Colors.white, size: 18),
    );
  }
}

/// Top overlay bar showing aggregate stats.
class _StatsBar extends StatelessWidget {
  const _StatsBar({
    required this.total,
    required this.inArea,
    required this.outside,
  });

  final int total, inArea, outside;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.darkBackground.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 10),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _StatPill(label: 'Total',   value: total,   color: AppColors.info),
          _StatDivider(),
          _StatPill(label: 'Di Area', value: inArea,  color: AppColors.success),
          _StatDivider(),
          _StatPill(label: 'Di Luar', value: outside, color: AppColors.error),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value, required this.color});
  final String label;
  final int    value;
  final Color  color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value.toString(),
            style: TextStyle(
              color: color, fontSize: 20, fontWeight: FontWeight.w900,
            )),
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 10)),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 32,
      color: Colors.white.withValues(alpha: 0.12),
    );
  }
}

/// Bottom card shown when an employee pin is tapped.
class _EmployeeInfoCard extends StatelessWidget {
  const _EmployeeInfoCard({
    required this.attendance,
    required this.onDismiss,
  });

  final AttendanceEntity attendance;
  final VoidCallback     onDismiss;

  @override
  Widget build(BuildContext context) {
    final color = switch (attendance.status) {
      AttendanceStatus.present => AppColors.success,
      AttendanceStatus.late    => AppColors.warning,
      AttendanceStatus.absent  => AppColors.error,
      AttendanceStatus.leave   => AppColors.leave,
      AttendanceStatus.halfDay => AppColors.info,
    };

    final label = switch (attendance.status) {
      AttendanceStatus.present => 'HADIR TEPAT WAKTU',
      AttendanceStatus.late    => 'TERLAMBAT',
      AttendanceStatus.absent  => 'BELUM ABSEN',
      AttendanceStatus.leave   => 'IZIN / CUTI',
      AttendanceStatus.halfDay => 'SETENGAH HARI',
    };

    final inTime = attendance.checkInTime != null
        ? DateFormat('HH:mm, d MMM').format(attendance.checkInTime!)
        : '—';
    final outTime = attendance.checkOutTime != null
        ? DateFormat('HH:mm').format(attendance.checkOutTime!)
        : '—';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.person_rounded, color: color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ID: ${attendance.employeeId}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          color: color,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: onDismiss,
                child: const Icon(Icons.close, color: Colors.white38, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _InfoCell(
                  icon:  Icons.login_rounded,
                  label: 'Masuk',
                  value: inTime,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InfoCell(
                  icon:  Icons.logout_rounded,
                  label: 'Keluar',
                  value: outTime,
                  color: AppColors.accent,
                ),
              ),
              if (attendance.workingMinutes != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _InfoCell(
                    icon:  Icons.schedule_rounded,
                    label: 'Durasi',
                    value: '${(attendance.workingMinutes! ~/ 60)}j '
                        '${attendance.workingMinutes! % 60}m',
                    color: AppColors.info,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoCell extends StatelessWidget {
  const _InfoCell({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String   label, value;
  final Color    color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.white38, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.msg});
  final String msg;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: AppColors.error, size: 48),
            const SizedBox(height: 12),
            Text(msg,
                style: const TextStyle(color: Colors.white54, fontSize: 13),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
