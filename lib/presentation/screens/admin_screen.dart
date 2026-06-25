import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/themes/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/entities/attendance_entity.dart';
import '../providers/admin_provider.dart';
import '../widgets/admin_employee_form_dialog.dart';

class AdminScreen extends ConsumerStatefulWidget {
  static const routeName = '/admin';

  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Panel'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.accent,
          tabs: const [
            Tab(icon: Icon(Icons.people), text: 'Karyawan'),
            Tab(icon: Icon(Icons.list_alt), text: 'Absensi'),
            Tab(icon: Icon(Icons.analytics), text: 'Statistik'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _EmployeeTab(),
          _AttendanceTab(),
          _StatisticsTab(),
        ],
      ),
    );
  }
}

class _EmployeeTab extends ConsumerWidget {
  const _EmployeeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final employeesAsync = ref.watch(allEmployeesProvider);

    return Scaffold(
      body: employeesAsync.when(
        data: (emps) => ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: emps.length,
          itemBuilder: (context, index) {
            final emp = emps[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primaryLight,
                  child: Text(emp.fullName[0].toUpperCase(), style: const TextStyle(color: Colors.white)),
                ),
                title: Text(emp.fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${emp.employeeNumber} - ${emp.role.name.toUpperCase()}'),
                trailing: Icon(
                  emp.isActive ? Icons.check_circle : Icons.cancel,
                  color: emp.isActive ? AppColors.success : AppColors.error,
                ),
              ),
            );
          },
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          showDialog(
            context: context,
            builder: (ctx) => const AdminEmployeeFormDialog(),
          );
        },
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}

class _AttendanceTab extends ConsumerWidget {
  const _AttendanceTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(adminAttendanceProvider);

    return switch (state) {
      AdminAttendanceLoading() => const Center(child: CircularProgressIndicator()),
      AdminAttendanceError(failure: final f) => Center(child: Text('Error: ${f.message}')),
      AdminAttendanceLoaded(attendances: final atts) => ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: atts.length,
          itemBuilder: (context, index) {
            final att = atts[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                title: Text('ID Karyawan: ${att.employeeId}'),
                subtitle: Text('Tanggal: ${att.date.toShortIndonesianDate}'),
                trailing: Chip(
                  label: Text(att.status.name),
                  backgroundColor: AppColors.primaryLight.withValues(alpha: 0.1),
                ),
              ),
            );
          },
        ),
    };
  }
}

class _StatisticsTab extends ConsumerWidget {
  const _StatisticsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todayStatsAsync = ref.watch(todayAttendancesProvider);
    final employeesAsync = ref.watch(allEmployeesProvider);

    return todayStatsAsync.when(
      data: (attendances) {
        return employeesAsync.when(
          data: (employees) {
            final totalEmployees = employees.length;
            final presentCount = attendances.where((a) => a.status == AttendanceStatus.present).length;
            final lateCount = attendances.where((a) => a.status == AttendanceStatus.late).length;
            final absentCount = totalEmployees - (presentCount + lateCount);

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Statistik Hari Ini',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  _buildStatGrid([
                    _StatData('Total Karyawan', totalEmployees.toString(), Icons.people, Colors.blue),
                    _StatData('Hadir Tepat Waktu', presentCount.toString(), Icons.check_circle, AppColors.success),
                    _StatData('Terlambat', lateCount.toString(), Icons.timer, AppColors.warning),
                    _StatData('Belum Absen', absentCount.toString(), Icons.cancel, AppColors.error),
                  ]),
                  const SizedBox(height: 24),
                  _buildAttendanceList(attendances),
                ],
              ),
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  Widget _buildStatGrid(List<_StatData> stats) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1.4,
      ),
      itemCount: stats.length,
      itemBuilder: (context, index) {
        final stat = stats[index];
        return Card(
          elevation: 0,
          color: stat.color.withValues(alpha: 0.1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: stat.color.withValues(alpha: 0.2)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(stat.icon, color: stat.color, size: 28),
                const Spacer(),
                Text(
                  stat.value,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: stat.color),
                ),
                Text(
                  stat.label,
                  style: TextStyle(fontSize: 12, color: stat.color.withValues(alpha: 0.8), fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAttendanceList(List<AttendanceEntity> attendances) {
    if (attendances.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('Belum ada aktivitas hari ini', textAlign: TextAlign.center),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Aktivitas Terbaru', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: attendances.take(5).length,
          itemBuilder: (context, index) {
            final att = attendances[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: att.status == AttendanceStatus.present ? AppColors.success : AppColors.warning,
                  child: const Icon(Icons.person, color: Colors.white),
                ),
                title: Text('Karyawan ID: ${att.employeeId}'),
                subtitle: Text('Masuk: ${att.checkInTime?.toTimeString ?? '--:--'}'),
                trailing: Text(
                  att.status.name.toUpperCase(),
                  style: TextStyle(
                    color: att.status == AttendanceStatus.present ? AppColors.success : AppColors.warning,
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _StatData {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  _StatData(this.label, this.value, this.icon, this.color);
}
