import 'package:dartz/dartz.dart';
import '../../core/errors/failures.dart';
import '../entities/leave_entity.dart';
import 'base/base_repository_interface.dart';

// ── Parameter objects ──────────────────────────────────────────────────────────

class CreateLeaveParams {
  const CreateLeaveParams({
    required this.employeeId,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.reason,
    this.attachmentUrl,
  });

  final String employeeId;
  final LeaveType type;
  final DateTime startDate;
  final DateTime endDate;
  final String reason;
  final String? attachmentUrl;
}

class UpdateLeaveParams {
  const UpdateLeaveParams({
    this.type,
    this.startDate,
    this.endDate,
    this.reason,
    this.status,
    this.attachmentUrl,
  });

  final LeaveType? type;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? reason;
  final LeaveStatus? status;
  final String? attachmentUrl;
}

// ── Repository interface ───────────────────────────────────────────────────────

abstract interface class LeaveRepository
    implements BaseRepositoryInterface<
      LeaveEntity,
      CreateLeaveParams,
      UpdateLeaveParams
    > {
  
  /// Returns all leave requests for [employeeId].
  Future<Either<Failure, List<LeaveEntity>>> getByEmployee(String employeeId);

  /// Streams all leave requests for [employeeId] in real-time.
  Stream<List<LeaveEntity>> watchByEmployee(String employeeId);
}
