import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../core/themes/app_colors.dart';
import '../../domain/entities/attendance_entity.dart';

/// Shows a detail dialog for a specific attendance record.
///
/// Displays check-in/check-out times, GPS coordinates, notes, duration,
/// and the captured clock-in selfie photo.
void showAttendanceDetailDialog(
  BuildContext context,
  AttendanceEntity attendance, {
  String? employeeName,
}) {
  final color = switch (attendance.status) {
    AttendanceStatus.present => AppColors.success,
    AttendanceStatus.late    => AppColors.warning,
    AttendanceStatus.absent  => AppColors.error,
    AttendanceStatus.leave   => AppColors.leave,
    AttendanceStatus.halfDay => AppColors.info,
  };

  final label = switch (attendance.status) {
    AttendanceStatus.present => 'HADIR TEPAT WAKTU',
    AttendanceStatus.late    => 'TERLAMBAT',
    AttendanceStatus.absent  => 'BELUM ABSEN',
    AttendanceStatus.leave   => 'IZIN / CUTI',
    AttendanceStatus.halfDay => 'SETENGAH HARI',
  };

  final dateStr = DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(attendance.date);
  final inTime = attendance.checkInTime != null
      ? DateFormat('HH:mm').format(attendance.checkInTime!)
      : '—';
  final outTime = attendance.checkOutTime != null
      ? DateFormat('HH:mm').format(attendance.checkOutTime!)
      : '—';

  showDialog(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: AppColors.darkCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 450),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ───────────────────────────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'DETAIL KEHADIRAN',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(Icons.close, color: Colors.white54, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white12),
              const SizedBox(height: 12),

              // ── Employee Name ────────────────────────────────────────────────
              if (employeeName != null) ...[
                const Text(
                  'KARYAWAN',
                  style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  employeeName,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
              ],

              // ── Date & Status Row ────────────────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TANGGAL',
                          style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          dateStr,
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: color.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Masuk & Keluar cards ─────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.success.withValues(alpha: 0.15)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.login_rounded, color: AppColors.success, size: 14),
                              SizedBox(width: 4),
                              Text(
                                'JAM MASUK',
                                style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            inTime,
                            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          if (attendance.checkInLocation != null && attendance.checkInLocation!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            const Text(
                              'KOORDINAT GPS',
                              style: TextStyle(color: Colors.white24, fontSize: 8, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              attendance.checkInLocation!,
                              style: const TextStyle(color: Colors.white38, fontSize: 8),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.accent.withValues(alpha: 0.15)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.logout_rounded, color: AppColors.accent, size: 14),
                              SizedBox(width: 4),
                              Text(
                                'JAM KELUAR',
                                style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            outTime,
                            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          if (attendance.checkOutLocation != null && attendance.checkOutLocation!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            const Text(
                              'KOORDINAT GPS',
                              style: TextStyle(color: Colors.white24, fontSize: 8, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              attendance.checkOutLocation!,
                              style: const TextStyle(color: Colors.white38, fontSize: 8),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Duration & Notes ─────────────────────────────────────────────
              if (attendance.workingMinutes != null) ...[
                const Text(
                  'DURASI KERJA',
                  style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  '${attendance.workingMinutes! ~/ 60} Jam ${attendance.workingMinutes! % 60} Menit',
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
              ],

              if (attendance.notes != null && attendance.notes!.isNotEmpty) ...[
                const Text(
                  'CATATAN',
                  style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  attendance.notes!,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 16),
              ],

              // ── Selfie Photo ─────────────────────────────────────────────────
              const Text(
                'FOTO SELFIE MASUK',
                style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (attendance.photoUrl != null && attendance.photoUrl!.trim().isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: CachedNetworkImage(
                      imageUrl: attendance.photoUrl!,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => Container(
                        color: Colors.white.withValues(alpha: 0.03),
                        child: const Center(
                          child: CircularProgressIndicator(color: AppColors.accent),
                        ),
                      ),
                      errorWidget: (context, url, error) => Container(
                        color: Colors.white.withValues(alpha: 0.03),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.broken_image_rounded, color: Colors.white24, size: 40),
                            SizedBox(height: 8),
                            Text('Gagal memuat foto', style: TextStyle(color: Colors.white38, fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              else
                Container(
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.no_photography_rounded, color: Colors.white24, size: 30),
                        SizedBox(height: 6),
                        Text('Foto tidak tersedia', style: TextStyle(color: AppColors.accent, fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
