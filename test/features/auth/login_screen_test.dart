import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/features/auth/presentation/login_screen.dart';

class _FakeAuth extends StateNotifier<HKAuthState> implements AuthNotifier {
  _FakeAuth() : super(const HKAuthUnauthenticated());
  int requestCalls = 0;

  @override
  Future<void> requestCode(String phone, LoginChannel channel) {
    requestCalls++;
    return gate.future;
  }

  Completer<void> gate = Completer<void>();

  @override
  Future<void> verifyCode(String phone, String code) async {}

  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets('invalid number shows error and never calls the notifier', (
    tester,
  ) async {
    final fake = _FakeAuth();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith((ref) => fake)],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    await tester.enterText(find.byType(TextField), '12345');
    await tester.tap(find.text('Send code on WhatsApp'));
    await tester.pump();

    expect(find.text('Enter a 10-digit mobile number'), findsOneWidget);
    expect(fake.requestCalls, 0);
  });

  Future<_FakeAuth> pump(WidgetTester tester) async {
    final fake = _FakeAuth();
    await tester.pumpWidget(ProviderScope(
      overrides: [authProvider.overrideWith((ref) => fake)],
      child: const MaterialApp(home: LoginScreen()),
    ));
    return fake;
  }

  testWidgets('double tap sends the code request once', (tester) async {
    final fake = await pump(tester);

    await tester.enterText(find.byType(TextField), '9876543210');
    await tester.tap(find.text('Send code on WhatsApp'));
    await tester.tap(find.text('Send code on WhatsApp'));
    await tester.pump();

    expect(fake.requestCalls, 1);
    fake.gate.complete();
    await tester.pump();
  });

  testWidgets('number is read-only after send and Change number resets',
      (tester) async {
    final fake = await pump(tester);
    fake.gate.complete();

    await tester.enterText(find.byType(TextField), '9876543210');
    await tester.tap(find.text('Send code on WhatsApp'));
    await tester.pump();
    await tester.pump();

    expect(tester.widget<TextField>(find.byType(TextField).first).readOnly,
        isTrue);
    await tester.tap(find.text('Change number'));
    await tester.pump();

    expect(find.text('Send code on WhatsApp'), findsOneWidget);
    expect(find.text('Send code by SMS'), findsOneWidget);
    expect(find.text('Change number'), findsNothing);
  });
}
