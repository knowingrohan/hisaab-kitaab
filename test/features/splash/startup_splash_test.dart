import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/core/repositories/config_repository.dart';
import 'package:hisaab_kitaab/core/router/app_router.dart';
import 'package:hisaab_kitaab/features/auth/presentation/phone_verification_form.dart';
import 'package:hisaab_kitaab/features/intro/presentation/intro_screen.dart';
import 'package:hisaab_kitaab/features/onboarding/presentation/onboarding_screen.dart';
import 'package:hisaab_kitaab/features/splash/presentation/splash_screen.dart';

class _StartupAuth extends StateNotifier<HKAuthState> implements AuthNotifier {
  _StartupAuth(super.state);

  void resolve(HKAuthState result) => state = result;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

HKAuthAuthenticated _signedIn(UserRole role) => HKAuthAuthenticated(
  user: User(
    id: 'test-user',
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-12-11T00:00:00Z',
  ),
  role: role,
);

void main() {
  Future<GoRouter> pumpRouter(
    WidgetTester tester,
    _StartupAuth auth, {
    Stream<AppConfig?>? config,
  }) async {
    late GoRouter router;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => auth),
          appConfigProvider.overrideWith(
            (ref) => config ?? const Stream<AppConfig?>.empty(),
          ),
        ],
        child: Consumer(
          builder: (context, ref, child) {
            router = ref.watch(appRouterProvider);
            return MaterialApp.router(
              routerConfig: router,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();
    return router;
  }

  testWidgets(
    'pending auth shows splash and then Skip focuses the phone field',
    (tester) async {
      final auth = _StartupAuth(const HKAuthLoading());
      await pumpRouter(tester, auth);
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('Santhe Ledger'), findsOneWidget);

      auth.resolve(const HKAuthUnauthenticated());
      await tester.pump();
      await tester.pump();
      expect(find.byType(IntroScreen), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      final phoneField = tester.widget<TextField>(find.byType(TextField).first);
      expect(phoneField.focusNode?.hasFocus, isTrue);
    },
  );

  testWidgets(
    'signed-out startup swipes slides with sign-in on the same screen',
    (tester) async {
      final router = await pumpRouter(
        tester,
        _StartupAuth(const HKAuthUnauthenticated()),
      );
      expect(router.routerDelegate.currentConfiguration.uri.path, '/intro');
      expect(find.byType(SplashScreen), findsNothing);

      await tester.drag(find.byType(PageView), const Offset(-330, 0));
      await tester.pumpAndSettle();
      expect(router.routerDelegate.currentConfiguration.uri.path, '/intro');
      expect(
        tester.getCenter(find.text('Pickups, dues & payments.')).dx,
        inInclusiveRange(0, 800),
      );

      expect(find.byType(PhoneVerificationForm), findsOneWidget);
      expect(find.text('Send code on WhatsApp').hitTestable(), findsOneWidget);
    },
  );

  testWidgets('signed-in routing and later sign-out bypass the intro', (
    tester,
  ) async {
    final auth = _StartupAuth(_signedIn(const UnknownRole()));
    final router = await pumpRouter(tester, auth);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/no-access');

    router.go('/intro');
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, '/no-access');
    auth.resolve(const HKAuthUnauthenticated());
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, '/intro');
    expect(find.byType(PhoneVerificationForm), findsOneWidget);
  });

  testWidgets('intro copy and actions remain reachable with large text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(
            (ref) => _StartupAuth(const HKAuthUnauthenticated()),
          ),
        ],
        child: MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 320),
              padding: EdgeInsets.only(top: 24, bottom: 24),
              disableAnimations: true,
              textScaler: TextScaler.linear(2),
            ),
            child: const IntroScreen(),
          ),
        ),
      ),
    );

    expect(find.text('Skip').hitTestable(), findsOneWidget);
    await tester.ensureVisible(find.text('Bye-bye, paper register.'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Bye-bye, paper register.')).dy,
      inInclusiveRange(24, tester.getBottomLeft(find.byType(PageView)).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin remains on splash until onboarding config arrives', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 892));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final config = StreamController<AppConfig?>();
    addTearDown(config.close);
    final auth = _StartupAuth(const HKAuthLoading());
    final router = await pumpRouter(tester, auth, config: config.stream);

    auth.resolve(_signedIn(const AdminRole(isDeveloper: false)));
    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/splash');

    config.add(null);
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('reduced motion and large text fit a compact safe area', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 320),
            padding: EdgeInsets.only(top: 24, bottom: 24),
            disableAnimations: true,
            textScaler: TextScaler.linear(2),
          ),
          child: const SplashScreen(),
        ),
      ),
    );

    final entrance = find.descendant(
      of: find.byType(SplashScreen),
      matching: find.byType(FadeTransition),
    );
    expect(tester.widget<FadeTransition>(entrance).opacity.value, 1);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      isNotNull,
    );

    final footer = find.byType(LinearProgressIndicator);
    await tester.ensureVisible(footer);
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(footer).dy, lessThanOrEqualTo(296));
    expect(tester.takeException(), isNull);
  });
}
