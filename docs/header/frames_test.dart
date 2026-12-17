import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const blue = Color(0xff003886),
    bg = Color(0xfff0f2f5),
    white = Colors.white,
    ink = Color(0xff1a1c1c),
    sub = Color(0xff5d5f5f),
    border = Color(0xffe2e4e9),
    red = Color(0xffc0392b),
    green = Color(0xff107534),
    amber = Color(0xfff59e0b),
    brown = Color(0xff713900);
const bold = FontWeight.w700;
const gap = SizedBox(width: 8);
Widget txt(
  String s,
  double size, [
  Color c = ink,
  FontWeight w = FontWeight.w400,
  int lines = 1,
]) => Text(
  s,
  maxLines: lines,
  overflow: TextOverflow.ellipsis,
  style: TextStyle(
    fontFamily: 'Vietnam',
    fontFamilyFallback: const ['Rupee'],
    fontSize: size,
    height: 1.3,
    color: c,
    fontWeight: w,
    letterSpacing: size >= 18 ? -.55 : 0,
  ),
);
Widget box(
  Widget child, {
  Color color = white,
  double radius = 12,
  double x = 0,
  double y = 0,
  bool outline = false,
  bool shadow = false,
}) => Container(
  padding: EdgeInsets.symmetric(horizontal: x, vertical: y),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: outline ? Border.all(color: border) : null,
    boxShadow: shadow
        ? const [
            BoxShadow(
              color: Color(0x18002355),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ]
        : null,
  ),
  child: child,
);
Widget target(Widget child, String label, VoidCallback action) => Semantics(
  label: label,
  key: ValueKey(label),
  button: true,
  child: GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: action,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: Center(widthFactor: 1, heightFactor: 1, child: child),
    ),
  ),
);
Widget icon(IconData i, [Color c = white, double size = 22]) =>
    Icon(i, color: c, size: size);
Widget avatar(bool long) => box(
  SizedBox.square(
    dimension: 36,
    child: Center(child: txt(long ? 'SI' : 'SL', 13, white, bold)),
  ),
  radius: 24,
  color: const Color(0xff305ead),
);
Widget status() => Container(
  height: 28,
  padding: const EdgeInsets.symmetric(horizontal: 18),
  child: Row(
    children: [
      txt('6:14', 12, white, bold),
      const Spacer(),
      icon(Icons.signal_cellular_alt, white, 16),
      icon(Icons.wifi, white, 16),
      icon(Icons.battery_full, white, 16),
    ],
  ),
);

class Phone extends StatefulWidget {
  const Phone(this.variant, this.scene, this.onAction, {super.key});
  final int variant, scene;
  final ValueChanged<String> onAction;
  @override
  State<Phone> createState() => _PhoneState();
}

class _PhoneState extends State<Phone> {
  late bool open = widget.scene == 3;
  bool get staff => widget.scene == 2;
  bool get long => widget.scene == 1;
  int get v => widget.variant;
  String get name => long ? 'Shivaswamy Iron & Laundry' : 'Santhe Ledger';
  String get count => staff
      ? '0'
      : long
      ? '12'
      : '3';
  bool get large => MediaQuery.textScalerOf(context).scale(10) > 11;
  void toggle() => setState(() => open = !open);
  Widget overdue() {
    final color = staff ? sub : brown;
    final symbol = icon(
      staff ? Icons.check_circle_outline : Icons.warning_amber_rounded,
      v == 1 ? (staff ? white : amber) : color,
      20,
    );
    final child = switch (v) {
      1 => box(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            symbol,
            const SizedBox(width: 4),
            txt(count, 15, white, bold),
          ],
        ),
        color: const Color(0xff002560),
        x: 9,
        y: 6,
        radius: 18,
      ),
      2 => Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        color: staff ? bg : const Color(0xfffff3d9),
        child: Row(
          children: [
            symbol,
            gap,
            Expanded(
              child: txt(
                staff ? 'No overdue customers' : '$count overdue customers',
                13,
                color,
                bold,
              ),
            ),
            icon(Icons.chevron_right, color),
          ],
        ),
      ),
      _ => box(
        SizedBox(
          width: large ? 84 : 76,
          height: large ? 90 : 74,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              txt(count, 22, color, bold),
              txt('Overdue', 11, color, bold),
            ],
          ),
        ),
        color: staff ? bg : const Color(0xffffefcb),
        radius: 9,
      ),
    };
    return target(child, 'Overdue', () => widget.onAction('Overdue'));
  }

  Widget amount(bool getMoney) {
    final label = txt(
      getMoney ? "You'll Get" : "You'll Give",
      v == 3 ? 12 : 13,
      sub,
    );
    final money = txt(
      getMoney ? (long ? '₹1,24,500' : '₹804') : (long ? '₹8,200' : '₹224'),
      v == 3 ? (large && long ? 18 : 20) : (long && large ? 21 : 25),
      getMoney ? red : green,
      bold,
    );
    if (v == 3) return Row(children: [label, const Spacer(), money]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [label, const SizedBox(height: 2), money],
    );
  }

  Widget balances() {
    if (v == 3) {
      return box(
        Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  amount(true),
                  const Divider(height: 15, color: border),
                  amount(false),
                ],
              ),
            ),
            const SizedBox(width: 12),
            overdue(),
          ],
        ),
        x: 10,
        y: 8,
      );
    }
    final pair = Row(
      children: [
        Expanded(child: amount(true)),
        Container(
          height: 40,
          width: 1,
          color: border,
          margin: const EdgeInsets.only(right: 12),
        ),
        Expanded(child: amount(false)),
      ],
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(
        color: white,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: pair,
            ),
            if (v == 2) overdue(),
          ],
        ),
      ),
    );
  }

  Widget header() => Container(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff002560), Color(0xff1a4faa)],
      ),
    ),
    child: Column(
      children: [
        SizedBox(
          height: 56,
          child: Row(
            children: [
              if (v == 1) ...[avatar(long), gap],
              Expanded(child: txt(name, v == 3 ? 18 : 16, white, bold)),
              if (v == 1) overdue(),
              if (v == 2)
                target(
                  icon(Icons.assessment_outlined),
                  'Report',
                  () => widget.onAction('Report'),
                ),
              target(
                v == 2 ? avatar(long) : icon(Icons.more_vert),
                'Menu',
                toggle,
              ),
            ],
          ),
        ),
        balances(),
      ],
    ),
  );
  Widget menu() {
    final sheet = v == 3;
    Widget item(IconData i, String s) => target(
      Row(
        children: [
          icon(i, s == 'Sign out' ? red : blue),
          gap,
          txt(s, 14, s == 'Sign out' ? red : ink),
        ],
      ),
      s,
      () {
        toggle();
        widget.onAction(s);
      },
    );
    return Positioned(
      top: sheet ? null : 74,
      right: sheet ? 0 : 16,
      left: sheet ? 0 : null,
      bottom: sheet ? 0 : null,
      child: box(
        SizedBox(
          width: sheet ? null : 192,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (sheet)
                box(const SizedBox(width: 34, height: 4), color: border),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    avatar(long),
                    gap,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          txt(name, 13, ink, bold, 3),
                          txt(staff ? 'Staff' : 'Admin', 12, sub),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: border),
              if (v != 2) item(Icons.assessment_outlined, 'Report'),
              if (!staff) item(Icons.settings_outlined, 'Settings'),
              const Divider(height: 1, color: border),
              item(Icons.logout, 'Sign out'),
            ],
          ),
        ),
        x: 16,
        y: 8,
        shadow: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: bg,
    child: Column(
      children: [
        ColoredBox(color: const Color(0xff002560), child: status()),
        Expanded(
          child: Stack(
            children: [
              SingleChildScrollView(
                child: Column(children: [header(), const Customers()]),
              ),
              Positioned(
                right: 16,
                bottom: 14,
                child: box(
                  Row(
                    children: [
                      icon(Icons.person_add_alt),
                      gap,
                      txt('Add Customer', 14, white, bold),
                    ],
                  ),
                  color: blue,
                  x: 16,
                  y: 15,
                  shadow: true,
                ),
              ),
              if (open) ...[
                Positioned.fill(
                  child: GestureDetector(
                    onTap: toggle,
                    child: const ColoredBox(color: Color(0x57001432)),
                  ),
                ),
                menu(),
              ],
            ],
          ),
        ),
        Container(
          height: 20,
          color: white,
          alignment: Alignment.center,
          child: box(const SizedBox(width: 106, height: 4), color: ink),
        ),
      ],
    ),
  );
}

class Customers extends StatelessWidget {
  const Customers({super.key});
  Widget filters(List<String> labels, {bool sort = false}) => SizedBox(
    height: 48,
    child: Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final s in labels)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Center(
                      child: box(
                        txt(s, 12, s == labels.first ? white : sub),
                        x: 11,
                        y: 6,
                        color: s == labels.first ? blue : white,
                        radius: 22,
                        outline: s != labels.first,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (sort) SizedBox(width: 48, child: icon(Icons.sort, ink)),
      ],
    ),
  );
  Widget card(String name, String society, int billed, int paid) {
    final n = billed - paid;
    final color = n == 0
        ? sub
        : n > 0
        ? red
        : green;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: box(
        Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      txt(name, 15, ink, bold, 2),
                      const SizedBox(height: 3),
                      txt(society, 12, sub, FontWeight.w400, 2),
                    ],
                  ),
                ),
                gap,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    txt('₹${n.abs()}', 18, color, bold),
                    const SizedBox(height: 3),
                    box(
                      txt(
                        n == 0
                            ? 'Settled'
                            : n > 0
                            ? "You'll Get"
                            : "You'll Give",
                        10,
                        color,
                        bold,
                      ),
                      x: 7,
                      y: 2,
                      color: n == 0
                          ? bg
                          : n > 0
                          ? const Color(0xfffdecea)
                          : const Color(0xffecfdf5),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 18, color: border),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                box(
                  txt('₹$billed billed', 11, blue, bold),
                  x: 6,
                  y: 4,
                  color: const Color(0xffe4edff),
                ),
                if (paid > 0)
                  box(
                    txt('₹$paid paid', 11, green, bold),
                    x: 6,
                    y: 4,
                    color: const Color(0xffecfdf5),
                  ),
                SizedBox(
                  height: 48,
                  child: Center(
                    widthFactor: 1,
                    child: box(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          icon(Icons.chat_bubble_outline, green, 15),
                          const SizedBox(width: 4),
                          txt('WhatsApp', 12, green, bold),
                        ],
                      ),
                      color: const Color(0xffecfdf5),
                      x: 8,
                      y: 5,
                      radius: 20,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        x: 12,
        y: 8,
        outline: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 80),
    child: Column(
      children: [
        box(
          SizedBox(
            height: 48,
            child: Row(
              children: [
                icon(Icons.search, sub),
                gap,
                Expanded(child: txt('Search name, flat, phone…', 14, sub)),
              ],
            ),
          ),
          outline: true,
          x: 12,
        ),
        const SizedBox(height: 5),
        filters(['All', "You’ll Give", "You’ll Get", 'Settled'], sort: true),
        filters(['All Societies', 'Sunrise Heights', 'Green Valley']),
        const SizedBox(height: 6),
        card('A-102 · Sunita Reddy', 'Green Valley', 80, 200),
        card('F-602 · Ravi Patel', 'Sunrise Heights', 96, 200),
        card('E-501 · Kavita Joshi', 'Sunrise Heights', 0, 0),
        for (int i = 1; i < 5; i++)
          card('B-20$i · Priya Sharma', 'Green Valley', 201, 0),
      ],
    ),
  );
}

const titles = ['Compact toolbar', 'Overdue strip', 'Stacked balances'];
const notes = [
  'The compact count keeps the list high, but the warning icon has to explain what the number means.',
  'A full-width overdue row is easy to read and tap, but takes 48 dp from the list.',
  'Right-aligned totals are easy to compare, but leave less space for large amounts.',
];
const labels = [
  'A    Admin   /   3 overdue',
  'B    Admin   /   12 overdue',
  'C    Staff   /   0 overdue',
  'D    Admin   /   Menu open',
];
Widget board(int v, double scale, ValueChanged<String> action) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(1)),
        child: ColoredBox(
          color: const Color(0xffdfe6ef),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    txt('SANTHE LEDGER     /     HOME', 13, blue, bold),
                    const Spacer(),
                    txt(
                      '360 × 800 dp     /     ${(scale * 100).round()}% text',
                      14,
                      sub,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                txt('0$v    ${titles[v - 1]}', 30, ink, bold),
                const SizedBox(height: 6),
                txt(notes[v - 1], 16, ink),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (int s = 0; s < 4; s++)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          txt(labels[s], 15, blue, bold),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: 360,
                            height: 800,
                            child: MediaQuery(
                              data: MediaQueryData(
                                size: const Size(360, 800),
                                textScaler: TextScaler.linear(scale),
                              ),
                              child: Phone(v, s, action),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
void main() {
  testWidgets('Render and exercise all header states', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1564, 1000);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      final fonts = Platform.environment['FLUTTER_ROOT']!;
      for (final entry in {
        'Vietnam': 'assets/google_fonts/BeVietnamPro-Regular.ttf',
        'Rupee': '$fonts/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
        'MaterialIcons':
            '$fonts/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      }.entries) {
        final loader = FontLoader(entry.key)
          ..addFont(
            Future.value(
              ByteData.sublistView(File(entry.value).readAsBytesSync()),
            ),
          );
        await loader.load();
      }
    });
    for (final scale in [1.0, 1.3]) {
      for (int v = 1; v <= 3; v++) {
        final key = GlobalKey();
        String last = '';
        await tester.pumpWidget(
          RepaintBoundary(key: key, child: board(v, scale, (s) => last = s)),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final p in tester.renderObjectList<RenderParagraph>(
          find.byType(RichText),
        )) {
          if (p.didExceedMaxLines) {
            expect(p.text.toPlainText(), 'Shivaswamy Iron & Laundry');
          }
        }
        Future<void> capture(String path) async {
          await tester.runAsync(() async {
            final image =
                await (key.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage(pixelRatio: 2);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File(path).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        final suffix = '$v-${(scale * 100).round()}.png';
        await capture('docs/header/option-$suffix');
        for (int i = 0; i < 4; i++) {
          final phone = find.byType(Phone).at(i);
          final button = find.descendant(
            of: phone,
            matching: find.byKey(const ValueKey('Menu')),
          );
          if (i != 3) {
            await tester.tap(button);
          } else {
            await tester.tapAt(
              tester.getTopLeft(phone) + const Offset(10, 340),
            );
          }
          await tester.pump();
        }
        await capture('docs/header/menu-$suffix');
        for (int i = 0; i < 3; i++) {
          await tester.tapAt(
            tester.getTopLeft(find.byType(Phone).at(i)) + const Offset(10, 340),
          );
          await tester.pump();
        }
        final staff = find.byType(Phone).at(2);
        Finder within(Finder f) => find.descendant(of: staff, matching: f);
        await tester.tap(within(find.byKey(const ValueKey('Overdue'))));
        await tester.pump();
        expect(last, 'Overdue');
        await tester.tap(within(find.byKey(const ValueKey('Menu'))));
        await tester.pump();
        expect(within(find.text('Settings')), findsNothing);
        await tester.tap(within(find.text('Sign out')));
        await tester.pump();
        expect(last, 'Sign out');
        await tester.drag(
          within(find.text('A-102 · Sunita Reddy')),
          const Offset(0, -420),
        );
        await tester.pumpAndSettle();
        expect(within(find.text('All')).hitTestable(), findsNothing);
      }
    }
  });
}
