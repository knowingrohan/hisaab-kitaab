import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/core/models/customer.dart';
import 'package:hisaab_kitaab/core/models/society.dart';
import 'package:hisaab_kitaab/core/repositories/config_repository.dart';
import 'package:hisaab_kitaab/features/home/presentation/home_screen.dart';
import 'package:hisaab_kitaab/features/home/presentation/widgets/customer_card.dart';
import 'package:hisaab_kitaab/features/home/presentation/widgets/home_filter_bar.dart';
import 'package:hisaab_kitaab/features/home/presentation/widgets/home_header.dart';
import 'package:hisaab_kitaab/features/home/providers/home_providers.dart';

const _admin = AdminRole(isDeveloper: false);
const _staff = StaffRole({}, societyId: 's1');
const _longName = 'Shivaswamy Iron & Laundry';

CustomerWithBalance _customer(
  String id,
  String name,
  int balance, {
  String societyId = 's1',
}) => CustomerWithBalance(
  customer: Customer(
    id: id,
    name: name,
    flatNumber: 'A-$id',
    societyId: societyId,
    societyName: societyId == 's1' ? 'Green Valley' : 'Sunrise Heights',
    isActive: true,
    createdAt: DateTime(2026),
  ),
  balance: balance,
  totalGave: balance > 0 ? balance : 0,
  totalGot: balance < 0 ? -balance : 0,
);

final _customers = [
  _customer('1', 'Amy', 124500),
  _customer('2', 'Bala', -8200),
  _customer('3', 'Chitra', 0, societyId: 's2'),
  for (var i = 4; i < 12; i++) _customer('$i', 'Resident $i', 0),
];

Future<void> _pump(
  WidgetTester tester, {
  UserRole role = _admin,
  int overdue = 3,
  double textScale = 1,
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  GoRoute page(String name) => GoRoute(
    path: name,
    builder: (_, _) => Scaffold(body: Text('page:$name')),
  );
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const HomeScreen(),
        routes: [page('report'), page('settings'), page('reminders')],
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentRoleProvider.overrideWithValue(role),
        appConfigProvider.overrideWith(
          (_) => Stream.value(
            const AppConfig(
              ownerName: 'Owner',
              businessName: _longName,
              thresholdAmount: 200,
              language: 'en',
              appLockEnabled: false,
            ),
          ),
        ),
        customersWithBalanceProvider.overrideWith(
          (_) => Stream.value(_customers),
        ),
        societiesProvider.overrideWith(
          (_) => Stream.value(const [
            Society(id: 's1', name: 'Green Valley', sortOrder: 1),
            Society(id: 's2', name: 'Sunrise Heights', sortOrder: 2),
          ]),
        ),
        overdueCountProvider.overrideWithValue(overdue),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows role and Indian-format totals', (tester) async {
    await _pump(tester);
    final header = find.byType(HomeHeader);
    Finder inHeader(String text) =>
        find.descendant(of: header, matching: find.text(text));

    expect(inHeader(_longName), findsOneWidget);
    expect(inHeader('Admin'), findsOneWidget);
    expect(inHeader('₹1,24,500'), findsOneWidget);
    expect(inHeader('₹8,200'), findsOneWidget);
  });

  testWidgets('overdue banner opens reminders', (tester) async {
    await _pump(tester, overdue: 12);
    await tester.tap(find.text('12 overdue · Tap to collect'));
    await tester.pumpAndSettle();
    expect(find.text('page:reminders'), findsOneWidget);
  });

  testWidgets('no overdue customers removes the banner', (tester) async {
    await _pump(tester, role: _staff, overdue: 0);
    expect(find.textContaining('Tap to collect'), findsNothing);
  });

  testWidgets('admin menu opens settings', (tester) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Account menu'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('page:settings'), findsOneWidget);
  });

  testWidgets('staff menu has sign out but no settings', (tester) async {
    await _pump(tester, role: _staff);
    await tester.tap(find.byTooltip('Account menu'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
  });

  testWidgets('society menu filters the list and can be cleared', (
    tester,
  ) async {
    await _pump(tester);
    await tester.ensureVisible(find.text('All Societies'));
    await tester.tap(find.text('All Societies'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sunrise Heights').last);
    await tester.pumpAndSettle();
    expect(find.byType(CustomerCard), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(HomeFilterBar),
        matching: find.text('Sunrise Heights'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('All Societies').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Amy'), findsOneWidget);
  });

  testWidgets('search widens while typing and keeps its query after', (
    tester,
  ) async {
    await _pump(tester);
    final field = find.byType(TextField);
    final compactWidth = tester.getSize(field).width;

    await tester.tap(field);
    await tester.enterText(field, 'bala');
    await tester.pumpAndSettle();
    expect(tester.getSize(field).width, greaterThan(compactWidth * 2));
    expect(find.byType(CustomerCard), findsOneWidget);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(tester.getSize(field).width, compactWidth);
    expect(find.byType(CustomerCard), findsOneWidget);
  });

  testWidgets('header and filters stay put while the list scrolls', (
    tester,
  ) async {
    await _pump(tester);
    final header = tester.getTopLeft(find.byType(HomeHeader));
    final bar = tester.getTopLeft(find.byType(HomeFilterBar));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(HomeHeader)), header);
    expect(tester.getTopLeft(find.byType(HomeFilterBar)), bar);
  });

  testWidgets('on short screens only the filters stay pinned', (tester) async {
    await _pump(tester, size: const Size(800, 360));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(HomeFilterBar)).dy, 0);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('touch targets hold and nothing overflows at ${scale}x text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, overdue: 12, textScale: scale);
      expect(tester.takeException(), isNull);
      for (final target in [
        find.widgetWithIcon(IconButton, Icons.bar_chart_outlined),
        find.byTooltip('Account menu'),
        find.widgetWithIcon(IconButton, Icons.sort),
        find.byType(TextField),
        find.byType(OverdueBanner),
      ]) {
        final size = tester.getSize(target);
        expect(size.height, greaterThanOrEqualTo(48), reason: '$target');
        expect(size.width, greaterThanOrEqualTo(48), reason: '$target');
      }
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  }
}
