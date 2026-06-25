import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/failures.dart';
import '../../data/repositories/leave_repository_impl.dart';
import '../../domain/entities/leave_entity.dart';
import '../../domain/repositories/leave_repository.dart';
import '../../domain/usecases/leave/leave_usecases.dart';
import 'attendance_provider.dart';

// ── Infrastructure Providers ──────────────────────────────────────────────────

final leaveRepositoryProvider = Provider<LeaveRepository>((ref) {
  final firestore = ref.watch(firestoreProvider);
  return LeaveRepositoryImpl(firestore);
});

// ── Use-Case Providers ────────────────────────────────────────────────────────

final submitLeaveUseCaseProvider = Provider<SubmitLeaveUseCase>((ref) {
  return SubmitLeaveUseCase(ref.watch(leaveRepositoryProvider));
});

final getEmployeeLeavesUseCaseProvider = Provider<GetEmployeeLeavesUseCase>((ref) {
  return GetEmployeeLeavesUseCase(ref.watch(leaveRepositoryProvider));
});

// ── Stream: Leave History ──────────────────────────────────────────────────────

/// Streams and sorts all leave requests for [employeeId] in real-time.
final leaveProvider = StreamProvider.family<List<LeaveEntity>, String>((ref, employeeId) {
  final leaveRepo = ref.watch(leaveRepositoryProvider);
  return leaveRepo.watchByEmployee(employeeId);
});
