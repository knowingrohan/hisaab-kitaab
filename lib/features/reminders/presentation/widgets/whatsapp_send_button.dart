import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/models/customer.dart';
import 'package:hisaab_kitaab/core/repositories/billing_repository.dart';
import 'package:hisaab_kitaab/core/theme/app_colors.dart';
import 'package:hisaab_kitaab/features/reminders/presentation/bill_results_sheet.dart';

/// WhatsApp pill that sends the bill template to one customer through the
/// WhatsApp Business API (send-bills worker). Hidden for roles that can't bill.
class WhatsAppSendButton extends ConsumerWidget {
  const WhatsAppSendButton({
    super.key,
    required this.customer,
    this.label = 'WhatsApp',
  });

  final CustomerWithBalance customer;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!canSendBills(ref.watch(currentRoleProvider))) {
      return const SizedBox.shrink();
    }
    return Semantics(
      button: true,
      label: 'Send WhatsApp bill to ${customer.name}',
      child: GestureDetector(
        onTap: () => sendWhatsAppTemplate(context, customer),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.whatsappGreen.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FaIcon(
                FontAwesomeIcons.whatsapp,
                size: 14,
                color: AppColors.whatsappGreen,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.whatsappGreen,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Confirms, then queues the WhatsApp bill template for [customer].
Future<void> sendWhatsAppTemplate(
  BuildContext context,
  CustomerWithBalance customer,
) async {
  final hasPhone = customer.phone?.trim().isNotEmpty ?? false;
  final reason = !hasPhone
      ? 'No phone number saved for this customer'
      : customer.balance <= 0
      ? 'Nothing due for this customer'
      : null;
  if (reason != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(reason)));
    return;
  }
  await confirmAndSendBills(
    context,
    preview: BillingPreview(count: 1, total: customer.balance, noPhone: 0),
    customerId: customer.id,
  );
}
