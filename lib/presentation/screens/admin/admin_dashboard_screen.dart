import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/firestore_paths.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/utils/csv_exporter.dart';
import '../../../core/routes/app_router.dart';
import '../../../domain/entities/attendance_entity.dart';
import '../../../domain/entities/employee_entity.dart';
import '../../../domain/entities/leave_entity.dart';
import '../../../domain/repositories/leave_repository.dart';
import '../../providers/admin_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/leave_provider.dart';
import '../../widgets/admin_employee_form_dialog.dart';
import '../../widgets/attendance_detail_dialog.dart';
import 'live_map_screen.dart';

// ═════════════════════════════════════════════════════════════════════════════
// ADMIN DASHBOARD SCREEN
// ═════════════════════════════════════════════════════════════════════════════

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  static const routeName = '/admin/dashboard';

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _tabs.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  // ── Export action ──────────────────────────────────────────────────────────

  Future<void> _exportCsv() async {
    setState(() => _exporting = true);
    try {
      final attendances = ref.read(adminAttendanceProvider);
      final rows = attendances is AdminAttendanceLoaded
          ? attendances.attendances
          : <AttendanceEntity>[];

      final result = await CsvExporter.exportAttendance(rows);
      result.fold(
        (failure) => _showSnack(failure.message, isError: true),
        (path)    => _showSnack('File disimpan: $path'),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      appBar: _buildAppBar(),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _KpiTab(),
          _AttendanceListTab(),
          _EmployeeTab(),
          _LeaveRequestsTab(),
        ],
      ),
      floatingActionButton: _tabs.index == 2
          ? FloatingActionButton(
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.white,
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => const AdminEmployeeFormDialog(),
                );
              },
              child: const Icon(Icons.person_add_alt_1_rounded),
            )
          : null,
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.darkSurface,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('ADMIN PANEL',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              )),
          Text(
            DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(DateTime.now()),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: 11,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
      actions: [
        // Live Map button
        IconButton(
          tooltip: 'Peta Live',
          icon: const Icon(Icons.map_outlined, color: Colors.white),
          onPressed: () => Navigator.of(context).pushNamed(LiveMapScreen.routeName),
        ),
        // Export CSV
        _exporting
            ? const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.accent,
                  ),
                ),
              )
            : IconButton(
                tooltip: 'Ekspor CSV',
                icon: const Icon(Icons.download_rounded, color: Colors.white),
                onPressed: _exportCsv,
              ),
        // Logout button
        IconButton(
          tooltip: 'Keluar',
          icon: const Icon(Icons.logout_rounded, color: AppColors.error),
          onPressed: () async {
            await ref.read(authProvider.notifier).logout();
            AppRouter.pushAndClearStack(Routes.login);
          },
        ),
      ],
      bottom: TabBar(
        controller: _tabs,
        indicatorColor: AppColors.accent,
        indicatorWeight: 3,
        labelColor: AppColors.accent,
        unselectedLabelColor: Colors.white38,
        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        tabs: const [
          Tab(icon: Icon(Icons.analytics_outlined, size: 20), text: 'KPI'),
          Tab(icon: Icon(Icons.list_alt_outlined,   size: 20), text: 'Absensi'),
          Tab(icon: Icon(Icons.people_outline,      size: 20), text: 'Karyawan'),
          Tab(icon: Icon(Icons.event_note_rounded,  size: 20), text: 'Izin'),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// TAB 1 – KPI CHARTS
// ═════════════════════════════════════════════════════════════════════════════

class _KpiTab extends ConsumerWidget {
  const _KpiTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todayAsync = ref.watch(todayAttendancesProvider);
    final empAsync   = ref.watch(allEmployeesProvider);
    final weekAsync  = ref.watch(weeklyAttendanceSummaryProvider);

    return todayAsync.when(
      loading: () => const _Loader(),
      error:   (e, _) => _ErrorView(message: e.toString()),
      data: (today) => empAsync.when(
        loading: () => const _Loader(),
        error:   (e, _) => _ErrorView(message: e.toString()),
        data: (employees) {
          final total = employees.length;
          int present = 0;
          int late = 0;

          for (final emp in employees) {
            final matching = today.where(
              (a) => a.employeeId == emp.employeeNumber || a.employeeId == emp.id,
            );
            if (matching.isNotEmpty) {
              final status = matching.first.status;
              if (status == AttendanceStatus.present) {
                present++;
              } else if (status == AttendanceStatus.late) {
                late++;
              }
            }
          }

          final absent = total - (present + late);
          final rate   = total == 0 ? 0.0 : (present + late) / total * 100;

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(todayAttendancesProvider);
              ref.invalidate(allEmployeesProvider);
            },
            color: AppColors.accent,
            backgroundColor: AppColors.darkCard,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ── KPI Cards ────────────────────────────────────────────
                _SectionHeader(title: 'Rekap Hari Ini', subtitle: DateFormat('d MMM yyyy', 'id_ID').format(DateTime.now())),
                const SizedBox(height: 12),
                _KpiGrid(
                  kpis: [
                    _KpiData('Total Karyawan', total.toString(),  Icons.people_alt_rounded,       AppColors.info),
                    _KpiData('Tepat Waktu',    present.toString(),Icons.check_circle_rounded,      AppColors.success),
                    _KpiData('Terlambat',      late.toString(),   Icons.timer_rounded,             AppColors.warning),
                    _KpiData('Belum Absen',    absent.toString(), Icons.cancel_rounded,            AppColors.error),
                    _KpiData('Kehadiran',      '${rate.toStringAsFixed(1)}%', Icons.percent_rounded, AppColors.accentLight),
                  ],
                ),

                const SizedBox(height: 28),

                // ── Donut chart ───────────────────────────────────────────
                _SectionHeader(title: 'Distribusi Status', subtitle: 'Hari ini'),
                const SizedBox(height: 12),
                _AttendanceDonut(
                  present: present,
                  late:    late,
                  absent:  absent,
                  total:   total,
                ),

                const SizedBox(height: 28),

                // ── Weekly bar chart ───────────────────────────────────────
                _SectionHeader(title: 'Tren Kehadiran', subtitle: '7 hari terakhir'),
                const SizedBox(height: 12),
                weekAsync.when(
                  loading: () => const _Loader(),
                  error:   (e, _) => _ErrorView(message: e.toString()),
                  data:    (summary) => _WeeklyBarChart(summary: summary),
                ),

                const SizedBox(height: 28),

                // ── Recent activity feed ───────────────────────────────────
                _SectionHeader(title: 'Aktivitas Terbaru', subtitle: ''),
                const SizedBox(height: 8),
                ...today
                    .take(8)
                    .map((a) => _ActivityTile(attendance: a)),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── KPI Grid ─────────────────────────────────────────────────────────────────

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.kpis});
  final List<_KpiData> kpis;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount:   2,
        crossAxisSpacing: 12,
        mainAxisSpacing:  12,
        childAspectRatio: 1.5,
      ),
      itemCount: kpis.length,
      itemBuilder: (_, i) => _KpiCard(data: kpis[i]),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.data});
  final _KpiData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end:   Alignment.bottomRight,
          colors: [
            data.color.withValues(alpha: 0.18),
            data.color.withValues(alpha: 0.06),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: data.color.withValues(alpha: 0.25), width: 1),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: data.color.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(data.icon, color: data.color, size: 18),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.value,
                style: AppTextStyles.kpiValue.copyWith(color: data.color),
              ),
              Text(
                data.label,
                style: AppTextStyles.labelSmall.copyWith(
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KpiData {
  const _KpiData(this.label, this.value, this.icon, this.color);
  final String   label, value;
  final IconData icon;
  final Color    color;
}

// ── Donut chart ───────────────────────────────────────────────────────────────

class _AttendanceDonut extends StatefulWidget {
  const _AttendanceDonut({
    required this.present,
    required this.late,
    required this.absent,
    required this.total,
  });

  final int present, late, absent, total;

  @override
  State<_AttendanceDonut> createState() => _AttendanceDonutState();
}

class _AttendanceDonutState extends State<_AttendanceDonut> {
  int _touchedIdx = -1;

  @override
  Widget build(BuildContext context) {
    final isEmpty = widget.total == 0;

    return Container(
      height: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: isEmpty
          ? const Center(
              child: Text('Belum ada data hari ini',
                  style: TextStyle(color: Colors.white38)))
          : Row(
              children: [
                // Pie chart
                Expanded(
                  flex: 5,
                  child: PieChart(
                    PieChartData(
                      pieTouchData: PieTouchData(
                        touchCallback: (event, response) {
                          setState(() {
                            _touchedIdx = (event.isInterestedForInteractions &&
                                    response?.touchedSection != null)
                                ? response!.touchedSection!.touchedSectionIndex
                                : -1;
                          });
                        },
                      ),
                      startDegreeOffset: -90,
                      borderData: FlBorderData(show: false),
                      sectionsSpace: 3,
                      centerSpaceRadius: 50,
                      sections: [
                        _section('Hadir',   widget.present, AppColors.success, 0),
                        _section('Terlambat', widget.late,  AppColors.warning, 1),
                        _section('Absen',   widget.absent,  AppColors.error,   2),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Legend
                Expanded(
                  flex: 4,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _LegendItem('Hadir',     widget.present, AppColors.success),
                      const SizedBox(height: 10),
                      _LegendItem('Terlambat', widget.late,    AppColors.warning),
                      const SizedBox(height: 10),
                      _LegendItem('Belum Absen', widget.absent, AppColors.error),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  PieChartSectionData _section(
      String label, int value, Color color, int idx) {
    final isTouched = idx == _touchedIdx;
    final double pct = widget.total == 0 ? 0 : value / widget.total * 100;

    return PieChartSectionData(
      value:    value.toDouble(),
      color:    color,
      radius:   isTouched ? 58 : 50,
      showTitle: true,
      title:    '${pct.toStringAsFixed(0)}%',
      titleStyle: TextStyle(
        color: Colors.white,
        fontSize: isTouched ? 14 : 11,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem(this.label, this.value, this.color);
  final String label;
  final int    value;
  final Color  color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 12, height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ),
        Text(value.toString(),
            style: TextStyle(
              color: color, fontSize: 13, fontWeight: FontWeight.w800,
            )),
      ],
    );
  }
}

// ── Weekly bar chart ──────────────────────────────────────────────────────────

class _WeeklyBarChart extends StatelessWidget {
  const _WeeklyBarChart({required this.summary});
  final List<WeeklyDaySummary> summary;

  @override
  Widget build(BuildContext context) {
    if (summary.isEmpty) {
      return Container(
        height: 220,
        decoration: BoxDecoration(
          color: AppColors.darkCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: const Center(
          child: Text('Belum ada data minggu ini',
              style: TextStyle(color: Colors.white38)),
        ),
      );
    }

    return Container(
      height: 240,
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 8),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: _maxY(summary).toDouble() + 2,
          barTouchData: BarTouchData(
            enabled: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => AppColors.darkSurface,
              getTooltipItem: (group, _, rod, rodIdx) {
                final day  = summary[group.x];
                final labels = ['Hadir', 'Terlambat', 'Absen'];
                final colors = [AppColors.success, AppColors.warning, AppColors.error];
                return BarTooltipItem(
                  '${day.dayLabel}\n${labels[rodIdx]}: ${rod.toY.toInt()}',
                  TextStyle(
                    color: colors[rodIdx],
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                );
              },
            ),
          ),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (val, meta) {
                  final idx = val.toInt();
                  if (idx < 0 || idx >= summary.length) return const SizedBox();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      summary[idx].dayLabel,
                      style: const TextStyle(
                        color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (val, _) => Text(
                  val.toInt().toString(),
                  style: const TextStyle(color: Colors.white38, fontSize: 10),
                ),
              ),
            ),
            topTitles:   const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: Colors.white.withValues(alpha: 0.06), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          barGroups: List.generate(summary.length, (i) {
            final day = summary[i];
            return BarChartGroupData(
              x: i,
              barRods: [
                _rod(day.present.toDouble(), AppColors.success),
                _rod(day.late.toDouble(),    AppColors.warning),
                _rod(day.absent.toDouble(),  AppColors.error),
              ],
            );
          }),
        ),
        swapAnimationDuration: const Duration(milliseconds: 400),
        swapAnimationCurve: Curves.easeInOut,
      ),
    );
  }

  BarChartRodData _rod(double y, Color color) {
    return BarChartRodData(
      toY: y,
      color: color,
      width: 8,
      borderRadius: const BorderRadius.only(
        topLeft:  Radius.circular(4),
        topRight: Radius.circular(4),
      ),
      backDrawRodData: BackgroundBarChartRodData(
        show: true,
        toY: 0,
        color: Colors.transparent,
      ),
    );
  }

  int _maxY(List<WeeklyDaySummary> s) {
    int max = 1;
    for (final d in s) {
      final total = d.present + d.late + d.absent;
      if (total > max) max = total;
    }
    return max;
  }
}

// ── Activity feed tile ────────────────────────────────────────────────────────

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({
    required this.attendance,
    this.employeeName,
    this.showDate = false,
  });
  final AttendanceEntity attendance;
  final String? employeeName;
  final bool showDate;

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
      AttendanceStatus.present => 'HADIR',
      AttendanceStatus.late    => 'TERLAMBAT',
      AttendanceStatus.absent  => 'ABSEN',
      AttendanceStatus.leave   => 'IZIN',
      AttendanceStatus.halfDay => 'SETENGAH HARI',
    };

    final timeStr = attendance.checkInTime != null
        ? DateFormat('HH:mm').format(attendance.checkInTime!)
        : '--:--';

    final dateStr = showDate
        ? DateFormat('dd/MM/yy').format(attendance.date)
        : null;

    return GestureDetector(
      onTap: () => showAttendanceDetailDialog(context, attendance, employeeName: employeeName),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.darkCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            Container(
              width: 38, height: 38,
              decoration: BoxDecoration(
                color:  color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.person_rounded, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    employeeName ?? 'ID: ${attendance.employeeId}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    dateStr != null
                        ? '$dateStr · Masuk: $timeStr'
                        : 'Masuk: $timeStr',
                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: color, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.8,
                ),
              ),
            ),
          ],
        ),
      ),
    );  }
}

// ═════════════════════════════════════════════════════════════════════════════
// TAB 2 – ATTENDANCE LIST
// ═════════════════════════════════════════════════════════════════════════════

class _AttendanceListTab extends ConsumerStatefulWidget {
  const _AttendanceListTab();

  @override
  ConsumerState<_AttendanceListTab> createState() => _AttendanceListTabState();
}

class _AttendanceListTabState extends ConsumerState<_AttendanceListTab> {
  String _search = '';
  DateTimeRange? _dateRange;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(adminAttendanceProvider);
    final empAsync = ref.watch(allEmployeesProvider);
    // Build a map from employeeId/employeeNumber -> fullName for quick lookups
    final nameMap = empAsync.valueOrNull?.fold<Map<String, String>>(
      {},
      (map, emp) {
        map[emp.id] = emp.fullName;
        map[emp.employeeNumber] = emp.fullName;
        return map;
      },
    ) ?? {};

    return switch (state) {
      AdminAttendanceLoading() => const _Loader(),
      AdminAttendanceError(failure: final f) => _ErrorView(message: f.message),
      AdminAttendanceLoaded(attendances: final all) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Cari nama / ID karyawan…',
                        prefixIcon: const Icon(Icons.search, color: Colors.white38),
                        filled: true,
                        fillColor: AppColors.darkCard,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: () async {
                      final range = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                        initialDateRange: _dateRange,
                        builder: (context, child) {
                          return Theme(
                            data: Theme.of(context).copyWith(
                              colorScheme: const ColorScheme.dark(
                                primary: AppColors.accent,
                                onPrimary: Colors.white,
                                surface: AppColors.darkSurface,
                                onSurface: Colors.white,
                              ),
                            ),
                            child: child!,
                          );
                        },
                      );
                      if (range != null) {
                        setState(() => _dateRange = range);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _dateRange != null ? AppColors.accent : AppColors.darkCard,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Icon(
                      _dateRange != null ? Icons.date_range_rounded : Icons.date_range_outlined,
                      color: Colors.white,
                    ),
                  ),
                  if (_dateRange != null) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.clear_rounded, color: AppColors.error),
                      onPressed: () => setState(() => _dateRange = null),
                    ),
                  ],
                ],
              ),
            ),
            if (_dateRange != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    const Icon(Icons.filter_list, color: AppColors.accent, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      'Filter: ${DateFormat('dd/MM/yyyy').format(_dateRange!.start)} - ${DateFormat('dd/MM/yyyy').format(_dateRange!.end)}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Builder(
                builder: (context) {
                  final filtered = all.where((a) {
                    final resolvedName = nameMap[a.employeeId]?.toLowerCase() ?? '';
                    final matchesSearch = _search.isEmpty ||
                        a.employeeId.toLowerCase().contains(_search) ||
                        resolvedName.contains(_search);

                    if (_dateRange == null) return matchesSearch;

                    final start = DateTime(_dateRange!.start.year, _dateRange!.start.month, _dateRange!.start.day);
                    final end = DateTime(_dateRange!.end.year, _dateRange!.end.month, _dateRange!.end.day, 23, 59, 59);
                    return matchesSearch &&
                        (a.date.isAfter(start) || a.date.isAtSameMomentAs(start)) &&
                        (a.date.isBefore(end) || a.date.isAtSameMomentAs(end));
                  }).toList();

                  if (filtered.isEmpty) {
                    return const _EmptyState(
                      message: 'Tidak ada log absensi ditemukan',
                      icon: Icons.assignment_late_outlined,
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) => _ActivityTile(
                      attendance: filtered[i],
                      employeeName: nameMap[filtered[i].employeeId],
                      showDate: true,
                    ),
                  );
                }
              ),
            ),
          ],
        ),
    };
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// TAB 3 – EMPLOYEE LIST
// ═════════════════════════════════════════════════════════════════════════════

class _EmployeeTab extends ConsumerWidget {
  const _EmployeeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(allEmployeesProvider);
    return async.when(
      loading: () => const _Loader(),
      error:   (e, _) => _ErrorView(message: e.toString()),
      data: (emps) => ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: emps.length,
        itemBuilder: (_, i) {
          final emp = emps[i];
          return GestureDetector(
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => AdminEmployeeDetailDialog(employee: emp),
              );
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.darkCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.primaryLight.withValues(alpha: 0.3),
                    child: Text(
                      emp.fullName.isNotEmpty ? emp.fullName[0].toUpperCase() : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(emp.fullName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            )),
                        Text(
                          '${emp.employeeNumber} • ${emp.role.name.toUpperCase()}',
                          style: const TextStyle(color: Colors.white54, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    emp.isActive ? Icons.circle : Icons.circle_outlined,
                    color: emp.isActive ? AppColors.success : AppColors.error,
                    size: 10,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// DETAIL / EDIT ROLE DIALOG FOR EMPLOYEES
// ═════════════════════════════════════════════════════════════════════════════

class AdminEmployeeDetailDialog extends ConsumerStatefulWidget {
  final EmployeeEntity employee;
  const AdminEmployeeDetailDialog({super.key, required this.employee});

  @override
  ConsumerState<AdminEmployeeDetailDialog> createState() => _AdminEmployeeDetailDialogState();
}

class _AdminEmployeeDetailDialogState extends ConsumerState<AdminEmployeeDetailDialog> {
  late EmployeeRole _role;
  late bool _isActive;
  bool _saving = false;

  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _deptCtrl;
  late final TextEditingController _shiftCtrl;

  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _role = widget.employee.role;
    _isActive = widget.employee.isActive;
    _nameCtrl  = TextEditingController(text: widget.employee.fullName);
    _emailCtrl = TextEditingController(text: widget.employee.email ?? '');
    _phoneCtrl = TextEditingController(text: widget.employee.phoneNumber ?? '');
    _deptCtrl  = TextEditingController(text: widget.employee.departmentId);
    _shiftCtrl = TextEditingController(text: widget.employee.shiftId);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _deptCtrl.dispose();
    _shiftCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.darkSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Detail & Edit Karyawan',
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildIdChip('ID Karyawan', widget.employee.employeeNumber),
                const SizedBox(height: 14),
                _buildField('Nama Lengkap', _nameCtrl, Icons.person_rounded),
                const SizedBox(height: 10),
                _buildField('Email', _emailCtrl, Icons.email_rounded,
                    inputType: TextInputType.emailAddress),
                const SizedBox(height: 10),
                _buildField('Telepon', _phoneCtrl, Icons.phone_rounded,
                    inputType: TextInputType.phone, required: false),
                const SizedBox(height: 10),
                _buildField('Department ID', _deptCtrl, Icons.domain_rounded),
                const SizedBox(height: 10),
                _buildField('Shift ID', _shiftCtrl, Icons.schedule_rounded),
                const SizedBox(height: 14),
                DropdownButtonFormField<EmployeeRole>(
                  initialValue: _role,
                  dropdownColor: AppColors.darkCard,
                  decoration: const InputDecoration(
                    labelText: 'Role',
                    labelStyle: TextStyle(color: Colors.white70),
                    enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: Colors.white30)),
                    focusedBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: AppColors.accent)),
                    prefixIcon:
                        Icon(Icons.badge_rounded, color: AppColors.accent, size: 18),
                  ),
                  style: const TextStyle(color: Colors.white),
                  items: EmployeeRole.values.map((r) {
                    return DropdownMenuItem(
                      value: r,
                      child: Text(r.name.toUpperCase(),
                          style: const TextStyle(color: Colors.white)),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _role = val);
                  },
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Status Aktif',
                        style: TextStyle(color: Colors.white)),
                    Switch(
                      value: _isActive,
                      activeThumbColor: AppColors.accent,
                      onChanged: (val) => setState(() => _isActive = val),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal', style: TextStyle(color: Colors.white70)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.accent,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: _saving
              ? null
              : () async {
                  if (!(_formKey.currentState?.validate() ?? false)) return;
                  setState(() => _saving = true);
                  final result = await ref
                      .read(adminEmployeeProvider.notifier)
                      .updateEmployee(
                    employeeId: widget.employee.id,
                    data: {
                      'fullName': _nameCtrl.text.trim(),
                      'email': _emailCtrl.text.trim(),
                      'phoneNumber': _phoneCtrl.text.trim().isEmpty
                          ? null
                          : _phoneCtrl.text.trim(),
                      'departmentId': _deptCtrl.text.trim(),
                      'shiftId': _shiftCtrl.text.trim(),
                      'role': _role.name,
                      'isActive': _isActive,
                    },
                  );
                  if (mounted) {
                    result.fold(
                      (failure) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Gagal menyimpan: ${failure.message}'),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      },
                      (_) {
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Profil karyawan berhasil diperbarui'),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      },
                    );
                    setState(() => _saving = false);
                  }
                },
          child: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
              : const Text('Simpan',
                  style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }

  Widget _buildIdChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Text('$label: ',
              style: const TextStyle(color: Colors.white54, fontSize: 12)),
          Text(value,
              style: const TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.bold,
                  fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildField(
    String label,
    TextEditingController ctrl,
    IconData icon, {
    TextInputType inputType = TextInputType.text,
    bool required = true,
  }) {
    return TextFormField(
      controller: ctrl,
      keyboardType: inputType,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
        prefixIcon: Icon(icon, color: AppColors.accent, size: 18),
        filled: true,
        fillColor: AppColors.darkCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
      validator: required
          ? (val) =>
              (val == null || val.trim().isEmpty) ? '$label wajib diisi' : null
          : null,
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// TAB 4 – LEAVE REQUESTS & APPROVALS
// ═════════════════════════════════════════════════════════════════════════════

class _LeaveRequestsTab extends ConsumerWidget {
  const _LeaveRequestsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncLeaves = ref.watch(allLeavesProvider);
    final empAsync   = ref.watch(allEmployeesProvider);

    // Build id → name lookup
    final nameMap = empAsync.valueOrNull?.fold<Map<String, String>>(
          {},
          (map, emp) {
            map[emp.id] = emp.fullName;
            map[emp.employeeNumber] = emp.fullName;
            return map;
          },
        ) ??
        {};

    return asyncLeaves.when(
      loading: () => const _Loader(),
      error: (e, _) => _ErrorView(message: e.toString()),
      data: (leaves) {
        if (leaves.isEmpty) {
          return const _EmptyState(
            message: 'Tidak ada pengajuan izin',
            icon: Icons.assignment_turned_in_outlined,
          );
        }

        // Sort: pending first, then by start date desc
        final sorted = [...leaves]
          ..sort((a, b) {
            if (a.status == LeaveStatus.pending &&
                b.status != LeaveStatus.pending) { return -1; }
            if (b.status == LeaveStatus.pending &&
                a.status != LeaveStatus.pending) { return 1; }
            return b.startDate.compareTo(a.startDate);
          });

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: sorted.length,
          itemBuilder: (context, index) {
            final leave = sorted[index];
            final isPending = leave.status == LeaveStatus.pending;
            final employeeName =
                nameMap[leave.employeeId] ?? 'ID: ${leave.employeeId}';

            final statusColor = switch (leave.status) {
              LeaveStatus.pending  => AppColors.warning,
              LeaveStatus.approved => AppColors.success,
              LeaveStatus.rejected => AppColors.error,
            };
            final statusLabel = switch (leave.status) {
              LeaveStatus.pending  => 'MENUNGGU',
              LeaveStatus.approved => 'DISETUJUI',
              LeaveStatus.rejected => 'DITOLAK',
            };

            final dayCount = leave.endDate
                    .difference(leave.startDate)
                    .inDays +
                1;

            return Card(
              color: AppColors.darkCard,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                    color: statusColor.withValues(alpha: 0.2), width: 1),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Header row ──────────────────────────────────────────
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                employeeName,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (nameMap.containsKey(leave.employeeId))
                                Text(
                                  'ID: ${leave.employeeId}',
                                  style: const TextStyle(
                                      color: Colors.white38, fontSize: 11),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                                color: statusColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // ── Details ─────────────────────────────────────────────
                    _infoChip(
                      Icons.category_rounded,
                      _resolveTypeName(leave.type),
                      statusColor,
                    ),
                    const SizedBox(height: 6),
                    _infoChip(
                      Icons.date_range_rounded,
                      '${DateFormat('dd MMM yy').format(leave.startDate)} → '
                          '${DateFormat('dd MMM yy').format(leave.endDate)} '
                          '($dayCount hari)',
                      Colors.white70,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.notes_rounded,
                            size: 14, color: Colors.white38),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '"${leave.reason}"',
                            style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                                fontStyle: FontStyle.italic),
                          ),
                        ),
                      ],
                    ),
                    // ── Action buttons (pending only) ────────────────────────
                    if (isPending) ...[
                      const SizedBox(height: 14),
                      const Divider(color: Colors.white12),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side: const BorderSide(color: AppColors.error),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.close, size: 16),
                            label: const Text('Tolak'),
                            onPressed: () async {
                              final leaveRepo = ref.read(leaveRepositoryProvider);
                              await leaveRepo.update(
                                leave.id,
                                const UpdateLeaveParams(
                                    status: LeaveStatus.rejected),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Pengajuan izin ditolak'),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                              }
                            },
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.success,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.check, size: 16),
                            label: const Text('Setujui'),
                            onPressed: () =>
                                _approveLeave(leave, ref, context),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _infoChip(IconData icon, String label, Color color) {
    return Row(
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(label,
              style: TextStyle(color: color, fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  Future<void> _approveLeave(
      LeaveEntity leave, WidgetRef ref, BuildContext context) async {
    try {
      // 1. Update leave status → approved
      final leaveRepo = ref.read(leaveRepositoryProvider);
      await leaveRepo.update(
          leave.id, const UpdateLeaveParams(status: LeaveStatus.approved));

      // 2. Create a 'leave' attendance record for every day in the range
      final firestore = ref.read(firestoreProvider);
      DateTime current = DateTime(
          leave.startDate.year, leave.startDate.month, leave.startDate.day);
      final end = DateTime(
          leave.endDate.year, leave.endDate.month, leave.endDate.day);

      while (!current.isAfter(end)) {
        final dateStr =
            '${current.year}-${current.month.toString().padLeft(2, '0')}-'
            '${current.day.toString().padLeft(2, '0')}';
        final docId = '${leave.employeeId}_$dateStr';
        final docRef =
            firestore.collection(FirestorePaths.attendances).doc(docId);

        // Only create if no existing attendance (don't overwrite real clock-ins)
        final existing = await docRef.get();
        if (!existing.exists) {
          await docRef.set({
            'employeeId': leave.employeeId,
            'date': Timestamp.fromDate(current),
            'status': 'leave',
            'notes': '${_resolveTypeName(leave.type)}: ${leave.reason}',
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        current = current.add(const Duration(days: 1));
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Pengajuan disetujui & absensi IZIN otomatis dibuat ✓'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyetujui izin: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  String _resolveTypeName(LeaveType type) {
    return switch (type) {
      LeaveType.sick     => 'Sakit',
      LeaveType.annual   => 'Cuti Tahunan',
      LeaveType.personal => 'Izin Pribadi',
      LeaveType.other    => 'Lainnya',
    };
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// SHARED HELPERS
// ═════════════════════════════════════════════════════════════════════════════

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});
  final String title, subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            )),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(width: 8),
          Text(subtitle,
              style: const TextStyle(color: Colors.white38, fontSize: 11)),
        ],
      ],
    );
  }
}

class _Loader extends StatelessWidget {
  const _Loader();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2.5),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});
  final String message;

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
            Text(message,
                style: const TextStyle(color: Colors.white54, fontSize: 13),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

// ── Defensive Empty State Widget ─────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  final String message;
  final IconData icon;

  const _EmptyState({
    required this.message,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.darkSurface, // Deep Navy background (#0B1D3A)
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.15), // Safety Orange icon bg (#FF6B35)
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 56,
              color: AppColors.accent, // Safety Orange icon
            ),
          ),
          const SizedBox(height: 20),
          Text(
            message,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 15,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.2,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}


