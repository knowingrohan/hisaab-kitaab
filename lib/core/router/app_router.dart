import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/features/onboarding/providers/onboarding_provider.dart';
import 'package:hisaab_kitaab/features/add_entry/presentation/add_entry_screen.dart';
import 'package:hisaab_kitaab/features/auth/presentation/login_screen.dart';
import 'package:hisaab_kitaab/features/auth/presentation/no_access_screen.dart';
import 'package:hisaab_kitaab/features/auth/presentation/registration_screen.dart';
import 'package:hisaab_kitaab/features/customer_detail/presentation/customer_detail_screen.dart';
import 'package:hisaab_kitaab/features/home/presentation/home_screen.dart';
import 'package:hisaab_kitaab/features/import/presentation/import_screen.dart';
import 'package:hisaab_kitaab/features/onboarding/presentation/onboarding_screen.dart';
import 'package:hisaab_kitaab/features/payment/presentation/record_payment_screen.dart';
import 'package:hisaab_kitaab/features/reminders/presentation/overdue_reminders_screen.dart';
import 'package:hisaab_kitaab/features/report/presentation/report_screen.dart';
import 'package:hisaab_kitaab/features/customer_detail/presentation/pdf_report_screen.dart';
import 'package:hisaab_kitaab/features/customer_home/presentation/customer_home_screen.dart';
import 'package:hisaab_kitaab/features/settings/presentation/pending_customers_screen.dart';
import 'package:hisaab_kitaab/features/settings/presentation/settings_screen.dart';
import 'package:hisaab_kitaab/features/staff/presentation/staff_settings_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// Listenable wrapper so GoRouter re-evaluates redirect on auth/onboarding changes.
class _AuthNotifierListenable extends ChangeNotifier {
  _AuthNotifierListenable(ProviderContainer container) {
    container.listen<HKAuthState>(
      authProvider,
      (prev, next) => notifyListeners(),
    );
    container.listen<bool?>(onboardingDoneProvider, (prev, next) {
      if (prev != next) notifyListeners();
    });
  }
}

GoRouter buildAppRouter(ProviderContainer container) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: _AuthNotifierListenable(container),
    redirect: (context, state) {
      final auth = container.read(authProvider);
      final loc = state.matchedLocation;

      // Still resolving — don't redirect
      if (auth is HKAuthLoading) return null;

      final isLoggedIn = auth is HKAuthAuthenticated;
      final isOnLogin = loc == '/login';

      if (!isLoggedIn) return isOnLogin ? null : '/login';
      if (isOnLogin) return '/';

      final role = auth.role;
      final isOnOnboarding = loc == '/onboarding';
      final isOnNoAccess = loc == '/no-access';

      // Unregistered numbers only ever see the no-access screen.
      if (role is UnknownRole) return isOnNoAccess ? null : '/no-access';
      if (isOnNoAccess) return '/';

      // Admin-only screens.
      if (role is! AdminRole) {
        return isOnOnboarding || loc == '/import' ? '/' : null;
      }

      final onboardingDone = container.read(onboardingDoneProvider);
      if (onboardingDone == false && !isOnOnboarding) return '/onboarding';

      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginScreen(),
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
}

/// Provider so the router can be accessed from anywhere in the widget tree.
final appRouterProvider = Provider<GoRouter>((ref) {
  final container = ProviderScope.containerOf(
    _rootNavigatorKey.currentContext!,
  );
  return buildAppRouter(container);
});
