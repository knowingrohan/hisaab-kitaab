import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/models/report_row.dart';
import 'package:hisaab_kitaab/core/utils/csv_exporter.dart';
import 'package:hisaab_kitaab/core/utils/pdf_invoice_helper.dart';
import 'package:hisaab_kitaab/features/report/report_summary.dart';

ReportRow transaction(String kind, int amount, {String? note}) => ReportRow(
  kind: kind,
  name: 'Amy',
  flatNumber: 'B-2',
  societyName: 'Palm Court',
  amount: amount,
  onDate: DateTime(2026, 12, 11),
  note: note,
);

void main() {
  final rows = [
    transaction('entry', 500, note: 'Shirts, trousers'),
    transaction('entry', 300),
    transaction('payment', 200, note: 'Received ₹200'),
  ];

  test('summarizes entries, payments, and net for the period', () {
    expect(summarizeReport(rows), (gave: 800, got: 200, net: 600));
    expect(summarizeReport([]), (gave: 0, got: 0, net: 0));
  });

  test('CSV includes the Excel BOM, date, and quoted notes', () {
    final csv = reportToCsv(rows);
    expect(csv, startsWith('\uFEFFDate,Society,Flat,Name,Type,Amount,Note'));
    expect(
      csv,
      contains('2026-12-11,Palm Court,B-2,Amy,entry,500,"Shirts, trousers"'),
    );
    expect(csv, contains('payment,200,Received ₹200'));
  });

  test('CSV protects spreadsheet cells that resemble formulas', () {
    final csv = reportToCsv([transaction('entry', 500, note: '=SUM(1+1)')]);
    expect(csv, contains("entry,500,'=SUM(1+1)"));
  });

  test('PDF generates for multiple pages of ledger activity', () async {
    final pdf = await buildLedgerReportPdf(
      List.filled(125, rows.first),
      range: DateTimeRange(
        start: DateTime(2026, 12),
        end: DateTime(2026, 12, 11),
      ),
      societyName: 'Palm Court',
    );
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
  });
}
