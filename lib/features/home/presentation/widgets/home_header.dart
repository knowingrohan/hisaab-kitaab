import 'package:flutter/material.dart';

import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/core/theme/app_colors.dart';
import 'package:hisaab_kitaab/core/utils/money.dart';
import 'package:hisaab_kitaab/shared/widgets/hk_avatar.dart';
import 'package:hisaab_kitaab/shared/widgets/hk_gradient_header.dart';

/// Home header: business name and role, reports and account actions, the two
/// ledger totals, and an overdue banner when anyone is overdue.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.businessName,
    required this.role,
    required this.totals,
    required this.overdueCount,
    required this.onReports,
    required this.onOverdue,
    required this.onSettings,
    required this.onSignOut,
  });

  final String businessName;
  final UserRole? role;

  /// Null until customers have loaded.
  final ({int youllGet, int youllGive})? totals;
  final int overdueCount;
  final VoidCallback onReports;
  final VoidCallback onOverdue;
  final VoidCallback onSettings;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final totals = this.totals;
    return HKGradientHeader(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            businessName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
          if (role case final role?)
            Text(
              role.displayName,
              style: const TextStyle(
                color: Color(0xFFE2E8F0),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
        ],
      ),
      trailing: [
        if (role is AdminRole || role is StaffRole)
          IconButton(
            icon: const Icon(Icons.bar_chart_outlined, color: Colors.white),
            onPressed: onReports,
            tooltip: 'Reports',
          ),
        _AccountMenu(
          businessName: businessName,
          role: role,
          onSettings: onSettings,
          onSignOut: onSignOut,
        ),
      ],
      bottom: totals == null
          ? null
          : Column(
              spacing: 8,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: _MetricCard(
                        label: "You'll Get",
                        amount: totals.youllGet,
                        color: AppColors.gaveRed,
                      ),
                    ),
                    Expanded(
                      child: _MetricCard(
                        label: "You'll Give",
                        amount: totals.youllGive,
                        color: AppColors.gotGreenText,
                      ),
                    ),
                  ],
                ),
                if (overdueCount > 0)
                  OverdueBanner(count: overdueCount, onTap: onOverdue),
              ],
            ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final int amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.textSub, fontSize: 12),
          ),
          // Shrinks very large totals instead of clipping a digit.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatRupees(amount),
              style: TextStyle(
                color: color,
                fontSize: 21,
                fontWeight: FontWeight.w700,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class OverdueBanner extends StatelessWidget {
  const OverdueBanner({super.key, required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        color: AppColors.warnAmberLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.warnAmber, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                spacing: 8,
                children: [
                  const Icon(
                    Icons.warning_amber_outlined,
                    size: 20,
                    color: AppColors.warnAmberText,
                  ),
                  Expanded(
                    child: Text(
                      '$count overdue · Tap to collect',
                      style: const TextStyle(
                        color: AppColors.warnAmberText,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: AppColors.warnAmberText,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountMenu extends StatelessWidget {
  const _AccountMenu({
    required this.businessName,
    required this.role,
    required this.onSettings,
    required this.onSignOut,
  });

  final String businessName;
  final UserRole? role;
  final VoidCallback onSettings;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Account menu',
      position: PopupMenuPosition.under,
      color: AppColors.cardBackground,
      constraints: const BoxConstraints(minWidth: 240, maxWidth: 280),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: _AccountSummary(businessName: businessName, role: role),
        ),
        const PopupMenuDivider(),
        if (role is AdminRole)
          PopupMenuItem(
            value: onSettings,
            child: const _MenuRow(
              icon: Icons.settings_outlined,
              label: 'Settings',
              color: AppColors.textPrimary,
            ),
          ),
        PopupMenuItem(
          value: onSignOut,
          child: const _MenuRow(
            icon: Icons.logout_outlined,
            label: 'Sign out',
            color: AppColors.gaveRed,
          ),
        ),
      ],
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: HKAvatar(
            name: businessName,
            size: 34,
            backgroundColor: Colors.white.withValues(alpha: 0.2),
          ),
        ),
      ),
    );
  }
}

class _AccountSummary extends StatelessWidget {
  const _AccountSummary({required this.businessName, required this.role});

  final String businessName;
  final UserRole? role;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        spacing: 12,
        children: [
          HKAvatar(name: businessName, backgroundColor: AppColors.primary),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  businessName,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                if (role case final role?)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryFixed,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      role.displayName,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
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
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 12,
      children: [
        Icon(icon, size: 22, color: color),
        Text(label, style: TextStyle(color: color, fontSize: 14)),
      ],
    );
  }
}
