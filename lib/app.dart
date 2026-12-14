import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab_kitaab/core/providers/locale_provider.dart';
import 'package:hisaab_kitaab/core/router/app_router.dart';
import 'package:hisaab_kitaab/core/theme/app_theme.dart';
import 'package:hisaab_kitaab/features/app_lock/presentation/pin_lock_screen.dart';
import 'package:hisaab_kitaab/features/app_lock/providers/app_lock_provider.dart';
import 'package:hisaab_kitaab/features/splash/presentation/splash_screen.dart';

class HisaabKitaabApp extends ConsumerStatefulWidget {
  const HisaabKitaabApp({super.key});

  @override
  ConsumerState<HisaabKitaabApp> createState() => _HisaabKitaabAppState();
}

class _HisaabKitaabAppState extends ConsumerState<HisaabKitaabApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      ref.read(appLockProvider.notifier).lockApp();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockState = ref.watch(appLockProvider);
    final locale = ref.watch(localeNotifierProvider);

    return MaterialApp.router(
      title: 'Santhe Ledger',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: ref.watch(appRouterProvider),
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('hi')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarContrastEnforced: true,
          ),
          child: switch (lockState) {
            AppLockState(isLoading: true) => const SplashScreen(),
            AppLockState(hasError: true) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(appLockProvider),
                  child: const Text('Unable to read app lock. Tap to retry.'),
                ),
              ),
            ),
            AppLockState(isLocked: true) => const PinLockScreen(),
            _ => child ?? const SizedBox.shrink(),
          },
        );
      },
    );
  }
}
