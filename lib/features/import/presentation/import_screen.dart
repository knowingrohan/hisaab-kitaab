import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:hisaab_kitaab/core/repositories/import_repository.dart';
import 'package:hisaab_kitaab/core/repositories/society_repository.dart';
import 'package:hisaab_kitaab/core/theme/app_colors.dart';
import 'package:hisaab_kitaab/features/import/import_parser.dart';
import 'package:hisaab_kitaab/features/import/import_plan.dart';
import 'package:hisaab_kitaab/shared/widgets/hk_gradient_header.dart';

typedef PickedImportFile = ({String name, Uint8List bytes});

/// Opens the system file picker. Overridden in tests.
final importFilePickerProvider = Provider<Future<PickedImportFile?> Function()>(
  (ref) {
    return () async {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv', 'xlsx'],
        withData: true,
      );
      final file = result?.files.singleOrNull;
      final bytes = file?.bytes;
      if (file == null || bytes == null) return null;
      return (name: file.name, bytes: bytes);
    };
  },
);

final _existingKeysProvider = FutureProvider.autoDispose<Set<String>>(
  (ref) => ref.watch(importRepositoryProvider).fetchExistingKeys(),
);

final _money = NumberFormat.decimalPattern('en_IN');

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  ({String name, List<Map<String, String>> rows})? _file;
  String? _error;
  String? _result;
  bool _busy = false;

  Future<void> _pick() async {
    final picked = await ref.read(importFilePickerProvider)();
    if (picked == null || !mounted) return;
    setState(() {
      _result = null;
      try {
        _file = (
          name: picked.name,
          rows: parseImportFile(picked.bytes, picked.name),
        );
        _error = null;
      } on ImportFormatException catch (e) {
        _file = null;
        _error = e.message;
      }
    });
  }

  Future<void> _run(Future<void> Function() action, String failure) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(failure)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addSociety(String name) => _run(
    () => ref.read(societyRepositoryProvider).add(name),
    'Could not add society "$name". Check your connection and try again.',
  );

  Future<void> _import(ImportPlan plan) => _run(() async {
    final counts = await ref
        .read(importRepositoryProvider)
        .importResidents(plan.toAdd);
    if (!mounted) return;
    ref.invalidate(_existingKeysProvider);
    setState(() {
      _file = null;
      _result =
          'Added ${counts.added}, skipped '
          '${counts.skipped + plan.skipped.length}';
    });
  }, 'Could not import residents. Nothing was saved; please try again.');

  @override
  Widget build(BuildContext context) {
    final file = _file;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: Column(
        children: [
          HKGradientHeader(
            leading: HKHeaderIconButton(
              icon: Icons.arrow_back,
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: Text(
              'Import residents',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(color: Colors.white),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Choose a .csv or .xlsx file with the columns Society, '
                  'Flat, Name, Phone and Balance. A positive balance is owed '
                  'to you; a negative one is owed to the resident.',
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pick,
                  icon: const Icon(Icons.upload_file_outlined),
                  label: Text(file == null ? 'Choose file' : file.name),
                ),
                if (_error case final error?) _Message(error, isError: true),
                if (_result case final result?) _Message(result),
                if (file != null) ..._preview(file.rows),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _preview(List<Map<String, String>> rows) {
    final societies = ref.watch(societiesProvider);
    final existingKeys = ref.watch(_existingKeysProvider);
    if (societies.hasError || existingKeys.hasError) {
      return [
        const _Message('Could not load residents.', isError: true),
        TextButton(
          onPressed: () => ref
            ..invalidate(societiesProvider)
            ..invalidate(_existingKeysProvider),
          child: const Text('Retry'),
        ),
      ];
    }
    final societyList = societies.valueOrNull;
    final keys = existingKeys.valueOrNull;
    if (societyList == null || keys == null) {
      return const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    final plan = buildImportPlan(
      rows,
      societyIdsByLowerName: {
        for (final s in societyList) s.name.trim().toLowerCase(): s.id,
      },
      existingKeys: keys,
    );
    final count = plan.toAdd.length;
    final canImport = !_busy && count > 0 && plan.unknownSocieties.isEmpty;

    return [
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$count to add · ${plan.skipped.length} skipped'),
              const SizedBox(height: 4),
              Text(
                "You'll get ₹${_money.format(plan.totalToGet)} · "
                "You'll give ₹${_money.format(plan.totalToGive)}",
              ),
            ],
          ),
        ),
      ),
      for (final name in plan.unknownSocieties)
        ListTile(
          leading: const Icon(Icons.warning_amber, color: AppColors.warnAmber),
          title: Text("Unknown society '$name'"),
          trailing: TextButton(
            onPressed: _busy ? null : () => _addSociety(name),
            child: const Text('Add society'),
          ),
        ),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: canImport ? () => _import(plan) : null,
        child: Text('Import $count resident${count == 1 ? '' : 's'}'),
      ),
      if (plan.skipped.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text('Skipped rows', style: Theme.of(context).textTheme.titleSmall),
        for (final row in plan.skipped)
          ListTile(
            dense: true,
            title: Text('Line ${row.line}'),
            subtitle: Text(row.reason),
          ),
      ],
    ];
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.isError = false});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        text,
        style: TextStyle(
          color: isError ? AppColors.gaveRed : AppColors.gotGreen,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
