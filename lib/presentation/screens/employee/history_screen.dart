import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../core/themes/app_theme.dart';
import '../../../domain/entities/attendance_entity.dart';
import '../../providers/attendance_provider.dart';
import '../../widgets/attendance_detail_dialog.dart';

// ═════════════════════════════════════════════════════════════════════════════
// HISTORY SCREEN
// Chronological attendance list with status filter tabs.
// ═════════════════════════════════════════════════════════════════════════════

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key, required this.employeeId});

  static const routeName = '/employee/history';

  final String employeeId;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  static const _filters = [
    _Filter('Semua',        null),
    _Filter('Hadir',        AttendanceStatus.present),
    _Filter('Terlambat',    AttendanceStatus.late),
    _Filter('Izin',         AttendanceStatus.leave),
    _Filter('Tidak Hadir',  AttendanceStatus.absent),
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _filters.length, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncAttendances = ref.watch(employeeAttendanceStreamProvider(widget.employeeId));

    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      appBar: AppBar(
        backgroundColor: AppColors.darkSurface,
        title: const Text(
          'RIWAYAT ABSENSI',
          style: TextStyle(
            color:       Colors.white,
            fontSize:    15,
            fontWeight:  FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.white, size: 18),
          onPressed: () => Navigator.of(context).pop(),
        ),
        bottom: TabBar(
          controller:         _tabs,
          isScrollable:       true,
          indicatorColor:     AppColors.accent,
          indicatorWeight:    3,
          labelColor:         AppColors.accent,
          unselectedLabelColor: Colors.white38,
          labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          tabs: _filters
              .map((f) => Tab(text: f.label))
              .toList(),
        ),
      ),
      body: asyncAttendances.when(
        loading: () => const Center(
            child: CircularProgressIndicator(
                color: AppColors.accent, strokeWidth: 2.5)),
        error: (error, stack) => _ErrorView(msg: error.toString()),
        data: (all) => TabBarView(
            controller: _tabs,
            children: _filters.map((filter) {
              final records = all
                  .where((a) =>
                      filter.status == null ||
                      a.status == filter.status)
                  .toList()
                ..sort((a, b) => b.date.compareTo(a.date));

              return _RecordList(
                records: records,
                emptyLabel: 'Tidak ada data ${filter.label.toLowerCase()}',
              );
            }).toList(),
          ),
      ),
    );
  }
}

// ── Record list ───────────────────────────────────────────────────────────────

class _RecordList extends StatelessWidget {
  const _RecordList({required this.records, required this.emptyLabel});

  final List<AttendanceEntity> records;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_rounded, color: Colors.white24, size: 56),
            const SizedBox(height: 12),
            Text(emptyLabel,
                style: const TextStyle(color: Colors.white38, fontSize: 13)),
          ],
        ),
      );
    }

    // Group by month
    final Map<String, List<AttendanceEntity>> grouped = {};
    for (final r in records) {
      final key = DateFormat('MMMM yyyy', 'id_ID').format(r.date);
      grouped.putIfAbsent(key, () => []).add(r);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: grouped.entries.map((entry) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Month header
            Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 8),
              child: Text(
                entry.key,
                style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            ...entry.value.map((r) => _RecordTile(record: r)),
          ],
        );
      }).toList(),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record});
  final AttendanceEntity record;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(record.status);
    final label = _statusLabel(record.status);

    final inTime  = record.checkInTime  != null
        ? DateFormat('HH:mm').format(record.checkInTime!)  : '--:--';
    final outTime = record.checkOutTime != null
        ? DateFormat('HH:mm').format(record.checkOutTime!) : '--:--';

    return GestureDetector(
      onTap: () => showAttendanceDetailDialog(context, record),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.darkCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
        children: [
          // Date column
          Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                DateFormat('d').format(record.date),
                style: TextStyle(
                  color: color,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                DateFormat('EEE', 'id_ID').format(record.date).toUpperCase(),
                style: const TextStyle(
                    color: Colors.white38, fontSize: 10, fontWeight: FontWeight.w700),
              ),
            ],
          ),

          Container(
            margin: const EdgeInsets.symmetric(horizontal: 14),
            width: 1,
            height: 40,
            color: Colors.white.withValues(alpha: 0.08),
          ),

          // Selfie photo if present
          if (record.photoUrl != null && record.photoUrl!.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CachedNetworkImage(
                imageUrl: record.photoUrl!,
                width: 40,
                height: 40,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  width: 40,
                  height: 40,
                  color: Colors.white.withValues(alpha: 0.04),
                  child: const Center(
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white30),
                      ),
                    ),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  width: 40,
                  height: 40,
                  color: Colors.white.withValues(alpha: 0.04),
                  child: const Icon(Icons.error_outline, size: 16, color: Colors.white24),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _SmallChip(
                        label: '▶ $inTime', color: AppColors.success),
                    const SizedBox(width: 6),
                    _SmallChip(
                        label: '◀ $outTime', color: AppColors.accent),
                  ],
                ),
                const SizedBox(height: 4),
                if (record.workingMinutes != null)
                  Text(
                    'Durasi: ${record.workingMinutes! ~/ 60}j '
                    '${record.workingMinutes! % 60}m',
                    style: const TextStyle(
                        color: Colors.white38, fontSize: 10),
                  ),
              ],
            ),
          ),

          // Status badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 9,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

  Color _statusColor(AttendanceStatus s) => switch (s) {
    AttendanceStatus.present => AppColors.success,
    AttendanceStatus.late    => AppColors.warning,
    AttendanceStatus.absent  => AppColors.error,
    AttendanceStatus.leave   => AppColors.leave,
    AttendanceStatus.halfDay => AppColors.info,
  };

  String _statusLabel(AttendanceStatus s) => switch (s) {
    AttendanceStatus.present => 'HADIR',
    AttendanceStatus.late    => 'TERLAMBAT',
    AttendanceStatus.absent  => 'ABSEN',
    AttendanceStatus.leave   => 'IZIN',
    AttendanceStatus.halfDay => '½ HARI',
  };
}

class _SmallChip extends StatelessWidget {
  const _SmallChip({required this.label, required this.color});
  final String label;
  final Color  color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label,
          style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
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

// ── Filter helper ─────────────────────────────────────────────────────────────

class _Filter {
  const _Filter(this.label, this.status);
  final String           label;
  final AttendanceStatus? status;
}
