import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/themes/app_theme.dart';
import '../../domain/entities/leave_entity.dart';
import '../providers/leave_provider.dart';

class LeaveHistoryScreen extends ConsumerWidget {
  const LeaveHistoryScreen({super.key, required this.employeeId});

  static const routeName = '/leave-history';
  final String employeeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(leaveProvider(employeeId));

    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      appBar: AppBar(
        backgroundColor: AppColors.darkSurface,
        title: const Text(
          'Riwayat Izin / Cuti',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: state.when(
        loading: () => const Center(
          child: CircularProgressIndicator(
              color: AppColors.accent, strokeWidth: 2.5),
        ),
        error: (err, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: AppColors.error, size: 48),
              const SizedBox(height: 12),
              Text(
                'Terjadi kesalahan:\n$err',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        data: (leaves) {
          if (leaves.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.assignment_turned_in_outlined,
                      color: Colors.white24, size: 64),
                  const SizedBox(height: 16),
                  const Text(
                    'Belum ada riwayat izin.',
                    style: TextStyle(color: Colors.white38, fontSize: 15),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: leaves.length,
            itemBuilder: (context, index) {
              final leave = leaves[index];
              return _LeaveCard(leave: leave);
            },
          );
        },
      ),
    );
  }
}

// ─── Leave Card ───────────────────────────────────────────────────────────────

class _LeaveCard extends StatelessWidget {
  const _LeaveCard({required this.leave});
  final LeaveEntity leave;

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (leave.status) {
      LeaveStatus.pending  => AppColors.warning,
      LeaveStatus.approved => AppColors.success,
      LeaveStatus.rejected => AppColors.error,
    };
    final statusLabel = switch (leave.status) {
      LeaveStatus.pending  => 'MENUNGGU',
      LeaveStatus.approved => 'DISETUJUI',
      LeaveStatus.rejected => 'DITOLAK',
    };
    final typeLabel = switch (leave.type) {
      LeaveType.sick     => 'Sakit',
      LeaveType.annual   => 'Cuti Tahunan',
      LeaveType.personal => 'Izin Pribadi',
      LeaveType.other    => 'Lainnya',
    };
    final typeIcon = switch (leave.type) {
      LeaveType.sick     => Icons.local_hospital_rounded,
      LeaveType.annual   => Icons.beach_access_rounded,
      LeaveType.personal => Icons.person_rounded,
      LeaveType.other    => Icons.more_horiz_rounded,
    };

    final dayCount =
        leave.endDate.difference(leave.startDate).inDays + 1;
    final dateStr =
        '${DateFormat('dd MMM yy').format(leave.startDate)} → '
        '${DateFormat('dd MMM yy').format(leave.endDate)}';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header row ────────────────────────────────────────────────
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(typeIcon, color: statusColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        typeLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$dayCount hari · $dateStr',
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            // ── Reason ────────────────────────────────────────────────────
            if (leave.reason.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Divider(color: Colors.white10),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.notes_rounded,
                      color: Colors.white38, size: 14),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '"${leave.reason}"',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            // ── Pending hint ─────────────────────────────────────────────
            if (leave.status == LeaveStatus.pending) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.hourglass_top_rounded,
                      color: AppColors.warning.withValues(alpha: 0.7), size: 13),
                  const SizedBox(width: 6),
                  const Text(
                    'Menunggu persetujuan admin',
                    style: TextStyle(
                        color: AppColors.warning,
                        fontSize: 11,
                        fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
