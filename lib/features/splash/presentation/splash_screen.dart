import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:hisaab_kitaab/core/theme/app_colors.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 680),
  );
  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _entrance,
    curve: Curves.easeOutCubic,
  );
  late final Animation<double> _scale = Tween<double>(
    begin: 0.94,
    end: 1,
  ).animate(_curve);

  late final Animation<double> _opacity = Tween<double>(
    begin: 0.72,
    end: 1,
  ).animate(_curve);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.primaryDark,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.2, -0.45),
              radius: 1.1,
              colors: [
                AppColors.primaryLight,
                AppColors.primary,
                AppColors.primaryDark,
              ],
              stops: [0, 0.56, 1],
            ),
          ),
          child: SafeArea(
            minimum: const EdgeInsets.symmetric(horizontal: 24),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: constraints.maxWidth,
                    minHeight: constraints.maxHeight,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(height: 64),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: FadeTransition(
                          opacity: _opacity,
                          child: ScaleTransition(
                            scale: _scale,
                            child: const _SplashBrand(),
                          ),
                        ),
                      ),
                      const _SplashFooter(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SplashBrand extends StatelessWidget {
  const _SplashBrand();

  @override
  Widget build(BuildContext context) {
    const tileSize = 116.0;
    final textTheme = Theme.of(context).textTheme;
    final decodeSize = (tileSize * MediaQuery.devicePixelRatioOf(context))
        .ceil();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: tileSize,
          child: Image.asset(
            'assets/app_icon.png',
            cacheWidth: math.min(decodeSize, 1254),
            excludeFromSemantics: true,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (frame == null) return const SizedBox.expand();
              return DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x4000143A),
                      blurRadius: 28,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: child,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 28),
        Text(
          'Santhe Ledger',
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium?.copyWith(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.9,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Smart Press & Laundry Khata',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: const Color(0xFFD7E5FB),
            letterSpacing: 0.15,
          ),
        ),
      ],
    );
  }
}

class _SplashFooter extends StatelessWidget {
  const _SplashFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 76,
            child: Semantics(
              label: 'Loading Santhe Ledger',
              excludeSemantics: true,
              child: LinearProgressIndicator(
                value: MediaQuery.disableAnimationsOf(context) ? 0.35 : null,
                minHeight: 3,
                borderRadius: const BorderRadius.all(Radius.circular(2)),
                trackGap: 0,
                backgroundColor: Colors.white24,
                color: const Color(0xFFB6D5FF),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Santhe Fresh',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: const Color(0xFFCADBF5),
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
