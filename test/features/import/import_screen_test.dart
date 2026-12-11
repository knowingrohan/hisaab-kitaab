import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/models/society.dart';
import 'package:hisaab_kitaab/core/repositories/import_repository.dart';
import 'package:hisaab_kitaab/core/repositories/society_repository.dart';
import 'package:hisaab_kitaab/features/import/import_plan.dart';
import 'package:hisaab_kitaab/features/import/presentation/import_screen.dart';

class FakeImportRepository implements ImportRepository {
  final calls = <List<ImportRow>>[];
  final pending = Completer<({int added, int skipped})>();

  @override
  Future<Set<String>> fetchExistingKeys() async => {'palm|a-9'};

  @override
  Future<({int added, int skipped})> importResidents(List<ImportRow> rows) {
    calls.add(rows);
    return pending.future;
  }
}

class FakeSocietyRepository implements SocietyRepository {
  final added = <String>[];

  @override
  Future<void> add(String name) async => added.add(name);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PickedImportFile csvFile(String text) =>
    (name: 'residents.csv', bytes: Uint8List.fromList(utf8.encode(text)));

void main() {
  Future<({FakeImportRepository imports, FakeSocietyRepository societies})>
  open(WidgetTester tester, PickedImportFile file) async {
    final imports = FakeImportRepository();
    final societies = FakeSocietyRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          importFilePickerProvider.overrideWithValue(() async => file),
          importRepositoryProvider.overrideWithValue(imports),
          societyRepositoryProvider.overrideWithValue(societies),
          societiesProvider.overrideWith(
            (_) => Stream.value(const [
              Society(id: 'palm', name: 'Palm Court', sortOrder: 0),
            ]),
          ),
        ],
        child: const MaterialApp(home: ImportScreen()),
      ),
    );
    await tester.tap(find.text('Choose file'));
    await tester.pumpAndSettle();
    return (imports: imports, societies: societies);
  }

  testWidgets('unknown societies block the import until added', (tester) async {
    final fakes = await open(
      tester,
      csvFile('Society,Flat,Balance\nPalm Court,A-1,500\nNowhere,B-1,10\n'),
    );

    expect(find.text('1 to add · 1 skipped'), findsOneWidget);
    expect(find.text("Unknown society 'Nowhere'"), findsWidgets);
    final button = find.widgetWithText(FilledButton, 'Import 1 resident');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    await tester.tap(find.text('Add society'));
    await tester.pumpAndSettle();
    expect(fakes.societies.added, ['Nowhere']);
  });

  testWidgets('imports once, then reports added and skipped counts', (
    tester,
  ) async {
    final fakes = await open(
      tester,
      csvFile(
        'Society,Flat,Name,Balance\n'
        'Palm Court,A-1,Asha,"1,250"\n'
        'Palm Court,A-2,,-300\n'
        'Palm Court,A-9,Old,10\n',
      ),
    );
    expect(find.text('2 to add · 1 skipped'), findsOneWidget);
    expect(find.text("You'll get ₹1,250 · You'll give ₹300"), findsOneWidget);
    expect(find.text('Already exists'), findsOneWidget);

    final button = find.widgetWithText(FilledButton, 'Import 2 residents');
    await tester.tap(button);
    await tester.pump();
    await tester.tap(button, warnIfMissed: false);
    await tester.pump();
    expect(fakes.imports.calls, hasLength(1));
    expect(fakes.imports.calls.single.map((r) => r.name), ['Asha', 'A-2']);

    fakes.imports.pending.complete((added: 2, skipped: 0));
    await tester.pumpAndSettle();
    expect(find.text('Added 2, skipped 1'), findsOneWidget);
  });

  testWidgets('shows the format error for a file without a Flat column', (
    tester,
  ) async {
    await open(tester, csvFile('Society,Name\nPalm Court,Asha\n'));
    expect(find.text('The file needs a Flat column.'), findsOneWidget);
  });
}
