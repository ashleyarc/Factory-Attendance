import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/routes/app_router.dart';
import '../../../core/themes/app_theme.dart';
import '../../../domain/entities/employee_entity.dart';
import '../../providers/auth_provider.dart';

// ═════════════════════════════════════════════════════════════════════════════
// PROFILE SCREEN – Employee Identity Card
// ═════════════════════════════════════════════════════════════════════════════

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, required this.employee});

  static const routeName = '/employee/profile';

  final EmployeeEntity employee;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.black38,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.arrow_back_ios_new,
                color: Colors.white, size: 16),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.black38,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.logout_rounded,
                  color: AppColors.error, size: 18),
            ),
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
              AppRouter.pushAndClearStack(Routes.login);
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // ── Gradient hero backdrop ──────────────────────────────────
            _HeroBackdrop(employee: employee, screenWidth: size.width),

            // ── Identity card ───────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              child: Column(
                children: [
                  _IdentityCard(employee: employee),
                  const SizedBox(height: 20),
                  _InfoSection(employee: employee),
                  const SizedBox(height: 20),
                  _ActionRow(employee: employee),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// HERO BACKDROP
// ═════════════════════════════════════════════════════════════════════════════

class _HeroBackdrop extends StatelessWidget {
  const _HeroBackdrop(
      {required this.employee, required this.screenWidth});

  final EmployeeEntity employee;
  final double         screenWidth;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;

    return Container(
      width: double.infinity,
      height: 280 + topPad,
      decoration: const BoxDecoration(gradient: AppColors.heroGradient),
      child: Stack(
        children: [
          // Decorative circles
          Positioned(
            top: -40, right: -40,
            child: _DecorCircle(r: 130, opacity: 0.06),
          ),
          Positioned(
            bottom: 20, left: -60,
            child: _DecorCircle(r: 160, opacity: 0.04),
          ),
          // Content
          Positioned.fill(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: topPad + kToolbarHeight - 20),
                // Avatar
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end:   Alignment.bottomRight,
                      colors: [AppColors.accentLight, AppColors.accentDark],
                    ),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.accent.withValues(alpha: 0.5),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                    image: employee.photoUrl != null
                        ? DecorationImage(
                            image: NetworkImage(employee.photoUrl!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: employee.photoUrl == null
                      ? Center(
                          child: Text(
                            employee.fullName.isNotEmpty
                                ? employee.fullName[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 38,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: 14),
                Text(
                  employee.fullName,
                  style: const TextStyle(
                    color:      Colors.white,
                    fontSize:   20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: AppColors.accent.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    _roleLabel(employee.role),
                    style: const TextStyle(
                      color: AppColors.accentLight,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _roleLabel(EmployeeRole r) => switch (r) {
    EmployeeRole.operator   => 'OPERATOR',
    EmployeeRole.supervisor => 'SUPERVISOR',
    EmployeeRole.manager    => 'MANAGER',
    EmployeeRole.admin      => 'ADMINISTRATOR',
    EmployeeRole.employee   => 'EMPLOYEE',
  };
}

class _DecorCircle extends StatelessWidget {
  const _DecorCircle({required this.r, required this.opacity});
  final double r, opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: r * 2,
      height: r * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: opacity),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// IDENTITY CARD  (the premium card widget)
// ═════════════════════════════════════════════════════════════════════════════

class _IdentityCard extends StatefulWidget {
  const _IdentityCard({required this.employee});
  final EmployeeEntity employee;

  @override
  State<_IdentityCard> createState() => _IdentityCardState();
}

class _IdentityCardState extends State<_IdentityCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _flipCtrl;
  bool _showFront = true;

  @override
  void initState() {
    super.initState();
    _flipCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
  }

  @override
  void dispose() {
    _flipCtrl.dispose();
    super.dispose();
  }

  void _flip() {
    setState(() => _showFront = !_showFront);
    if (_showFront) {
      _flipCtrl.reverse();
    } else {
      _flipCtrl.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _flip,
      child: AnimatedBuilder(
        animation: _flipCtrl,
        builder: (_, child) {
          final angle = _flipCtrl.value * pi;
          final isFront = angle <= pi / 2;

          return Transform(
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(angle),
            alignment: Alignment.center,
            child: isFront
                ? _CardFront(employee: widget.employee)
                : Transform(
                    transform: Matrix4.identity()..rotateY(pi),
                    alignment: Alignment.center,
                    child: _CardBack(employee: widget.employee),
                  ),
          );
        },
      ),
    );
  }
}

class _CardFront extends StatelessWidget {
  const _CardFront({required this.employee});
  final EmployeeEntity employee;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 200,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D2347), Color(0xFF1A3A6B)],
        ),
        border: Border.all(
            color: AppColors.accent.withValues(alpha: 0.35), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Background pattern
          Positioned(
            right: -20, top: -20,
            child: Container(
              width: 150, height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.accent.withValues(alpha: 0.05),
              ),
            ),
          ),
          Positioned(
            left: -30, bottom: -30,
            child: Container(
              width: 120, height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.accent.withValues(alpha: 0.04),
              ),
            ),
          ),
          // Orange accent strip
          Positioned(
            left: 0, top: 0, bottom: 0,
            child: Container(
              width: 6,
              decoration: const BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.only(
                  topLeft:    Radius.circular(24),
                  bottomLeft: Radius.circular(24),
                ),
              ),
            ),
          ),
          // Content
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.factory_rounded,
                        color: AppColors.accent, size: 18),
                    const SizedBox(width: 6),
                    const Text(
                      'FACTORY ATTENDANCE SYSTEM',
                      style: TextStyle(
                        color: AppColors.accentLight,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: employee.isActive
                            ? AppColors.success.withValues(alpha: 0.15)
                            : AppColors.error.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        employee.isActive ? 'AKTIF' : 'NON-AKTIF',
                        style: TextStyle(
                          color: employee.isActive
                              ? AppColors.success
                              : AppColors.error,
                          fontSize: 8,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  employee.fullName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  employee.employeeNumber,
                  style: TextStyle(
                    color: AppColors.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _CardField(
                        label: 'JABATAN',
                        value: _roleLabel(employee.role)),
                    _CardField(
                        label: 'DEPARTEMEN',
                        value: employee.departmentId),
                    const Text(
                      'Ketuk untuk balik ▶',
                      style: TextStyle(color: Colors.white24, fontSize: 8),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _roleLabel(EmployeeRole r) => switch (r) {
    EmployeeRole.operator   => 'Operator',
    EmployeeRole.supervisor => 'Supervisor',
    EmployeeRole.manager    => 'Manager',
    EmployeeRole.admin      => 'Admin',
    EmployeeRole.employee   => 'Employee',
  };
}

class _CardBack extends StatelessWidget {
  const _CardBack({required this.employee});
  final EmployeeEntity employee;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 200,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end:   Alignment.bottomLeft,
          colors: [Color(0xFF1A2F50), Color(0xFF0D1E35)],
        ),
        border: Border.all(
            color: AppColors.accent.withValues(alpha: 0.35), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          const Text(
            'INFORMASI TAMBAHAN',
            style: TextStyle(
              color: AppColors.accent,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),
          Row(
            children: [
              Expanded(
                  child: _CardField(
                      label: 'EMAIL',
                      value: employee.email ?? '—')),
              Expanded(
                  child: _CardField(
                      label: 'TELEPON',
                      value: employee.phoneNumber ?? '—')),
            ],
          ),
          Row(
            children: [
              Expanded(
                  child: _CardField(
                      label: 'SHIFT',
                      value: employee.shiftId)),
              if (employee.joinDate != null)
                Expanded(
                  child: _CardField(
                    label: 'BERGABUNG',
                    value: DateFormat('d MMM yyyy', 'id_ID')
                        .format(employee.joinDate!),
                  ),
                ),
            ],
          ),
          const Text(
            '◀ Ketuk untuk balik',
            style: TextStyle(color: Colors.white24, fontSize: 8),
          ),
        ],
      ),
    );
  }
}

class _CardField extends StatelessWidget {
  const _CardField({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                color: Colors.white38, fontSize: 8, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(value,
            style: const TextStyle(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// INFO SECTION
// ═════════════════════════════════════════════════════════════════════════════

class _InfoSection extends StatelessWidget {
  const _InfoSection({required this.employee});
  final EmployeeEntity employee;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        children: [
          _InfoTile(
            icon:  Icons.badge_rounded,
            label: 'Nomor Karyawan',
            value: employee.employeeNumber,
            copyable: true,
          ),
          _Divider(),
          _InfoTile(
            icon:  Icons.email_rounded,
            label: 'Email',
            value: employee.email ?? '—',
          ),
          _Divider(),
          _InfoTile(
            icon:  Icons.phone_rounded,
            label: 'Nomor Telepon',
            value: employee.phoneNumber ?? '—',
          ),
          _Divider(),
          _InfoTile(
            icon:  Icons.work_outline_rounded,
            label: 'Jabatan',
            value: _roleLabel(employee.role),
          ),
          _Divider(),
          _InfoTile(
            icon:  Icons.domain_rounded,
            label: 'Departemen ID',
            value: employee.departmentId,
          ),
          _Divider(),
          _InfoTile(
            icon:  Icons.schedule_rounded,
            label: 'Shift ID',
            value: employee.shiftId,
          ),
          if (employee.joinDate != null) ...[
            _Divider(),
            _InfoTile(
              icon:  Icons.calendar_today_rounded,
              label: 'Tanggal Bergabung',
              value: DateFormat('d MMMM yyyy', 'id_ID')
                  .format(employee.joinDate!),
            ),
          ],
        ],
      ),
    );
  }

  String _roleLabel(EmployeeRole r) => switch (r) {
    EmployeeRole.operator   => 'Operator',
    EmployeeRole.supervisor => 'Supervisor',
    EmployeeRole.manager    => 'Manager',
    EmployeeRole.admin      => 'Administrator',
    EmployeeRole.employee   => 'Employee',
  };
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    this.copyable = false,
  });

  final IconData icon;
  final String   label, value;
  final bool     copyable;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: AppColors.accent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.accent, size: 18),
      ),
      title: Text(label,
          style: const TextStyle(color: Colors.white54, fontSize: 11)),
      subtitle: Text(value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          )),
      trailing: copyable
          ? IconButton(
              icon: const Icon(Icons.copy_rounded,
                  color: Colors.white38, size: 16),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Disalin ke clipboard'),
                    duration: Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            )
          : null,
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 64,
      color: Colors.white.withValues(alpha: 0.05),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// ACTION ROW
// ═════════════════════════════════════════════════════════════════════════════

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.employee});
  final EmployeeEntity employee;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => Navigator.of(context)
                .pushNamed(Routes.leaveRequest, arguments: employee.id),
            icon: const Icon(Icons.event_note_rounded, size: 16),
            label: const Text('Ajukan Izin'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.accent,
              side: BorderSide(color: AppColors.accent.withValues(alpha: 0.5)),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => Navigator.of(context)
                .pushNamed(Routes.empHistory, arguments: employee.id),
            icon: const Icon(Icons.history_rounded, size: 16),
            label: const Text('Riwayat'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.info,
              side: BorderSide(color: AppColors.info.withValues(alpha: 0.5)),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }
}
