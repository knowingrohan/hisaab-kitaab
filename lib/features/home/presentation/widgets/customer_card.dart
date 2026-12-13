import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:hisaab_kitaab/core/models/customer.dart';
import 'package:hisaab_kitaab/core/theme/app_colors.dart';
import 'package:hisaab_kitaab/core/utils/money.dart';
import 'package:hisaab_kitaab/features/home/ledger_view.dart';
import 'package:hisaab_kitaab/features/reminders/presentation/widgets/whatsapp_send_button.dart';

class CustomerCard extends StatelessWidget {
  const CustomerCard({
    super.key,
    required this.customer,
    this.alertThreshold = 200,
  });

  final CustomerWithBalance customer;
  final int alertThreshold;

  @override
  Widget build(BuildContext context) {
    final isOverdue =
        customer.balance > 0 && customer.balance >= alertThreshold;
    final balanceColor = switch (customer.balance) {
      > 0 => AppColors.gaveRed,
      < 0 => AppColors.gotGreenText,
      _ => AppColors.textSub,
    };

    return GestureDetector(
      onTap: () => context.push('/customer/${customer.id}'),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(12),
          border: isOverdue
              ? const Border(
                  left: BorderSide(color: AppColors.warnAmber, width: 4),
                )
              : Border.all(color: AppColors.borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(isOverdue ? 12 : 16, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${customer.flatNumber} · ${customer.name}',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                        if (customer.createdByName case final name?) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Added by $name',
                            style: const TextStyle(
                              color: AppColors.textSub,
                              fontSize: 12,
                            ),
                          ),
                        ],
                        if (customer.societyName.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            customer.societyName,
                            style: const TextStyle(
                              color: AppColors.textSub,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatRupees(customer.balance.abs()),
                        style: TextStyle(
                          color: balanceColor,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _Pill(
                        label: balanceLabel(customer.balance),
                        bg: balanceColor.withValues(alpha: 0.1),
                        fg: AppColors.textPrimary,
                      ),
                      if (isOverdue) ...[
                        const SizedBox(height: 4),
                        const _Pill(
                          label: 'Overdue',
                          bg: Color(0xFFFEF3C7),
                          fg: AppColors.textPrimary,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: AppColors.borderColor),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _InfoChip(
                          label: '${formatRupees(customer.totalGave)} billed',
                        ),
                        if (customer.totalGot > 0)
                          _InfoChip(
                            label: '${formatRupees(customer.totalGot)} paid',
                            isGreen: true,
                          ),
                      ],
                    ),
                  ),
                  WhatsAppSendButton(customer: customer),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, this.isGreen = false});

  final String label;
  final bool isGreen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isGreen
            ? AppColors.gotGreen.withValues(alpha: 0.08)
            : AppColors.primaryFixed,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isGreen
              ? AppColors.gotGreenText
              : AppColors.onPrimaryFixedVariant,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
