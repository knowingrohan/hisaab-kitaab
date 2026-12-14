import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/core/repositories/config_repository.dart';
import 'package:hisaab_kitaab/features/add_entry/presentation/add_entry_screen.dart';
import 'package:hisaab_kitaab/features/auth/presentation/no_access_screen.dart';
import 'package:hisaab_kitaab/features/auth/presentation/registration_screen.dart';
import 'package:hisaab_kitaab/features/customer_detail/presentation/customer_detail_screen.dart';
import 'package:hisaab_kitaab/features/customer_detail/presentation/pdf_report_screen.dart';
import 'package:hisaab_kitaab/features/customer_home/presentation/customer_home_screen.dart';
import 'package:hisaab_kitaab/features/home/presentation/home_screen.dart';
import 'package:hisaab_kitaab/features/import/presentation/import_screen.dart';
import 'package:hisaab_kitaab/features/intro/presentation/intro_screen.dart';
import 'package:hisaab_kitaab/features/onboarding/presentation/onboarding_screen.dart';
import 'package:hisaab_kitaab/features/onboarding/providers/onboarding_provider.dart';
import 'package:hisaab_kitaab/features/payment/presentation/record_payment_screen.dart';
import 'package:hisaab_kitaab/features/reminders/presentation/overdue_reminders_screen.dart';
import 'package:hisaab_kitaab/features/report/presentation/report_screen.dart';
import 'package:hisaab_kitaab/features/settings/presentation/pending_customers_screen.dart';
import 'package:hisaab_kitaab/features/settings/presentation/settings_screen.dart';
import 'package:hisaab_kitaab/features/splash/presentation/splash_screen.dart';
import 'package:hisaab_kitaab/features/staff/presentation/staff_settings_screen.dart';

const _splashPath = '/splash';
const _introPath = '/intro';

class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(authProvider, (previous, next) => notifyListeners());
    ref.listen(onboardingDoneProvider, (previous, next) => notifyListeners());
    // Config errors also release startup when the onboarding result stays null.
    ref.listen(
      appConfigProvider.select((config) => config.hasError),
      (previous, next) => notifyListeners(),
    );
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  final router = GoRouter(
    navigatorKey: GlobalKey<NavigatorState>(),
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final onSplash = state.matchedLocation == _splashPath;

      String? waitForStartup() => onSplash
          ? null
          : Uri(
              path: _splashPath,
              queryParameters: {'from': state.uri.toString()},
            ).toString();

      if (auth is HKAuthLoading) return waitForStartup();

      final requested = onSplash ? _splashDestination(state.uri) : state.uri;
      final loc = requested.path;
      if (auth is! HKAuthAuthenticated) {
        return !onSplash && loc == _introPath ? null : _introPath;
      }

      final role = auth.role;
      if (role is UnknownRole) {
        return !onSplash && loc == '/no-access' ? null : '/no-access';
      }
      if (loc == _introPath || loc == '/login' || loc == '/no-access') {
        return role is CustomerRole ? '/customer-home' : '/';
      }
      if (role is CustomerRole && loc == '/') return '/customer-home';

      if (role is AdminRole) {
        final onboardingDone = ref.read(onboardingDoneProvider);
        if (onboardingDone == null && !ref.read(appConfigProvider).hasError) {
          return waitForStartup();
        }
        if (onboardingDone == false && loc != '/onboarding') {
          return '/onboarding';
        }
      } else if (const {
        '/onboarding',
        '/import',
        '/settings',
        '/staff',
        '/pending-customers',
      }.contains(loc.toLowerCase())) {
        return '/';
      }

      return onSplash ? requested.toString() : null;
    },
    routes: [
      GoRoute(
        path: _splashPath,
        pageBuilder: (context, state) =>
            NoTransitionPage(key: state.pageKey, child: const SplashScreen()),
      ),
      GoRoute(
        path: _introPath,
        pageBuilder: (context, state) =>
            NoTransitionPage(key: state.pageKey, child: const IntroScreen()),
      ),
      GoRoute(
        path: '/login',
        name: 'login',
        redirect: (context, state) => _introPath,
      ),
      GoRoute(
        path: '/no-access',
        name: 'noAccess',
        builder: (context, state) => const NoAccessScreen(),
      ),
      GoRoute(
        path: '/register',
        name: 'register',
        builder: (context, state) => const RegistrationScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/customer-home',
        name: 'customerHome',
        builder: (context, state) => const CustomerHomeScreen(),
      ),
      GoRoute(
        path: '/',
        name: 'home',
        builder: (context, state) => const HomeScreen(),
        routes: [
          GoRoute(
            path: 'customer/:customerId',
            name: 'customerDetail',
            builder: (context, state) => CustomerDetailScreen(
              customerId: state.pathParameters['customerId']!,
            ),
            routes: [
              GoRoute(
                path: 'payment',
                name: 'recordPayment',
                builder: (context, state) => RecordPaymentScreen(
                  customerId: state.pathParameters['customerId']!,
                ),
              ),
              GoRoute(
                path: 'report',
                name: 'pdfReport',
                builder: (context, state) => PdfReportScreen(
                  customerId: state.pathParameters['customerId']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'report',
            name: 'ledgerReport',
            builder: (context, state) => const ReportScreen(),
          ),
          GoRoute(
            path: 'add-entry',
            name: 'addEntry',
            builder: (context, state) => const AddEntryScreen(),
          ),
          GoRoute(
            path: 'reminders',
            name: 'overdueReminders',
            builder: (context, state) => const OverdueRemindersScreen(),
          ),
          GoRoute(
            path: 'settings',
            name: 'settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: 'import',
            name: 'importResidents',
            builder: (context, state) => const ImportScreen(),
          ),
          GoRoute(
            path: 'staff',
            name: 'staffSettings',
            builder: (context, state) => const StaffSettingsScreen(),
          ),
          GoRoute(
            path: 'pending-customers',
            name: 'pendingCustomers',
            builder: (context, state) => const PendingCustomersScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

Uri _splashDestination(Uri splashUri) {
  final destination = Uri.tryParse(splashUri.queryParameters['from'] ?? '');
  if (destination == null ||
      destination.hasScheme ||
      destination.hasAuthority ||
      !destination.path.startsWith('/') ||
      destination.path.startsWith('//') ||
      destination.path == _splashPath) {
    return Uri(path: '/');
  }
  return destination;
}
