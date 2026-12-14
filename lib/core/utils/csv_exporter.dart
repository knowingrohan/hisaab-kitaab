import 'dart:io';

import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:hisaab_kitaab/core/models/customer.dart';
import 'package:hisaab_kitaab/core/models/report_row.dart';
import 'package:hisaab_kitaab/core/models/transaction_item.dart';

String reportToCsv(List<ReportRow> report) {
  final dateFormat = DateFormat('yyyy-MM-dd', 'en_US');
  final rows = [
    ['Date', 'Society', 'Flat', 'Name', 'Type', 'Amount', 'Note'],
    for (final row in report)
      [
        dateFormat.format(row.onDate),
        _spreadsheetText(row.societyName),
        _spreadsheetText(row.flatNumber),
        _spreadsheetText(row.name),
        row.kind,
        row.amount,
        _spreadsheetText(row.note ?? ''),
      ],
  ];
  return '\uFEFF${const ListToCsvConverter().convert(rows)}';
}

final _formulaPrefix = RegExp(r'^(\s*[=+\-@＝＋－＠]|[\t\r\n])');

String _spreadsheetText(String value) =>
    _formulaPrefix.hasMatch(value) ? "'$value" : value;

class CsvExporter {
  // ── All-customers summary export ──────────────────────────────────────────

  static Future<void> shareAllCustomers(
      List<CustomerWithBalance> customers) async {
    final rows = <List<dynamic>>[
      ['Name', 'Flat No.', 'Phone', 'Total Billed', 'Total Paid', 'Balance'],
    ];
    for (final c in customers) {
      rows.add([
        _spreadsheetText(c.name),
        _spreadsheetText(c.flatNumber),
        _spreadsheetText(c.phone ?? ''),
        c.totalGave,
        c.totalGot,
        c.balance,
      ]);
    }
    final csv = const ListToCsvConverter().convert(rows);
    final filename =
        'hisaab_customers_${DateFormat('yyyyMMdd').format(DateTime.now())}.csv';
    await _share(csv, filename);
  }

  // ── Per-customer transaction export ──────────────────────────────────────

  static Future<void> shareCustomerTransactions(
    CustomerWithBalance customer,
    List<TransactionItem> transactions,
  ) async {
    final rows = <List<dynamic>>[
      ['Customer', _spreadsheetText(customer.name)],
      ['Flat', _spreadsheetText(customer.flatNumber)],
      ['Phone', _spreadsheetText(customer.phone ?? '')],
      ['Total Billed', customer.totalGave],
      ['Total Paid', customer.totalGot],
      ['Balance', customer.balance],
      [],
      ['Date', 'Type', 'Amount (INR)', 'Description'],
    ];

    for (final t in transactions) {
      rows.add([
        DateFormat('dd/MM/yyyy').format(t.date),
        t.isGave ? 'Entry' : 'Payment',
        t.amount,
        _spreadsheetText(t.description ?? ''),
      ]);
    }

    final csv = const ListToCsvConverter().convert(rows);
    final safeName = customer.name.replaceAll(RegExp(r'[^\w]'), '_');
    final filename =
        'hisaab_${safeName}_${DateFormat('yyyyMMdd').format(DateTime.now())}.csv';
    await _share(csv, filename);
  }

  // ── Internal share helper ─────────────────────────────────────────────────

  static Future<void> _share(String csvContent, String filename) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsString(csvContent);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/csv', name: filename)],
      subject: filename.replaceAll('_', ' ').replaceAll('.csv', ''),
    );
  }
}
