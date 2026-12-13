import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/theme/app_colors.dart';
import 'package:hisaab_kitaab/features/customer_detail/providers/customer_detail_providers.dart';
import 'package:hisaab_kitaab/features/payment/presentation/record_payment_screen.dart';

Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        customerWithBalanceProvider.overrideWith((ref, id) => Stream.value(null)),
      ],
      child: const MaterialApp(home: RecordPaymentScreen(customerId: 'c1')),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('amount ignores letters', (tester) async {
    await _pump(tester);
    final amount = find.byType(TextField).first;

    await tester.enterText(amount, '10 shirts, 5 pants');

    expect(tester.widget<TextField>(amount).controller!.text, isEmpty);
  });

  testWidgets('a decimal amount is refused, not saved as 100 times more', (
    tester,
  ) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField).first, '150.50');
    await tester.pump();
    final save = find.widgetWithText(FilledButton, 'YOU GOT ₹');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();

    await tester.tap(save);
    await tester.pump();

    expect(find.text('Please enter a valid amount'), findsOneWidget);
  });

  testWidgets('one tap on Online selects it while the amount has focus', (
    tester,
  ) async {
    await _pump(tester);
    await tester.ensureVisible(find.text('Online'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Online'));
    await tester.pumpAndSettle();

    final icon = tester.widget<Icon>(find.byIcon(Icons.phone_android_outlined));
    expect(icon.color, AppColors.gotGreen);
  });
}
