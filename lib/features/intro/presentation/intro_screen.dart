import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:hisaab_kitaab/core/theme/app_colors.dart';
import 'package:hisaab_kitaab/features/auth/presentation/phone_verification_form.dart';
import 'package:hisaab_kitaab/features/intro/presentation/intro_artwork.dart';

const _slides = [
  (
    title: 'Bye-bye, paper register.',
    description: 'Find every customer’s live ledger by flat and society.',
  ),
  (
    title: 'Pickups, dues & payments.',
    description: 'Log pickups as You Gave and cash or UPI payments as You Got.',
  ),
  (
    title: 'Send reminders. Share bills.',
    description:
        'Send WhatsApp reminders by society and share PDF or CSV reports.',
  ),
  (
    title: 'One ledger for your team.',
    description:
        'Owners, staff and customers get the right access, with live sync and optional app lock.',
  ),
];

class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  final _pages = PageController();
  final _phoneFocus = FocusNode();
  int _selected = 0;
  bool _verifying = false;

  @override
  void dispose() {
    _pages.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final fullHeight = MediaQuery.sizeOf(context).height;
    final slideHeight = (fullHeight * 0.50 - 74).clamp(205.0, 410.0);
    final compact = keyboardOpen || _verifying;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: Colors.white,
        body: ColoredBox(
          color: AppColors.primaryDark,
          child: SafeArea(
            bottom: false,
            child: ColoredBox(
              color: Colors.white,
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      children: [
                        ColoredBox(
                          color: AppColors.primaryDark,
                          child: Column(
                            children: [
                              _BrandBar(
                                onSkip: _verifying
                                    ? null
                                    : _phoneFocus.requestFocus,
                              ),
                              ClipRect(
                                child: AnimatedContainer(
                                  duration: reduceMotion
                                      ? Duration.zero
                                      : const Duration(milliseconds: 230),
                                  curve: Curves.easeOutCubic,
                                  height: compact ? 0 : slideHeight,
                                  child: OverflowBox(
                                    alignment: Alignment.bottomCenter,
                                    minHeight: slideHeight,
                                    maxHeight: slideHeight,
                                    child: TickerMode(
                                      enabled: !compact,
                                      child: ExcludeSemantics(
                                        excluding: compact,
                                        child: _SlidePreview(
                                          controller: _pages,
                                          selected: _selected,
                                          reduceMotion: reduceMotion,
                                          onPageChanged: (index) =>
                                              setState(() => _selected = index),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        ColoredBox(
                          color: AppColors.primaryDark,
                          child: PhoneVerificationForm(
                            phoneFocus: _phoneFocus,
                            onVerificationStepChanged: (verifying) =>
                                setState(() => _verifying = verifying),
                          ),
                        ),
                      ],
                    ),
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

class _BrandBar extends StatelessWidget {
  const _BrandBar({this.onSkip});

  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(22, 4, 16, 4),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/app_icon.png',
              width: 36,
              height: 36,
              cacheWidth: (36 * MediaQuery.devicePixelRatioOf(context)).ceil(),
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                'Santhe Ledger',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (onSkip != null)
            TextButton(
              onPressed: onSkip,
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFDFEAFF),
                minimumSize: const Size(64, 48),
              ),
              child: const Text('Skip'),
            )
          else
            const SizedBox(height: 48),
        ],
      ),
    );
  }
}

class _SlidePreview extends StatelessWidget {
  const _SlidePreview({
    required this.controller,
    required this.selected,
    required this.reduceMotion,
    required this.onPageChanged,
  });

  final PageController controller;
  final int selected;
  final bool reduceMotion;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: controller,
            allowImplicitScrolling: true,
            itemCount: _slides.length,
            onPageChanged: onPageChanged,
            itemBuilder: (context, index) => _IntroPage(
              index: index,
              controller: controller,
              reduceMotion: reduceMotion,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 15),
          child: Semantics(
            liveRegion: true,
            label: 'Slide ${selected + 1} of ${_slides.length}',
            child: AnimatedBuilder(
              animation: controller,
              builder: (context, _) => Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var index = 0; index < _slides.length; index++)
                    _PagePill(
                      progress: reduceMotion
                          ? (selected == index ? 1 : 0)
                          : 1 - introPageOffset(controller, index).abs(),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({
    required this.index,
    required this.controller,
    required this.reduceMotion,
  });

  final int index;
  final PageController controller;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final slide = _slides[index];
    final theme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        key: PageStorageKey('intro-slide-$index'),
        child: Column(
          children: [
            SizedBox(
              height: constraints.maxHeight * 0.68,
              width: double.infinity,
              child: IntroArtwork(
                index: index,
                controller: controller,
                reduceMotion: reduceMotion,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 4),
              child: AnimatedBuilder(
                animation: controller,
                child: Column(
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        slide.title,
                        textAlign: TextAlign.center,
                        style: theme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          height: 1.12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      slide.description,
                      textAlign: TextAlign.center,
                      style: theme.bodySmall?.copyWith(
                        color: const Color(0xFFDBE8FF),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
                builder: (context, child) => Transform.translate(
                  offset: Offset(
                    reduceMotion ? 0 : introPageOffset(controller, index) * 14,
                    0,
                  ),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PagePill extends StatelessWidget {
  const _PagePill({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6 + 16 * progress,
      height: 6,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: Color.lerp(const Color(0xFF708BB5), Colors.white, progress),
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}
