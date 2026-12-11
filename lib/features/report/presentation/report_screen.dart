import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/core/models/report_row.dart';
import 'package:hisaab_kitaab/core/models/society.dart';
import 'package:hisaab_kitaab/core/repositories/report_repository.dart';
import 'package:hisaab_kitaab/core/repositories/society_repository.dart';
import 'package:hisaab_kitaab/core/theme/app_colors.dart';
import 'package:hisaab_kitaab/core/utils/csv_exporter.dart';
import 'package:hisaab_kitaab/core/utils/pdf_invoice_helper.dart';
import 'package:hisaab_kitaab/features/report/report_summary.dart';
import 'package:hisaab_kitaab/shared/widgets/hk_gradient_header.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

typedef _ReportQuery = ({DateTimeRange range, String? societyId});

final _reportRowsProvider = FutureProvider.autoDispose
    .family<List<ReportRow>, _ReportQuery>((ref, query) {
      return ref
          .watch(reportRepositoryProvider)
          .fetch(query.range.start, query.range.end, query.societyId);
    });

enum _ExportFormat { pdf, csv }

class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key});

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  late DateTimeRange _range;
  String? _selectedSocietyId;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    final today = DateUtils.dateOnly(DateTime.now());
    _range = DateTimeRange(
      start: DateTime(today.year, today.month),
      end: today,
    );
  }

  Future<void> _pickRange() async {
    final range = await showDateRangePicker(
      context: context,
      initialDateRange: _range,
      firstDate: DateTime(2020),
      lastDate: DateUtils.dateOnly(DateTime.now()),
    );
    if (range == null || !mounted) return;
    setState(() => _range = range);
  }

  Future<void> _export(
    _ExportFormat format,
    List<ReportRow> rows,
    DateTimeRange range,
    String societyName,
    Rect? anchor,
  ) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final isPdf = format == _ExportFormat.pdf;
      final bytes = isPdf
          ? await buildLedgerReportPdf(
              rows,
              range: range,
              societyName: societyName,
            )
          : utf8.encode(reportToCsv(rows));
      if (!mounted) return;
      final day = DateFormat('yyyy-MM-dd', 'en_US');
      final filename =
          'ledger_report_${day.format(range.start)}_to_${day.format(range.end)}.${format.name}';
      await Share.shareXFiles(
        [
          XFile.fromData(
            bytes,
            mimeType: isPdf ? 'application/pdf' : 'text/csv',
          ),
        ],
        subject: 'Ledger report',
        fileNameOverrides: [filename],
        sharePositionOrigin: anchor,
      );
    } on Exception {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not export the ${format.name.toUpperCase()} report.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentRoleProvider);
    final isAdmin = role is AdminRole;
    final staffSocietyId = role is StaffRole ? role.societyId : null;
    final canViewReport = isAdmin || staffSocietyId != null;

    if (!canViewReport) {
      return Scaffold(
        body: Column(
          children: [
            const _ReportHeader(),
            Expanded(
              child: Center(
                child: Text(
                  role is StaffRole
                      ? 'You do not have an assigned society.'
                      : 'The ledger report is unavailable.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final societies =
        ref.watch(societiesProvider).valueOrNull ?? const <Society>[];
    final societyId = isAdmin ? _selectedSocietyId : staffSocietyId;
    final society = societies.where((item) => item.id == societyId).firstOrNull;
    final societyName = societyId == null
        ? 'All societies'
        : society?.name ?? 'Selected society';
    final range = _range;
    final report = _reportRowsProvider((range: range, societyId: societyId));
    final result = ref.watch(report);

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: _ReportHeader()),
          SliverToBoxAdapter(
            child: _ReportFilters(
              range: range,
              onPickRange: _exporting ? null : _pickRange,
              societies: societies,
              selectedSociety: society,
              societyName: societyName,
              isAdmin: isAdmin,
              onSocietyChanged: _exporting
                  ? null
                  : (value) => setState(() {
                      _selectedSocietyId = value.isEmpty ? null : value;
                    }),
            ),
          ),
          ...result.when(
            skipLoadingOnRefresh: false,
            loading: () => const [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (_, _) => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Could not load the report.'),
                      TextButton(
                        onPressed: () => ref.invalidate(report),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            data: (rows) => [
              SliverToBoxAdapter(child: _ReportTotals(rows: rows)),
              if (rows.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('No transactions in this period.')),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  sliver: SliverList.builder(
                    itemCount: rows.length,
                    itemBuilder: (context, index) =>
                        _ReportTransaction(row: rows[index]),
                  ),
                ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: result.whenOrNull(
        skipLoadingOnRefresh: false,
        data: (rows) => SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Builder(
            builder: (context) {
              Rect? anchor() {
                final box = context.findRenderObject();
                if (box is! RenderBox || !box.hasSize) return null;
                return box.localToGlobal(Offset.zero) & box.size;
              }

              return Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  FilledButton.icon(
                    onPressed: _exporting
                        ? null
                        : () => _export(
                            _ExportFormat.pdf,
                            rows,
                            range,
                            societyName,
                            anchor(),
                          ),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Export PDF'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _exporting
                        ? null
                        : () => _export(
                            _ExportFormat.csv,
                            rows,
                            range,
                            societyName,
                            anchor(),
                          ),
                    icon: const Icon(Icons.table_chart_outlined),
                    label: const Text('Export CSV'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ReportHeader extends StatelessWidget {
  const _ReportHeader();

  @override
  Widget build(BuildContext context) {
    return HKGradientHeader(
      leading: HKHeaderIconButton(
        icon: Icons.arrow_back,
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      title: Text(
        'Ledger report',
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(color: Colors.white),
      ),
    );
  }
}

class _ReportFilters extends StatelessWidget {
  const _ReportFilters({
    required this.range,
    required this.onPickRange,
    required this.societies,
    required this.selectedSociety,
    required this.societyName,
    required this.isAdmin,
    required this.onSocietyChanged,
  });

  final DateTimeRange range;
  final VoidCallback? onPickRange;
  final List<Society> societies;
  final Society? selectedSociety;
  final String societyName;
  final bool isAdmin;
  final ValueChanged<String>? onSocietyChanged;

  @override
  Widget build(BuildContext context) {
    final date = DateFormat.yMMMd();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: onPickRange,
            icon: const Icon(Icons.date_range_outlined),
            label: Text(
              '${date.format(range.start)} – ${date.format(range.end)}',
            ),
          ),
          const SizedBox(height: 12),
          InputDecorator(
            decoration: const InputDecoration(labelText: 'Society'),
            child: isAdmin
                ? DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value:
                          selectedSociety?.id ??
                          (societyName == 'All societies' ? '' : null),
                      hint: Text(societyName),
                      isExpanded: true,
                      isDense: true,
                      items: [
                        const DropdownMenuItem(value: '', child: Text('All')),
                        for (final society in societies)
                          DropdownMenuItem(
                            value: society.id,
                            child: Text(
                              society.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: onSocietyChanged == null
                          ? null
                          : (value) {
                              if (value != null) onSocietyChanged!(value);
                            },
                    ),
                  )
                : Text(societyName),
          ),
        ],
      ),
    );
  }
}

class _ReportTotals extends StatelessWidget {
  const _ReportTotals({required this.rows});

  final List<ReportRow> rows;

  @override
  Widget build(BuildContext context) {
    final totals = summarizeReport(rows);
    final money = NumberFormat.decimalPattern('en_IN');
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final item in [
              (
                label: 'You Gave',
                amount: totals.gave,
                color: AppColors.gaveRed,
              ),
              (label: 'You Got', amount: totals.got, color: AppColors.gotGreen),
              (label: 'Net', amount: totals.net, color: AppColors.primary),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.label, style: textTheme.labelMedium),
                      const SizedBox(height: 4),
                      Text(
                        '₹${money.format(item.amount)}',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: item.color,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReportTransaction extends StatelessWidget {
  const _ReportTransaction({required this.row});

  final ReportRow row;

  @override
  Widget build(BuildContext context) {
    final date = DateFormat('d MMM yyyy').format(row.onDate);
    final note = row.note;
    return ListTile(
      title: Text(row.name),
      subtitle: Text(
        [
          '${row.flatNumber} · ${row.societyName}',
          '$date · ${row.typeLabel}',
          if (note != null && note.isNotEmpty) note,
        ].join('\n'),
      ),
      trailing: Text(
        '₹${row.amount}',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: row.isEntry ? AppColors.gaveRed : AppColors.gotGreen,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
