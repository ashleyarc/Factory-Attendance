import 'package:equatable/equatable.dart';

/// Leave type in the domain layer.
enum LeaveType {
  sick,     // Sakit
  annual,   // Cuti Tahunan
  personal, // Izin Keperluan Pribadi
  other,    // Lainnya
}

/// Leave request status.
enum LeaveStatus {
  pending,
  approved,
  rejected,
}

/// Pure domain entity representing a leave/absence request.
class LeaveEntity extends Equatable {
  const LeaveEntity({
    required this.id,
    required this.employeeId,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.reason,
    required this.status,
    this.attachmentUrl,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String employeeId;
  final LeaveType type;
  final DateTime startDate;
  final DateTime endDate;
  final String reason;
  final LeaveStatus status;
  final String? attachmentUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  @override
  List<Object?> get props => [
        id,
        employeeId,
        type,
        startDate,
        endDate,
        reason,
        status,
        attachmentUrl,
        createdAt,
        updatedAt,
      ];

  LeaveEntity copyWith({
    String? id,
    String? employeeId,
    LeaveType? type,
    DateTime? startDate,
    DateTime? endDate,
    String? reason,
    LeaveStatus? status,
    String? attachmentUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return LeaveEntity(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      type: type ?? this.type,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      reason: reason ?? this.reason,
      status: status ?? this.status,
      attachmentUrl: attachmentUrl ?? this.attachmentUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
