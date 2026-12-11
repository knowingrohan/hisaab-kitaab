import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/features/import/import_parser.dart';

Uint8List csvBytes(String text) => Uint8List.fromList(utf8.encode(text));

void main() {
  test('reads the CSV fixture with trimmed, case-insensitive headers', () {
    final bytes = File('test/fixtures/import_sample.csv').readAsBytesSync();
    final rows = parseImportFile(bytes, 'residents.CSV');

    expect(rows, hasLength(10));
    expect(rows.first, {
      'society': 'Palm Court',
      'flat': 'A-1',
      'name': 'Asha',
      'phone': '98765 43210',
      'balance': '1,250',
    });
  });

  test('ignores an Excel UTF-8 BOM before the header', () {
    final rows = parseImportFile(
      csvBytes('﻿Society,Flat\nPalm Court,A-1\n'),
      'r.csv',
    );
    expect(rows.single, {'society': 'Palm Court', 'flat': 'A-1'});
  });

  test('reads the first sheet of an xlsx file', () {
    final excel = Excel.createExcel();
    final sheet = excel[excel.getDefaultSheet()!];
    sheet.appendRow([TextCellValue('Flat'), TextCellValue('SOCIETY')]);
    sheet.appendRow([TextCellValue('A-1'), TextCellValue('Palm Court')]);
    sheet.appendRow([IntCellValue(101), TextCellValue('Palm Court')]);
    sheet.appendRow([DoubleCellValue(102), TextCellValue('Palm Court')]);
    final bytes = Uint8List.fromList(excel.encode()!);

    final rows = parseImportFile(bytes, 'residents.xlsx');

    expect(rows, [
      {'flat': 'A-1', 'society': 'Palm Court'},
      {'flat': '101', 'society': 'Palm Court'},
      {'flat': '102', 'society': 'Palm Court'},
    ]);
  });

  test('throws when the Society or Flat column is missing', () {
    expect(
      () => parseImportFile(csvBytes('Name,Flat\nAsha,A-1\n'), 'r.csv'),
      throwsA(
        isA<ImportFormatException>().having(
          (e) => e.message,
          'message',
          contains('Society'),
        ),
      ),
    );
    expect(
      () => parseImportFile(csvBytes('Society\nPalm Court\n'), 'r.csv'),
      throwsA(isA<ImportFormatException>()),
    );
  });

  test('rejects files that are not CSV or xlsx', () {
    expect(
      () => parseImportFile(csvBytes('Society,Flat\n'), 'r.pdf'),
      throwsA(isA<ImportFormatException>()),
    );
  });
}
