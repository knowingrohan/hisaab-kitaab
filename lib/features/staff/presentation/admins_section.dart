import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:hisaab_kitaab/core/repositories/admin_repository.dart';
import 'package:hisaab_kitaab/core/theme/app_colors.dart';
import 'package:hisaab_kitaab/core/utils/phone.dart';
import 'package:hisaab_kitaab/core/utils/save_error.dart';

/// Normalised phone of the signed-in user, or null.
final signedInPhoneProvider = Provider<String?>((ref) {
  final raw = Supabase.instance.client.auth.currentUser?.phone;
  return raw == null ? null : normalizeIndianPhone(raw);
});

class AdminsSection extends ConsumerWidget {
  const AdminsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final admins = ref.watch(adminsProvider);
    final myPhone = ref.watch(signedInPhoneProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Admins',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => _showAddDialog(context, ref),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add admin'),
            ),
          ],
        ),
        admins.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => const Text('Could not load admins'),
          data: (list) => Column(
            children: [
              for (final a in list)
                _AdminTile(
                  admin: a,
                  canRemove: !a.isDeveloper && a.phone != myPhone,
                  onRemove: () => _confirmRemove(context, ref, a),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showAddDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: const Text('Add admin'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name required' : null,
              ),
              TextFormField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
                validator: (v) => normalizeIndianPhone(v ?? '') == null
                    ? 'Enter a 10-digit mobile number'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.of(ctx).pop(true);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    final name = nameCtrl.text.trim();
    final phone = phoneCtrl.text;
    nameCtrl.dispose();
    phoneCtrl.dispose();
    if (ok != true || !context.mounted) return;
    await _run(
      context,
      () => ref.read(adminRepositoryProvider).add(name: name, phone: phone),
    );
  }

  Future<void> _confirmRemove(
    BuildContext context,
    WidgetRef ref,
    AdminMember admin,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove admin'),
        content: Text('Remove ${admin.name}? They will lose admin access.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.gaveRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _run(
      context,
      () => ref.read(adminRepositoryProvider).remove(admin.id),
    );
  }

  Future<void> _run(BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } on Exception catch (e) {
      if (context.mounted) _toast(context, saveErrorMessage(e));
    }
  }

  void _toast(BuildContext context, String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

class _AdminTile extends StatelessWidget {
  const _AdminTile({
    required this.admin,
    required this.canRemove,
    required this.onRemove,
  });

  final AdminMember admin;
  final bool canRemove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(admin.name),
      subtitle: Text(formatIndianPhone(admin.phone)),
      trailing: admin.isDeveloper
          ? const Text(
              'Developer',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            )
          : canRemove
          ? IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.delete_outline, color: AppColors.gaveRed),
              onPressed: onRemove,
            )
          : null,
    );
  }
}
