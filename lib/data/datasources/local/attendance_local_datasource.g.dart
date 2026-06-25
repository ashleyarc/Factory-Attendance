// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'attendance_local_datasource.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class PendingAttendanceModelAdapter
    extends TypeAdapter<PendingAttendanceModel> {
  @override
  final int typeId = 0;

  @override
  PendingAttendanceModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return PendingAttendanceModel(
      id: fields[0] as String,
      employeeId: fields[1] as String,
      type: fields[2] as String,
      timestamp: fields[3] as DateTime,
      latitude: fields[4] as double,
      longitude: fields[5] as double,
      status: fields[11] as String,
      localPhotoPath: fields[6] as String?,
      photoUrl: fields[7] as String?,
      isSynced: fields[8] as bool,
      retryCount: fields[9] as int,
      lastRetryAt: fields[10] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, PendingAttendanceModel obj) {
    writer
      ..writeByte(12)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.employeeId)
      ..writeByte(2)
      ..write(obj.type)
      ..writeByte(3)
      ..write(obj.timestamp)
      ..writeByte(4)
      ..write(obj.latitude)
      ..writeByte(5)
      ..write(obj.longitude)
      ..writeByte(6)
      ..write(obj.localPhotoPath)
      ..writeByte(7)
      ..write(obj.photoUrl)
      ..writeByte(8)
      ..write(obj.isSynced)
      ..writeByte(9)
      ..write(obj.retryCount)
      ..writeByte(10)
      ..write(obj.lastRetryAt)
      ..writeByte(11)
      ..write(obj.status);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PendingAttendanceModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
