import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/leave_entity.dart';

/// Data-layer model for [LeaveEntity] with Firestore serialization.
class LeaveModel extends LeaveEntity {
  const LeaveModel({
    required super.id,
    required super.employeeId,
    required super.type,
    required super.startDate,
    required super.endDate,
    required super.reason,
    required super.status,
    super.attachmentUrl,
    super.createdAt,
    super.updatedAt,
  });

  // ── Deserialization (Firestore → Model) ────────────────────────────────────

  factory LeaveModel.fromJson(Map<String, dynamic> json) {
    return LeaveModel(
      id: (json['id'] as String?) ?? '',
      employeeId: (json['employeeId'] as String?) ?? '',
      type: _parseType(json['type'] as String?),
      startDate: json['startDate'] != null ? _parseTimestamp(json['startDate']) : DateTime.now(),
      endDate: json['endDate'] != null ? _parseTimestamp(json['endDate']) : DateTime.now(),
      reason: json['reason'] as String? ?? '',
      status: _parseStatus(json['status'] as String?),
      attachmentUrl: json['attachmentUrl'] as String?,
      createdAt: _parseTimestampNullable(json['createdAt']),
      updatedAt: _parseTimestampNullable(json['updatedAt']),
    );
  }

  // ── Serialization (Model → Firestore) ─────────────────────────────────────

  Map<String, dynamic> toJson() {
    return {
      'employeeId': employeeId,
      'type': type.name,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'reason': reason,
      'status': status.name,
      if (attachmentUrl != null) 'attachmentUrl': attachmentUrl,
    };
  }

  // ── Private helpers ────────────────────────────────────────────────────────

  static DateTime _parseTimestamp(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.parse(value);
    throw FormatException('Cannot parse date from: $value');
  }

  static DateTime? _parseTimestampNullable(dynamic value) {
    if (value == null) return null;
    return _parseTimestamp(value);
  }

  static LeaveType _parseType(String? value) {
    return LeaveType.values.firstWhere(
      (t) => t.name == value,
      orElse: () => LeaveType.other,
    );
  }

  static LeaveStatus _parseStatus(String? value) {
    return LeaveStatus.values.firstWhere(
      (s) => s.name == value,
      orElse: () => LeaveStatus.pending,
    );
  }
}
