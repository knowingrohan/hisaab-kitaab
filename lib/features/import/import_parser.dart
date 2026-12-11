import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';

class ImportFormatException implements Exception {
  const ImportFormatException(this.message);
  final String message;

  @override
  String toString() => message;
}

const _requiredHeaders = ['society', 'flat'];

/// Reads a `.csv` or `.xlsx` (first sheet) into one map per data row, keyed by
/// the lower-cased, trimmed header. Blank rows are kept (as all-empty maps) so
/// that row positions still match the file's line numbers.
List<Map<String, String>> parseImportFile(Uint8List bytes, String fileName) {
  final lowerName = fileName.toLowerCase();
  final table = switch (lowerName) {
    _ when lowerName.endsWith('.csv') => _readCsv(bytes),
    _ when lowerName.endsWith('.xlsx') => _readXlsx(bytes),
    _ => throw const ImportFormatException('Choose a .csv or .xlsx file.'),
  };
  if (table.isEmpty) throw const ImportFormatException('The file is empty.');

  final headers = [for (final h in table.first) h.trim().toLowerCase()];
  for (final required in _requiredHeaders) {
    if (!headers.contains(required)) {
      throw ImportFormatException(
        'The file needs a ${_capitalize(required)} column.',
      );
    }
  }

  return [
    for (final cells in table.skip(1))
      {
        for (var i = 0; i < headers.length; i++)
          if (headers[i].isNotEmpty)
            headers[i]: i < cells.length ? cells[i].trim() : '',
      },
  ];
}

List<List<String>> _readCsv(Uint8List bytes) {
  var text = utf8.decode(bytes, allowMalformed: true);
  if (text.startsWith('﻿')) text = text.substring(1);
  text = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  return const CsvToListConverter(eol: '\n', shouldParseNumbers: false)
      .convert<dynamic>(text)
      .map((row) => [for (final cell in row) '$cell'])
      .toList();
}

List<List<String>> _readXlsx(Uint8List bytes) {
  final Excel excel;
  try {
    excel = Excel.decodeBytes(bytes);
  } on Exception {
    throw const ImportFormatException('This Excel file could not be read.');
  }
  final sheet = excel.tables.values.firstOrNull;
  if (sheet == null) return const [];
  return [
    for (final row in sheet.rows) [for (final cell in row) _cellText(cell)],
  ];
}

// Excel stores many whole numbers (flats, phones, balances) as doubles.
String _cellText(Data? cell) => switch (cell?.value) {
  null => '',
  DoubleCellValue(:final value) when value == value.truncateToDouble() =>
    value.toInt().toString(),
  final value => value.toString(),
};

String _capitalize(String s) => s[0].toUpperCase() + s.substring(1);
