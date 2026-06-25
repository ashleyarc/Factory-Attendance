import 'package:hive_flutter/hive_flutter.dart';
import 'package:dartz/dartz.dart';
import '../../../core/errors/failures.dart';

// ═════════════════════════════════════════════════════════════════════════════
// HIVE TYPE ID REGISTRY
// Keep all typeId values in one place to avoid collisions.
//   0 → PendingAttendanceModel
// ═════════════════════════════════════════════════════════════════════════════

part 'attendance_local_datasource.g.dart';

// ═════════════════════════════════════════════════════════════════════════════
// HIVE MODEL
// ═════════════════════════════════════════════════════════════════════════════

/// A locally cached attendance record that is queued for synchronisation
/// with Firestore once the device regains internet access.
///
/// Run `flutter pub run build_runner build --delete-conflicting-outputs`
/// to regenerate [PendingAttendanceModelAdapter].
@HiveType(typeId: 0)
class PendingAttendanceModel extends HiveObject {
  @HiveField(0)
  String id; // UUID – used as the Firestore document ID on sync

  @HiveField(1)
  String employeeId;

  @HiveField(2)
  String type; // 'clock_in' | 'clock_out'

  @HiveField(3)
  DateTime timestamp;

  @HiveField(4)
  double latitude;

  @HiveField(5)
  double longitude;

  @HiveField(6)
  String? localPhotoPath; // Absolute path to the selfie on device storage

  @HiveField(7)
  String? photoUrl; // Populated after upload; null while pending

  @HiveField(8)
  bool isSynced; // true once successfully written to Firestore

  @HiveField(9)
  int retryCount; // Number of failed sync attempts

  @HiveField(10)
  DateTime? lastRetryAt;

  @HiveField(11)
  String status; // 'hadir' | 'terlambat' | 'lembur'

  PendingAttendanceModel({
    required this.id,
    required this.employeeId,
    required this.type,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    required this.status,
    this.localPhotoPath,
    this.photoUrl,
    this.isSynced    = false,
    this.retryCount  = 0,
    this.lastRetryAt,
  });

  /// Converts to a plain map suitable for Firestore `set()` / `add()`.
  Map<String, dynamic> toFirestoreMap() => {
    'id':           id,
    'employeeId':   employeeId,
    'type':         type,
    'timestamp':    timestamp.toUtc().toIso8601String(),
    'latitude':     latitude,
    'longitude':    longitude,
    'photoUrl':     photoUrl,
    'status':       status,
    'syncedAt':     DateTime.now().toUtc().toIso8601String(),
  };

  @override
  String toString() =>
      'PendingAttendanceModel(id: $id, type: $type, synced: $isSynced, '
      'retries: $retryCount)';
}

// ═════════════════════════════════════════════════════════════════════════════
// ABSTRACTION
// ═════════════════════════════════════════════════════════════════════════════

abstract class AttendanceLocalDatasource {
  /// Opens the Hive box. Must be called once during app startup (after
  /// [Hive.initFlutter]).
  Future<void> init();

  /// Persists [record] to the local queue.
  Future<Either<Failure, void>> enqueue(PendingAttendanceModel record);

  /// Returns all records that have not yet been synced to Firestore.
  Future<Either<Failure, List<PendingAttendanceModel>>> getPendingRecords();

  /// Returns ALL cached records (synced + pending) for a given [employeeId].
  Future<Either<Failure, List<PendingAttendanceModel>>> getAllForEmployee(
      String employeeId);

  /// Marks [record] as successfully synced and stores the remote [photoUrl].
  Future<Either<Failure, void>> markAsSynced(
      PendingAttendanceModel record, {String? photoUrl});

  /// Increments the retry counter and updates [lastRetryAt] for failed syncs.
  Future<Either<Failure, void>> recordRetry(PendingAttendanceModel record);

  /// Removes a specific record by its Hive [key].
  Future<Either<Failure, void>> deleteRecord(dynamic hiveKey);

  /// Deletes all records that have been synced and are older than [before].
  /// Call periodically to prevent unbounded local storage growth.
  Future<Either<Failure, int>> pruneOldSyncedRecords({
    Duration olderThan = const Duration(days: 30),
  });

  /// Returns the most recent clock-in or clock-out for [employeeId] today,
  /// from local cache – used for instant UI state without a Firestore read.
  Future<Either<Failure, PendingAttendanceModel?>> getTodayRecord(
      String employeeId, String type);

  /// Clears ALL records from local storage. For testing / logout.
  Future<Either<Failure, void>> clearAll();
}

// ═════════════════════════════════════════════════════════════════════════════
// IMPLEMENTATION
// ═════════════════════════════════════════════════════════════════════════════

class AttendanceLocalDatasourceImpl implements AttendanceLocalDatasource {
  static const _boxName = 'pending_attendance';

  Box<PendingAttendanceModel>? _box;

  // ── Initialisation ─────────────────────────────────────────────────────────

  @override
  Future<void> init() async {
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(PendingAttendanceModelAdapter());
    }
    _box = await Hive.openBox<PendingAttendanceModel>(_boxName);
  }

  Box<PendingAttendanceModel> get _openBox {
    final box = _box;
    if (box == null || !box.isOpen) {
      throw StateError(
        'AttendanceLocalDatasource is not initialised. Call init() first.',
      );
    }
    return box;
  }

  // ── enqueue ────────────────────────────────────────────────────────────────

  @override
  Future<Either<Failure, void>> enqueue(
      PendingAttendanceModel record) async {
    try {
      await _openBox.put(record.id, record);
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(
        message: 'Gagal menyimpan data absensi lokal: $e',
        code: 'cache/enqueue-failed',
      ));
    }
  }

  // ── getPendingRecords ──────────────────────────────────────────────────────

  @override
  Future<Either<Failure, List<PendingAttendanceModel>>>
      getPendingRecords() async {
    try {
      final pending = _openBox.values
          .where((r) => !r.isSynced)
          .toList()
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
      return Right(pending);
    } catch (e) {
      return Left(CacheFailure(
        message: 'Gagal membaca data antrean lokal: $e',
        code: 'cache/read-pending-failed',
      ));
    }
  }

  // ── getAllForEmployee ──────────────────────────────────────────────────────

  @override
  Future<Either<Failure, List<PendingAttendanceModel>>> getAllForEmployee(
      String employeeId) async {
    try {
      final records = _openBox.values
          .where((r) => r.employeeId == employeeId)
          .toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp)); // newest first
      return Right(records);
    } catch (e) {
      return Left(CacheFailure(
        message: 'Gagal membaca riwayat absensi lokal: $e',
        code: 'cache/read-employee-failed',
      ));
    }
  }

  // ── markAsSynced ──────────────────────────────────────────────────────────

  @override
  Future<Either<Failure, void>> markAsSynced(
    PendingAttendanceModel record, {
    String? photoUrl,
  }) async {
    try {
      record.isSynced = true;
      if (photoUrl != null) record.photoUrl = photoUrl;
      await record.save(); // HiveObject.save() writes back to the open box
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(
        message: 'Gagal memperbarui status sinkronisasi lokal: $e',
        code: 'cache/mark-synced-failed',
      ));
    }
  }

  // ── recordRetry ───────────────────────────────────────────────────────────

  @override
  Future<Either<Failure, void>> recordRetry(
      PendingAttendanceModel record) async {
    try {
      record.retryCount++;
      record.lastRetryAt = DateTime.now().toUtc();
      await record.save();
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(
        message: 'Gagal memperbarui data retry lokal: $e',
        code: 'cache/retry-update-failed',
      ));
    }
  }

  // ── deleteRecord ──────────────────────────────────────────────────────────

  @override
  Future<Either<Failure, void>> deleteRecord(dynamic hiveKey) async {
    try {
      await _openBox.delete(hiveKey);
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(
        message: 'Gagal menghapus data lokal: $e',
        code: 'cache/delete-failed',
      ));
    }
  }

  // ── pruneOldSyncedRecords ─────────────────────────────────────────────────

  @override
  Future<Either<Failure, int>> pruneOldSyncedRecords({
    Duration olderThan = const Duration(days: 30),
  }) async {
    try {
      final cutoff = DateTime.now().toUtc().subtract(olderThan);
      final toDelete = _openBox.values
          .where((r) => r.isSynced && r.timestamp.toUtc().isBefore(cutoff))
          .toList();

      for (final record in toDelete) {
        await record.delete();
      }

      return Right(toDelete.length);
    } catch (e) {
      return Left(CacheFailure(
        message: 'Gagal membersihkan data lokal lama: $e',
        code: 'cache/prune-failed',
      ));
    }
  }

  // ── getTodayRecord ────────────────────────────────────────────────────────

  @override
  Future<Either<Failure, PendingAttendanceModel?>> getTodayRecord(
    String employeeId,
    String type,
  ) async {
    try {
      final now = DateTime.now();
      final todayStart = DateTime(now.year, now.month, now.day);
      final todayEnd   = todayStart.add(const Duration(days: 1));

      final match = _openBox.values.where((r) {
        return r.employeeId == employeeId &&
            r.type == type &&
            r.timestamp.isAfter(todayStart) &&
            r.timestamp.isBefore(todayEnd);
      });

      if (match.isEmpty) return const Right(null);

      // Return the most recent one if somehow there are duplicates
      final latest = match.reduce(
        (a, b) => a.timestamp.isAfter(b.timestamp) ? a : b,
      );
      return Right(latest);
    } catch (e) {
      return Left(CacheFailure(
        message: 'Gagal membaca data absensi hari ini dari cache: $e',
        code: 'cache/today-read-failed',
      ));
    }
  }

  // ── clearAll ──────────────────────────────────────────────────────────────

  @override
  Future<Either<Failure, void>> clearAll() async {
    try {
      await _openBox.clear();
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(
        message: 'Gagal menghapus semua data cache lokal: $e',
        code: 'cache/clear-failed',
      ));
    }
  }
}
