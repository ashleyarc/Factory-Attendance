import 'dart:io';

import 'package:csv/csv.dart';
import 'package:dartz/dartz.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/entities/attendance_entity.dart';
import '../errors/failures.dart';

// ═════════════════════════════════════════════════════════════════════════════
// CSV EXPORTER
// Converts a list of [AttendanceEntity] objects into a UTF-8 CSV file,
// saves it to the device's Downloads / Documents directory, and optionally
// triggers the native OS share sheet.
// ═════════════════════════════════════════════════════════════════════════════

abstract final class CsvExporter {
  // ── Column headers ─────────────────────────────────────────────────────────

  static const List<String> _headers = [
    'No',
    'ID Karyawan',
    'Tanggal',
    'Status',
    'Jam Masuk',
    'Jam Keluar',
    'Durasi (menit)',
    'Lokasi Masuk',
    'Lokasi Keluar',
    'Foto URL',
    'Catatan',
  ];

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Builds a CSV file from [records] and writes it to the device.
  ///
  /// Returns `Right(filePath)` on success, `Left(ExportFailure)` on error.
  ///
  /// The file is named `absensi_<yyyyMMdd_HHmmss>.csv` and placed in:
  /// * Android – `getExternalStorageDirectory()` (usually sdcard/Android/data/…)
  /// * iOS/Desktop – `getApplicationDocumentsDirectory()`
  static Future<Either<Failure, String>> exportAttendance(
    List<AttendanceEntity> records, {
    bool share = true,
  }) async {
    try {
      // ── Build rows ─────────────────────────────────────────────────────────
      final List<List<dynamic>> rows = [
        _headers,
        ...records.asMap().entries.map((e) => _toRow(e.key + 1, e.value)),
      ];

      // ── Convert to CSV string ──────────────────────────────────────────────
      final String csvContent = const ListToCsvConverter().convert(
        rows,
        fieldDelimiter: ',',
        textDelimiter: '"',
        eol: '\r\n', // RFC 4180 compliant
      );

      // ── Determine output directory ─────────────────────────────────────────
      final Directory dir = await _resolveDirectory();

      // ── Write file ─────────────────────────────────────────────────────────
      final String timestamp =
          DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final String fileName  = 'absensi_$timestamp.csv';
      final File   file      = File('${dir.path}/$fileName');

      // Write UTF-8 with BOM so Excel opens it correctly on Windows.
      final List<int> bom   = [0xEF, 0xBB, 0xBF];
      final List<int> bytes = [...bom, ...csvContent.codeUnits];
      await file.writeAsBytes(bytes, flush: true);

      // ── Share (optional) ───────────────────────────────────────────────────
      if (share) {
        await Share.shareXFiles(
          [XFile(file.path, mimeType: 'text/csv')],
          subject: 'Laporan Absensi – $timestamp',
          text:    'Laporan absensi diekspor dari Aplikasi Factory Attendance.',
        );
      }

      return Right(file.path);
    } on FileSystemException catch (e) {
      return Left(ExportFailure(
        message: 'Gagal menulis file CSV: ${e.message}',
        code:    'export/file-write-failed',
      ));
    } catch (e) {
      return Left(ExportFailure(
        message: 'Terjadi kesalahan saat mengekspor: $e',
        code:    'export/unknown',
      ));
    }
  }

  /// Exports a filtered subset: only records for a given [employeeId].
  static Future<Either<Failure, String>> exportForEmployee(
    List<AttendanceEntity> allRecords,
    String employeeId, {
    bool share = true,
  }) {
    final filtered = allRecords
        .where((r) => r.employeeId == employeeId)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    return exportAttendance(filtered, share: share);
  }

  /// Exports records filtered to a specific [month] and [year].
  static Future<Either<Failure, String>> exportByMonth(
    List<AttendanceEntity> allRecords, {
    required int year,
    required int month,
    bool share = true,
  }) {
    final filtered = allRecords
        .where((r) => r.date.year == year && r.date.month == month)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    return exportAttendance(filtered, share: share);
  }

  // ── Private helpers ────────────────────────────────────────────────────────

  static List<dynamic> _toRow(int no, AttendanceEntity a) {
    final df      = DateFormat('dd/MM/yyyy');
    final tf      = DateFormat('HH:mm:ss');
    final status  = _localizeStatus(a.status);
    final inTime  = a.checkInTime  != null ? tf.format(a.checkInTime!)  : '';
    final outTime = a.checkOutTime != null ? tf.format(a.checkOutTime!) : '';

    return [
      no,
      a.employeeId,
      df.format(a.date),
      status,
      inTime,
      outTime,
      a.workingMinutes ?? '',
      a.checkInLocation  ?? '',
      a.checkOutLocation ?? '',
      a.photoUrl         ?? '',
      a.notes            ?? '',
    ];
  }

  static String _localizeStatus(AttendanceStatus s) {
    return switch (s) {
      AttendanceStatus.present => 'Hadir',
      AttendanceStatus.late    => 'Terlambat',
      AttendanceStatus.absent  => 'Tidak Hadir',
      AttendanceStatus.halfDay => 'Setengah Hari',
      AttendanceStatus.leave   => 'Izin / Cuti',
    };
  }

  static Future<Directory> _resolveDirectory() async {
    try {
      if (Platform.isAndroid) {
        // Prefer external storage (accessible without root on most devices)
        final ext = await getExternalStorageDirectory();
        if (ext != null) return ext;
      }
    } catch (_) {
      // Fallback if external storage is unavailable
    }
    return getApplicationDocumentsDirectory();
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// SUMMARY HELPER
// Generates a human-readable summary row (totals) appended after data rows.
// ═════════════════════════════════════════════════════════════════════════════

extension AttendanceSummary on List<AttendanceEntity> {
  /// Returns a summary map keyed by [AttendanceStatus].
  Map<AttendanceStatus, int> get statusCounts {
    final map = <AttendanceStatus, int>{};
    for (final r in this) {
      map[r.status] = (map[r.status] ?? 0) + 1;
    }
    return map;
  }

  /// Total unique employee IDs in this list.
  int get uniqueEmployeeCount {
    return map((r) => r.employeeId).toSet().length;
  }

  /// Average working minutes (excluding records with null workingMinutes).
  double get averageWorkingMinutes {
    final valid = where((r) => r.workingMinutes != null).toList();
    if (valid.isEmpty) return 0;
    final total = valid.fold(0, (s, r) => s + r.workingMinutes!);
    return total / valid.length;
  }
}
