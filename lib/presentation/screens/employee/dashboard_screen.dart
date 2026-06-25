import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:intl/intl.dart';

import '../../../core/routes/app_router.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/utils/gps_validator.dart';
import '../../../domain/entities/attendance_entity.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/auth_provider.dart';
import '../face_capture_screen.dart';

// ═════════════════════════════════════════════════════════════════════════════
// EMPLOYEE DASHBOARD SCREEN
// ═════════════════════════════════════════════════════════════════════════════

class EmployeeDashboardScreen extends ConsumerStatefulWidget {
  const EmployeeDashboardScreen({super.key, required this.employeeId});

  static const routeName = '/employee/dashboard';

  final String employeeId;

  @override
  ConsumerState<EmployeeDashboardScreen> createState() =>
      _EmployeeDashboardScreenState();
}

class _EmployeeDashboardScreenState
    extends ConsumerState<EmployeeDashboardScreen>
    with SingleTickerProviderStateMixin, RouteAware {
  late AnimationController _heroCtrl;
  late Animation<double>   _heroFade;

  bool _isActionLoading = false;

  @override
  void initState() {
    super.initState();
    _heroCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
    _heroFade = CurvedAnimation(parent: _heroCtrl, curve: Curves.easeOut);

    // Load today's attendance on first build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(attendanceProvider(widget.employeeId).notifier)
          .loadTodayAttendance();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AppRouter.routeObserver.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void dispose() {
    AppRouter.routeObserver.unsubscribe(this);
    _heroCtrl.dispose();
    super.dispose();
  }

  @override
  void didPopNext() {
    // When popping back to this screen, force refresh the attendance provider
    ref
        .read(attendanceProvider(widget.employeeId).notifier)
        .loadTodayAttendance();
  }

  // ── Clock-in / Clock-out flow ──────────────────────────────────────────────

  Future<void> _startClockIn() async {
    setState(() => _isActionLoading = true);
    try {
      // 1. GPS Validation
      final gpsResult =
          await GPSValidator().validateUserLocation();

      final gpsOk = gpsResult.fold(
        (failure) {
          _showError(failure.message);
          return false;
        },
        (result) {
          if (!result.isInArea) {
            _showError(
              'Anda berada ${result.distanceMeters.toStringAsFixed(0)} m '
              'dari pabrik. Batas: 500 m.',
            );
            return false;
          }
          return true;
        },
      );

      if (!gpsOk || !mounted) return;

      // 2. Face Capture
      final String? photoPath = await Navigator.of(context)
          .pushNamed(FaceCaptureScreen.routeName) as String?;

      if (photoPath == null || !mounted) return;

      // 3. Upload selfie to Firebase Storage (compress → upload → get URL)
      String? photoUrl;
      try {
        final storageService = ref.read(storageServiceProvider);
        photoUrl = await storageService.uploadSelfie(
          employeeId: widget.employeeId,
          file: File(photoPath),
        );
      } catch (e) {
        // Non-fatal: proceed without photo URL if upload fails
        debugPrint('[StorageService] Selfie upload failed: $e');
      }

      // 4. Submit clock-in with the remote download URL
      final locationStr = gpsResult.fold(
        (_) => '0.0,0.0',
        (r) => '${r.latitude},${r.longitude}',
      );

      await ref
          .read(attendanceProvider(widget.employeeId).notifier)
          .checkIn(location: locationStr, photoUrl: photoUrl);

      // 4. Notification
      final authState = ref.read(authProvider);
      final name = authState is Authenticated
          ? authState.employee.fullName
          : 'Karyawan';
      final time = DateFormat('HH:mm').format(DateTime.now());
      await NotificationService.instance.showCheckInSuccess(name, time);

      if (mounted) _showSuccess('Absen masuk berhasil pukul $time');
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _startClockOut(String attendanceId) async {
    setState(() => _isActionLoading = true);
    try {
      // GPS Validation
      final gpsResult = await GPSValidator().validateUserLocation();

      final locationStr = gpsResult.fold(
        (_) => '0.0,0.0',
        (r) => '${r.latitude},${r.longitude}',
      );

      final gpsOk = gpsResult.fold(
        (failure) {
          _showError(failure.message);
          return false;
        },
        (result) {
          if (!result.isInArea) {
            _showError(
              'Anda berada ${result.distanceMeters.toStringAsFixed(0)} m '
              'dari pabrik. Batas: 500 m.',
            );
            return false;
          }
          return true;
        },
      );

      if (!gpsOk || !mounted) return;

      await ref
          .read(attendanceProvider(widget.employeeId).notifier)
          .checkOut(attendanceId: attendanceId, location: locationStr);

      final time = DateFormat('HH:mm').format(DateTime.now());
      final authState = ref.read(authProvider);
      final name = authState is Authenticated
          ? authState.employee.fullName
          : 'Karyawan';

      await NotificationService.instance.showCheckOutSuccess(name, time);
      if (mounted) _showSuccess('Absen keluar berhasil pukul $time');
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showSuccess(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final authState      = ref.watch(authProvider);
    final attendanceState = ref.watch(attendanceProvider(widget.employeeId));
    final employee = authState is Authenticated ? authState.employee : null;

    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      body: FadeTransition(
        opacity: _heroFade,
        child: CustomScrollView(
          slivers: [
            // ── Hero AppBar ───────────────────────────────────────────────
            _buildSliverAppBar(employee?.fullName, employee?.employeeNumber),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Today's date ────────────────────────────────────
                    _DateHeader(),

                    const SizedBox(height: 20),

                    // ── Clock-in/out card ────────────────────────────────
                    _ClockCard(
                      state:        attendanceState,
                      isLoading:    _isActionLoading,
                      onClockIn:    _startClockIn,
                      onClockOut:   _startClockOut,
                    ),

                    const SizedBox(height: 24),

                    // ── Quick actions ────────────────────────────────────
                    _SectionLabel('Aksi Cepat'),
                    const SizedBox(height: 12),
                    _QuickActions(employeeId: widget.employeeId),

                    const SizedBox(height: 24),

                    // ── Status summary ───────────────────────────────────
                    _SectionLabel('Status Hari Ini'),
                    const SizedBox(height: 12),
                    _TodayStatusCard(state: attendanceState),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverAppBar(String? name, String? empNo) {
    return SliverAppBar(
      expandedHeight: 180,
      pinned: true,
      backgroundColor: AppColors.darkSurface,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(gradient: AppColors.heroGradient),
          padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                'Selamat Datang,',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 13,
                ),
              ),
              Text(
                name ?? '—',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                empNo ?? '',
                style: TextStyle(
                  color: AppColors.accentLight.withValues(alpha: 0.85),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.person_outline, color: Colors.white),
          onPressed: () {
            final authState = ref.read(authProvider);
            if (authState is Authenticated) {
              Navigator.of(context).pushNamed(
                Routes.empProfile,
                arguments: authState.employee,
              );
            }
          },
        ),
        IconButton(
          icon: const Icon(Icons.logout_rounded, color: Colors.white),
          onPressed: () async {
            await ref.read(authProvider.notifier).logout();
            AppRouter.pushAndClearStack(Routes.login);
          },
        ),
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// CHILD WIDGETS
// ═════════════════════════════════════════════════════════════════════════════

class _DateHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_today_rounded,
                  color: AppColors.accent, size: 14),
              const SizedBox(width: 6),
              Text(
                DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(now),
                style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

// ── Clock Card ─────────────────────────────────────────────────────────────

class _ClockCard extends StatelessWidget {
  const _ClockCard({
    required this.state,
    required this.isLoading,
    required this.onClockIn,
    required this.onClockOut,
  });

  final AttendanceState state;
  final bool            isLoading;
  final VoidCallback    onClockIn;
  final void Function(String attendanceId) onClockOut;

  @override
  Widget build(BuildContext context) {
    AttendanceEntity? attendance;
    if (state is AttendanceLoaded) {
      attendance = (state as AttendanceLoaded).attendance;
    }

    final hasCheckedIn  = attendance?.hasCheckedIn  ?? false;
    final hasCheckedOut = attendance?.hasCheckedOut ?? false;
    final isComplete    = attendance?.isComplete    ?? false;
    final isLeave       = attendance?.status == AttendanceStatus.leave;

    final Color accentColor = isLeave
        ? AppColors.leave
        : isComplete
            ? AppColors.success
            : hasCheckedIn
                ? AppColors.warning
                : AppColors.accent;


    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accentColor.withValues(alpha: 0.18),
            accentColor.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accentColor.withValues(alpha: 0.3), width: 1.5),
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          // ── Time display ─────────────────────────────────────────────
          _LiveClock(color: accentColor),

          const SizedBox(height: 16),

          // ── Status row ───────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _TimeChip(
                label: 'Masuk',
                time: attendance?.checkInTime != null
                    ? DateFormat('HH:mm').format(attendance!.checkInTime!)
                    : '--:--',
                icon: Icons.login_rounded,
                color: AppColors.success,
              ),
              Container(
                width: 1, height: 36,
                color: Colors.white.withValues(alpha: 0.1),
              ),
              _TimeChip(
                label: 'Keluar',
                time: attendance?.checkOutTime != null
                    ? DateFormat('HH:mm').format(attendance!.checkOutTime!)
                    : '--:--',
                icon: Icons.logout_rounded,
                color: AppColors.accent,
              ),
            ],
          ),

          const SizedBox(height: 22),

          // ── Action button ─────────────────────────────────────────────
          if (state is AttendanceLoading || isLoading)
            const CircularProgressIndicator(
                color: AppColors.accent, strokeWidth: 2.5)
          else if (state is AttendanceError)
            _ActionButton(
              label: 'MUAT ULANG',
              icon:  Icons.refresh,
              color: AppColors.error,
              onTap: () {},
            )
          else if (isLeave)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.leave.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: AppColors.leave.withValues(alpha: 0.3)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.event_busy_rounded,
                      color: AppColors.leave, size: 18),
                  SizedBox(width: 8),
                  Text('ANDA SEDANG IZIN / CUTI',
                      style: TextStyle(
                        color: AppColors.leave,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      )),
                ],
              ),
            )
          else if (!hasCheckedIn)
            _ActionButton(
              label: 'ABSEN MASUK',
              icon:  Icons.fingerprint_rounded,
              color: AppColors.accent,
              onTap: onClockIn,
            )
          else if (!hasCheckedOut)
            _ActionButton(
              label: 'ABSEN KELUAR',
              icon:  Icons.logout_rounded,
              color: AppColors.warning,
              onTap: () => onClockOut(attendance!.id),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.3)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle_rounded,
                      color: AppColors.success, size: 18),
                  SizedBox(width: 8),
                  Text('ABSENSI HARI INI SELESAI',
                      style: TextStyle(
                        color: AppColors.success,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      )),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _LiveClock extends StatefulWidget {
  const _LiveClock({required this.color});
  final Color color;

  @override
  State<_LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<_LiveClock> {
  late final _ticker = Stream.periodic(const Duration(seconds: 1));
  late final _sub = _ticker.listen((_) {
    if (mounted) setState(() {});
  });

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      DateFormat('HH:mm:ss').format(DateTime.now()),
      style: AppTextStyles.kpiValue.copyWith(
        color:    widget.color,
        fontSize: 44,
        fontWeight: FontWeight.w900,
        letterSpacing: 2,
      ),
    );
  }
}

class _TimeChip extends StatelessWidget {
  const _TimeChip({
    required this.label,
    required this.time,
    required this.icon,
    required this.color,
  });

  final String   label, time;
  final IconData icon;
  final Color    color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(height: 4),
        Text(time,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            )),
        Text(label,
            style: const TextStyle(color: Colors.white38, fontSize: 11)),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String   label;
  final IconData icon;
  final Color    color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 20),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14)),
          textStyle: AppTextStyles.button,
          elevation: 0,
          shadowColor: color.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}

// ── Quick Actions ──────────────────────────────────────────────────────────

class _QuickActions extends ConsumerWidget {
  const _QuickActions({required this.employeeId});
  final String employeeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = [
      _QA('Riwayat\nAbsensi', Icons.history_rounded,         AppColors.info,
          () => Navigator.of(context).pushNamed(Routes.empHistory, arguments: employeeId)),
      _QA('Ajukan\nIzin',     Icons.event_note_rounded,      AppColors.warning,
          () => Navigator.of(context).pushNamed(Routes.leaveRequest, arguments: employeeId)),
      _QA('Riwayat\nIzin',    Icons.assignment_turned_in_rounded, AppColors.leave,
          () => Navigator.of(context).pushNamed(Routes.leaveHistory, arguments: employeeId)),
      _QA('Profil\nSaya',     Icons.badge_rounded,            AppColors.accent,
          () {
            final authState = ref.read(authProvider);
            if (authState is Authenticated) {
              Navigator.of(context).pushNamed(
                Routes.empProfile,
                arguments: authState.employee,
              );
            }
          }),
    ];

    return Row(
      children: actions.map((a) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: GestureDetector(
            onTap: a.onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              decoration: BoxDecoration(
                color: a.color.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: a.color.withValues(alpha: 0.2)),
              ),
              child: Column(
                children: [
                  Icon(a.icon, color: a.color, size: 24),
                  const SizedBox(height: 8),
                  Text(
                    a.label,
                    style: TextStyle(
                      color: a.color,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      )).toList(),
    );
  }
}

class _QA {
  const _QA(this.label, this.icon, this.color, this.onTap);
  final String   label;
  final IconData icon;
  final Color    color;
  final VoidCallback onTap;
}

// ── Today Status Card ─────────────────────────────────────────────────────

class _TodayStatusCard extends StatelessWidget {
  const _TodayStatusCard({required this.state});
  final AttendanceState state;

  @override
  Widget build(BuildContext context) {
    if (state is! AttendanceLoaded) {
      return const SizedBox.shrink();
    }

    final attendance = (state as AttendanceLoaded).attendance;
    if (attendance == null) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.darkCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: const Text(
          'Belum ada data absensi hari ini.',
          style: TextStyle(color: Colors.white54, fontSize: 13),
          textAlign: TextAlign.center,
        ),
      );
    }

    final statusColor = switch (attendance.status) {
      AttendanceStatus.present => AppColors.success,
      AttendanceStatus.late    => AppColors.warning,
      AttendanceStatus.absent  => AppColors.error,
      AttendanceStatus.leave   => AppColors.leave,
      AttendanceStatus.halfDay => AppColors.info,
    };

    final statusLabel = switch (attendance.status) {
      AttendanceStatus.present => 'HADIR TEPAT WAKTU',
      AttendanceStatus.late    => 'TERLAMBAT',
      AttendanceStatus.absent  => 'TIDAK HADIR',
      AttendanceStatus.leave   => 'IZIN / CUTI',
      AttendanceStatus.halfDay => 'SETENGAH HARI',
    };

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: statusColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color:  statusColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.info_outline_rounded, color: statusColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    )),
                if (attendance.workingMinutes != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Durasi kerja: ${attendance.workingMinutes! ~/ 60}j '
                    '${attendance.workingMinutes! % 60}m',
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
