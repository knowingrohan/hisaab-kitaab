import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/repositories/admin_repository.dart';
import 'package:hisaab_kitaab/features/staff/presentation/admins_section.dart';

void main() {
  testWidgets('developer row has no remove button', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          signedInPhoneProvider.overrideWithValue(null),
          adminsProvider.overrideWith(
            (ref) => Stream.value(const [
              AdminMember(
                id: '1',
                name: 'Dev',
                phone: '919876543210',
                isDeveloper: true,
              ),
              AdminMember(
                id: '2',
                name: 'Owner',
                phone: '919876543211',
                isDeveloper: false,
              ),
            ]),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminsSection())),
      ),
    );
    await tester.pump();

    expect(find.text('Developer'), findsOneWidget);
    expect(find.text('+91 98765 43210'), findsOneWidget);
    expect(find.byTooltip('Remove'), findsOneWidget);
  });

  testWidgets('own row has no remove button', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          signedInPhoneProvider.overrideWithValue('919876543211'),
          adminsProvider.overrideWith(
            (ref) => Stream.value(const [
              AdminMember(
                id: '2',
                name: 'Owner',
                phone: '919876543211',
                isDeveloper: false,
              ),
            ]),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminsSection())),
      ),
    );
    await tester.pump();

    expect(find.byTooltip('Remove'), findsNothing);
  });
}
