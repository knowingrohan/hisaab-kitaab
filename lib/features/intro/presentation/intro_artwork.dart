import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:hisaab_kitaab/core/theme/app_colors.dart';

const _ink = Color(0xFF10264B);
const _muted = Color(0xFF526580);
const _ice = Color(0xFFE9F1FF);
const _amber = Color(0xFFD97706);
const _deepGreen = Color(0xFF166534);

double introPageOffset(PageController controller, int index) {
  final page = controller.hasClients && controller.position.hasContentDimensions
      ? controller.page ?? controller.initialPage.toDouble()
      : controller.initialPage.toDouble();
  return (index - page).clamp(-1.0, 1.0);
}

class IntroArtwork extends StatefulWidget {
  const IntroArtwork({
    super.key,
    required this.index,
    required this.controller,
    required this.reduceMotion,
  });

  final int index;
  final PageController controller;
  final bool reduceMotion;

  @override
  State<IntroArtwork> createState() => _IntroArtworkState();
}

class _IntroArtworkState extends State<IntroArtwork>
    with SingleTickerProviderStateMixin {
  late final _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );
  late final _motion = Listenable.merge([widget.controller, _float]);

  @override
  void initState() {
    super.initState();
    _updateMotion();
  }

  @override
  void didUpdateWidget(covariant IntroArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reduceMotion != widget.reduceMotion) _updateMotion();
  }

  void _updateMotion() {
    if (widget.reduceMotion) {
      _float.stop();
    } else {
      _float.repeat();
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The copy below each scene conveys its content at the user's text size.
    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(
        child: RepaintBoundary(
          child: ClipRect(
            child: CustomPaint(
              painter: const _Blueprint(),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: 346,
                    height: 258,
                    child: AnimatedBuilder(
                      animation: _motion,
                      builder: (context, _) {
                        final offset = widget.reduceMotion
                            ? 0.0
                            : introPageOffset(widget.controller, widget.index);
                        final bob = widget.reduceMotion
                            ? 0.0
                            : math.sin(_float.value * 2 * math.pi) * 3.5;
                        return _Scene(
                          index: widget.index,
                          offset: offset,
                          bob: bob,
                        );
                      },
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

class _Blueprint extends CustomPainter {
  const _Blueprint();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.52, size.height * 0.47);
    final radius = size.shortestSide * 0.73;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF245CB5), AppColors.primary, AppColors.primaryDark],
          stops: [0, 0.58, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    final ink = Paint()..color = const Color(0x287FB6FF);
    for (double x = (size.width % 22) / 2; x < size.width; x += 22) {
      for (double y = 12; y < size.height; y += 22) {
        canvas.drawCircle(Offset(x, y), 0.9, ink);
      }
    }
    ink.style = PaintingStyle.stroke;
    canvas.drawCircle(center, size.shortestSide * 0.37, ink);
    canvas.drawCircle(center, size.shortestSide * 0.46, ink);
  }

  @override
  bool shouldRepaint(covariant _Blueprint oldDelegate) => false;
}

class _Scene extends StatelessWidget {
  const _Scene({required this.index, required this.offset, required this.bob});

  final int index;
  final double offset;
  final double bob;

  Widget _layer({
    required double x,
    required double y,
    required Widget child,
    double depth = 1,
    double angle = 0,
  }) {
    return Positioned(
      left: x,
      top: y,
      child: Transform.translate(
        offset: Offset(offset * 18 * depth, bob * depth),
        child: Transform.rotate(angle: angle, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: switch (index) {
        0 => [
          _layer(
            x: 21,
            y: 57,
            depth: -0.55,
            angle: -0.16,
            child: const _Notebook(),
          ),
          _layer(
            x: 112,
            y: 53,
            depth: 0.4,
            angle: 0.08,
            child: const _DarkBadge(icon: Icons.arrow_forward_rounded),
          ),
          _layer(
            x: 145,
            y: 43,
            depth: 0.33,
            child: const _Card(
              width: 175,
              children: [
                _CardHeading(
                  icon: Icons.apartment_rounded,
                  title: 'Lakeview Society',
                  subtitle: 'Customer ledger',
                ),
                _Divider(),
                _FlatRow(flat: 'A-204', name: 'Meera S.'),
                _FlatRow(flat: 'B-108', name: 'Arjun P.'),
                _FlatRow(flat: 'C-302', name: 'Neha R.'),
              ],
            ),
          ),
          _layer(
            x: 198,
            y: 198,
            child: const _Badge(
              icon: Icons.sync_rounded,
              label: 'Live ledger',
              color: _deepGreen,
              tint: AppColors.gotGreenLight,
            ),
          ),
        ],
        1 => [
          _layer(
            x: 70,
            y: 34,
            depth: 0.3,
            child: _Card(
              width: 224,
              children: [
                const _CardHeading(
                  icon: Icons.receipt_long_rounded,
                  title: 'Flat A-204',
                  subtitle: 'Lakeview Society',
                ),
                const _Divider(),
                const _LedgerRow(
                  icon: Icons.north_east_rounded,
                  label: 'You Gave',
                  amount: '+₹480',
                  color: AppColors.gaveRed,
                  tint: AppColors.gaveRedLight,
                ),
                const _LedgerRow(
                  icon: Icons.south_west_rounded,
                  label: 'You Got',
                  amount: '−₹300',
                  color: _deepGreen,
                  tint: AppColors.gotGreenLight,
                ),
                const _Divider(),
                Row(
                  children: [
                    const Expanded(
                      child: _ArtText('Balance due', size: 12, color: _muted),
                    ),
                    _ArtText(
                      '₹${180 + (offset.abs() * 300).round()}',
                      size: 22,
                    ),
                  ],
                ),
              ],
            ),
          ),
          _layer(
            x: 19,
            y: 178,
            depth: -0.8,
            angle: -0.11,
            child: const _DarkBadge(icon: Icons.currency_rupee_rounded),
          ),
          _layer(
            x: 232,
            y: 206,
            child: const _Badge(
              icon: Icons.check_circle_rounded,
              label: 'UPI recorded',
              color: _deepGreen,
              tint: AppColors.gotGreenLight,
            ),
          ),
        ],
        2 => [
          _layer(
            x: 184,
            y: 87,
            depth: -0.5,
            angle: 0.12,
            child: const _Card(
              width: 139,
              children: [
                _CardHeading(
                  icon: Icons.picture_as_pdf_outlined,
                  title: 'Statement',
                  subtitle: 'PDF · Flat A-204',
                ),
                _Divider(),
                _Rule(width: 86),
                SizedBox(height: 7),
                _Rule(width: 65),
                _Divider(),
                _ArtText('Total due  ₹180', size: 12),
              ],
            ),
          ),
          _layer(
            x: 22,
            y: 33,
            depth: 0.4,
            angle: -0.045,
            child: const _Card(
              width: 193,
              children: [
                _CardHeading(
                  icon: Icons.notifications_active_outlined,
                  title: 'Payment reminder',
                  subtitle: 'Lakeview Society',
                  iconColor: _amber,
                  tint: Color(0xFFFFF1D8),
                ),
                _Divider(),
                _ArtText(
                  'Hi Meera, ₹180 is due\nfor your press service.',
                  size: 12,
                  color: _muted,
                ),
                SizedBox(height: 10),
                _ArtText(
                  'Overdue · Flat A-204',
                  size: 11,
                  color: Color(0xFF935006),
                ),
              ],
            ),
          ),
          _layer(
            x: 39,
            y: 177,
            child: const _Badge(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Send on WhatsApp',
              color: _deepGreen,
              tint: AppColors.gotGreenLight,
            ),
          ),
          _layer(
            x: 272,
            y: 185,
            depth: 0.8,
            child: const _DarkBadge(icon: Icons.share_outlined),
          ),
        ],
        _ => [
          _layer(
            x: 59,
            y: 36,
            depth: 0.32,
            child: const _Card(
              width: 227,
              children: [
                _CardHeading(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'Owner',
                  subtitle: 'Manage the ledger',
                  iconColor: AppColors.primary,
                  tint: _ice,
                ),
                _Divider(),
                _CardHeading(
                  icon: Icons.groups_2_outlined,
                  title: 'Staff',
                  subtitle: 'Permission-based access',
                  iconColor: Color(0xFF65439A),
                  tint: Color(0xFFF0E7FF),
                ),
                _Divider(),
                _CardHeading(
                  icon: Icons.person_outline_rounded,
                  title: 'Customer',
                  subtitle: 'View their own account',
                  iconColor: _deepGreen,
                  tint: AppColors.gotGreenLight,
                ),
              ],
            ),
          ),
          _layer(
            x: 247,
            y: 24,
            depth: -0.7,
            angle: 0.12,
            child: const _DarkBadge(icon: Icons.lock_outline_rounded),
          ),
          _layer(
            x: 119,
            y: 204,
            child: const _Badge(
              icon: Icons.cloud_done_outlined,
              label: 'Synced in real time',
              color: AppColors.primary,
              tint: _ice,
            ),
          ),
        ],
      },
    );
  }
}

class _Notebook extends StatelessWidget {
  const _Notebook();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 112,
      height: 151,
      padding: const EdgeInsets.fromLTRB(14, 17, 10, 12),
      decoration: const BoxDecoration(
        color: Color(0xFFFEECCB),
        borderRadius: BorderRadius.horizontal(
          left: Radius.circular(5),
          right: Radius.circular(13),
        ),
        border: Border(left: BorderSide(color: Color(0xFFDE9A58), width: 7)),
        boxShadow: [
          BoxShadow(
            color: Color(0x50031638),
            blurRadius: 16,
            offset: Offset(0, 9),
          ),
        ],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ArtText('Khata', size: 20, color: Color(0xFF704426), italic: true),
          SizedBox(height: 12),
          _Rule(width: 62, color: Color(0xFFB17A52)),
          SizedBox(height: 10),
          _Rule(width: 49, color: Color(0xFFB17A52)),
          SizedBox(height: 10),
          _Rule(width: 64, color: Color(0xFFB17A52)),
          SizedBox(height: 10),
          _ArtText('₹  …', size: 13, color: Color(0xFF704426), italic: true),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.width, required this.children});

  final double width;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE1EAFA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x5503173C),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _CardHeading extends StatelessWidget {
  const _CardHeading({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.iconColor = AppColors.primary,
    this.tint = _ice,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color iconColor;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _IconTile(icon: icon, color: iconColor, tint: tint),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ArtText(title, size: 12),
              _ArtText(subtitle, size: 10, color: _muted),
            ],
          ),
        ),
      ],
    );
  }
}

class _FlatRow extends StatelessWidget {
  const _FlatRow({required this.flat, required this.name});

  final String flat;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          _ArtText(flat, size: 11, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: _ArtText(name, size: 11, color: _muted)),
          const Icon(Icons.chevron_right_rounded, size: 13, color: _muted),
        ],
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.icon,
    required this.label,
    required this.amount,
    required this.color,
    required this.tint,
  });

  final IconData icon;
  final String label;
  final String amount;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          _IconTile(icon: icon, color: color, tint: tint, size: 25),
          const SizedBox(width: 8),
          Expanded(child: _ArtText(label, size: 12)),
          _ArtText(amount, size: 13, color: color),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.icon,
    required this.label,
    required this.color,
    required this.tint,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000D2E),
            blurRadius: 13,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 5),
            _ArtText(label, size: 11, color: color),
          ],
        ),
      ),
    );
  }
}

class _DarkBadge extends StatelessWidget {
  const _DarkBadge({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => _IconTile(
    icon: icon,
    color: Colors.white,
    tint: AppColors.primaryLight,
    size: 42,
  );
}

class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.icon,
    required this.color,
    required this.tint,
    this.size = 31,
  });

  final IconData icon;
  final Color color;
  final Color tint;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(size * 0.29),
      ),
      child: Icon(icon, color: color, size: size * 0.57),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 15, color: Color(0xFFE4EBF6));
}

class _Rule extends StatelessWidget {
  const _Rule({required this.width, this.color = const Color(0xFFE1E9F6)});

  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      Container(width: width, height: 2, color: color);
}

class _ArtText extends StatelessWidget {
  const _ArtText(
    this.text, {
    required this.size,
    this.color = _ink,
    this.italic = false,
  });

  final String text;
  final double size;
  final Color color;
  final bool italic;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w700,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        height: 1.35,
      ),
    );
  }
}
