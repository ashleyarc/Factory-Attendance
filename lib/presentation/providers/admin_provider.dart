import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dartz/dartz.dart';
import 'package:intl/intl.dart';
import '../../core/errors/failures.dart';
import '../../domain/entities/employee_entity.dart';
import '../../domain/entities/attendance_entity.dart';
import '../../domain/entities/leave_entity.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../data/repositories/attendance_repository_impl.dart';
import 'auth_provider.dart';
import 'attendance_provider.dart';
import 'leave_provider.dart';

// ── Admin Employee State ──────────────────────────────────────────────────────

sealed class AdminEmployeeState {}
class AdminEmployeeLoading extends AdminEmployeeState {}
class AdminEmployeeLoaded extends AdminEmployeeState {
  final List<EmployeeEntity> employees;
  AdminEmployeeLoaded(this.employees);
}
class AdminEmployeeError extends AdminEmployeeState {
  final Failure failure;
  AdminEmployeeError(this.failure);
}

class AdminEmployeeNotifier extends StateNotifier<AdminEmployeeState> {
  AdminEmployeeNotifier({required this.authRepository}) : super(AdminEmployeeLoading()) {
    loadEmployees();
  }

  final AuthRepositoryImpl authRepository;

  Future<void> loadEmployees() async {
    state = AdminEmployeeLoading();
    final result = await authRepository.getAllEmployees();
    state = result.fold(
      (f) => AdminEmployeeError(f),
      (employees) => AdminEmployeeLoaded(employees),
    );
  }

  Future<Either<Failure, EmployeeEntity>> createEmployee({
    required EmployeeEntity employee,
    required String password,
  }) async {
    final result = await authRepository.createEmployee(employee: employee, password: password);
    result.fold(
      (f) {
        // Here we could handle error explicitly or keep state same.
      },
      (newEmp) {
        if (state is AdminEmployeeLoaded) {
          final current = (state as AdminEmployeeLoaded).employees;
          state = AdminEmployeeLoaded([...current, newEmp]);
        }
      },
    );
    return result;
  }

  Future<Either<Failure, void>> updateEmployee({
    required String employeeId,
    required Map<String, dynamic> data,
  }) async {
    final result = await authRepository.updateEmployee(employeeId: employeeId, data: data);
    result.fold(
      (f) {},
      (_) {
        loadEmployees();
      },
    );
    return result;
  }
}

final adminEmployeeProvider = StateNotifierProvider<AdminEmployeeNotifier, AdminEmployeeState>((ref) {
  // Use AuthRepositoryImpl to access the new methods
  final authRepo = ref.watch(authRepositoryProvider) as AuthRepositoryImpl;
  return AdminEmployeeNotifier(authRepository: authRepo);
});

// ── Admin Attendance State ────────────────────────────────────────────────────

sealed class AdminAttendanceState {}
class AdminAttendanceLoading extends AdminAttendanceState {}
class AdminAttendanceLoaded extends AdminAttendanceState {
  final List<AttendanceEntity> attendances;
  AdminAttendanceLoaded(this.attendances);
}
class AdminAttendanceError extends AdminAttendanceState {
  final Failure failure;
  AdminAttendanceError(this.failure);
}

class AdminAttendanceNotifier extends StateNotifier<AdminAttendanceState> {
  AdminAttendanceNotifier({required this.attendanceRepository}) : super(AdminAttendanceLoading()) {
    _startSubscription();
  }

  final AttendanceRepositoryImpl attendanceRepository;
  StreamSubscription<List<AttendanceEntity>>? _subscription;

  void _startSubscription() {
    state = AdminAttendanceLoading();
    _subscription = attendanceRepository.watchAll().listen(
      (attendances) {
        final sorted = List<AttendanceEntity>.from(attendances)
          ..sort((a, b) => b.date.compareTo(a.date));
        state = AdminAttendanceLoaded(sorted);
      },
      onError: (err) {
        state = AdminAttendanceError(ServerFailure(message: err.toString()));
      },
    );
  }

  Future<void> loadAttendances() async {
    await _subscription?.cancel();
    _startSubscription();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

final adminAttendanceProvider = StateNotifierProvider<AdminAttendanceNotifier, AdminAttendanceState>((ref) {
  final attendanceRepo = ref.watch(attendanceRepositoryProvider) as AttendanceRepositoryImpl;
  return AdminAttendanceNotifier(attendanceRepository: attendanceRepo);
});

// ── Real-time Admin Streams ──────────────────────────────────────────────────

final todayAttendancesProvider = StreamProvider<List<AttendanceEntity>>((ref) {
  final attendanceRepo = ref.watch(attendanceRepositoryProvider);
  return attendanceRepo.watchAllByDate(DateTime.now());
});

final allEmployeesProvider = StreamProvider<List<EmployeeEntity>>((ref) {
  final authRepo = ref.watch(authRepositoryProvider) as AuthRepositoryImpl;
  return authRepo.watchAllEmployees();
});

final allLeavesProvider = StreamProvider<List<LeaveEntity>>((ref) {
  final leaveRepo = ref.watch(leaveRepositoryProvider);
  return leaveRepo.watchAll().map((list) {
    list.sort((a, b) => b.startDate.compareTo(a.startDate));
    return list;
  });
});

// ── Weekly Day Summary & Chart Data Provider ─────────────────────────────────

class WeeklyDaySummary {
  const WeeklyDaySummary({
    required this.dayLabel,
    required this.present,
    required this.late,
    required this.absent,
  });

  final String dayLabel;
  final int    present, late, absent;
}

final weeklyAttendanceSummaryProvider = Provider<AsyncValue<List<WeeklyDaySummary>>>((ref) {
  final state = ref.watch(adminAttendanceProvider);
  return switch (state) {
    AdminAttendanceLoading() => const AsyncValue.loading(),
    AdminAttendanceError(failure: final f) => AsyncValue.error(f.message, StackTrace.current),
    AdminAttendanceLoaded(attendances: final all) => AsyncValue.data(_aggregateWeekly(all)),
  };
});

List<WeeklyDaySummary> _aggregateWeekly(List<AttendanceEntity> attendances) {
  final now = DateTime.now();
  return List.generate(7, (i) {
    final day = now.subtract(Duration(days: 6 - i));
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = DateTime(day.year, day.month, day.day, 23, 59, 59);

    final dayRecords = attendances.where((a) {
      return a.date.isAfter(dayStart.subtract(const Duration(seconds: 1))) &&
             a.date.isBefore(dayEnd.add(const Duration(seconds: 1)));
    });

    int presentCount = 0;
    int lateCount = 0;
    int absentCount = 0;

    for (final r in dayRecords) {
      switch (r.status) {
        case AttendanceStatus.present:
          presentCount++;
          break;
        case AttendanceStatus.late:
          lateCount++;
          break;
        case AttendanceStatus.absent:
          absentCount++;
          break;
        default:
          break;
      }
    }

    return WeeklyDaySummary(
      dayLabel: DateFormat('EEE', 'id_ID').format(day),
      present: presentCount,
      late: lateCount,
      absent: absentCount,
    );
  });
}
