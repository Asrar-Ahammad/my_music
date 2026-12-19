import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/retro_theme.dart';
import '../../../core/theme/retro_typography.dart';
import '../../widgets/retro_icon.dart';

TextStyle pixel(BuildContext context, double size) =>
    RetroTypography.pixelHeader(
      color: Theme.of(context).colorScheme.onSurface,
      fontSize: size,
      height: 1.45,
    );
TextStyle mono(BuildContext context) => RetroTypography.retroMono(
  color: Theme.of(context).colorScheme.onSurface,
  fontSize: 17,
);

String plays(int count) => count == 1 ? '1 play' : '$count plays';
String shortTime(Duration time) => time.inHours > 0
    ? '${time.inHours}h ${time.inMinutes % 60}m'
    : time.inMinutes > 0
    ? '${time.inMinutes} min'
    : '${time.inSeconds}s';
String hourLabel(int hour) =>
    '${hour % 12 == 0 ? 12 : hour % 12} ${hour < 12 ? "AM" : "PM"}';

PreferredSizeWidget capsuleBar(
  BuildContext context,
  String title, {
  List<Widget>? actions,
}) => AppBar(
  leading: IconButton(
    tooltip: 'Back',
    onPressed: () => Navigator.maybePop(context),
    icon: RetroIcon(
      'arrow_left',
      size: 18,
      color: Theme.of(context).colorScheme.onSurface,
    ),
  ),
  title: FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(title, style: pixel(context, 12)),
  ),
  actions: actions,
);

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: context.retro.cardColor,
    shape: RoundedRectangleBorder(side: context.retro.borderSide),
    child: child,
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          Container(
            color: Theme.of(context).colorScheme.primary,
            width: 6,
            height: 14,
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth - 32),
            child: Text(label, style: pixel(context, 10)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Divider(color: context.retro.borderSubtle, thickness: 1.5),
          ),
        ],
      ),
    ),
  );
}

/// A small pixel cassette drawn on a 48 by 32 grid. The label follows the palette.
class Tape extends StatelessWidget {
  const Tape(this.accent, this.stripe, {super.key});
  final Color accent, stripe;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.5,
    child: CustomPaint(painter: _TapePainter(accent, stripe)),
  );
}

class _TapePainter extends CustomPainter {
  const _TapePainter(this.accent, this.stripe);
  final Color accent, stripe;
  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()..isAntiAlias = false;
    void block(double x, double y, double w, double h, Color color) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), brush..color = color);
    canvas.scale(size.width / 48, size.height / 32);
    const ink = Color(0xff201d25),
        paper = Color(0xfffff4da),
        shell = Color(0xff46414c);
    block(0, 2, 48, 28, ink);
    block(2, 0, 44, 32, ink);
    block(1, 2, 46, 28, shell);
    block(2, 1, 44, 30, shell);
    block(4, 3, 40, 21, ink);
    block(5, 4, 38, 19, paper);
    block(7, 6, 4, 3, accent);
    block(13, 6, 27, 1, ink);
    block(13, 8, 19, 1, ink);
    block(5, 11, 38, 12, accent);
    block(5, 20, 38, 2, stripe);
    block(8, 12, 32, 8, ink);
    block(10, 11, 28, 10, ink);
    block(19, 14, 10, 4, shell);
    block(20, 15, 8, 2, paper);
    for (final x in [13.0, 35.0]) {
      block(x - 3, 14, 6, 4, paper);
      block(x - 2, 13, 4, 6, paper);
      block(x - 1, 14, 2, 4, ink);
      block(x - 2, 15, 4, 2, ink);
    }
    block(11, 26, 26, 6, ink);
    block(9, 29, 30, 3, ink);
    for (final x in [3.0, 15.0, 31.0, 43.0]) {
      block(x, 28, 2, 2, paper);
    }
    block(21, 28, 6, 1, shell);
  }

  @override
  bool shouldRepaint(_TapePainter old) =>
      old.accent != accent || old.stripe != stripe;
}

class ListeningBars extends StatelessWidget {
  const ListeningBars(
    this.values, {
    super.key,
    required this.color,
    required this.label,
    this.start,
    this.end,
  });
  final List<int> values;
  final Color color;
  final String label;
  final String? start, end;
  @override
  Widget build(BuildContext context) {
    final peak = values.fold<int>(1, math.max);
    return Semantics(
      label: label,
      child: Column(
        children: [
          SizedBox(
            height: 84,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final value in values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: FractionallySizedBox(
                        heightFactor: value == 0
                            ? 0.03
                            : math.max(0.07, value / peak),
                        child: ColoredBox(
                          color: value == 0
                              ? context.retro.borderSubtle
                              : value == peak
                              ? Theme.of(context).colorScheme.onSurface
                              : color,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (start != null && end != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(start!, style: mono(context)),
                  Text(end!, style: mono(context)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class RankingPage extends StatelessWidget {
  const RankingPage({
    super.key,
    required this.title,
    required this.period,
    required this.count,
    required this.unit,
    required this.children,
  });
  final String title, period, unit;
  final int count;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: capsuleBar(context, title),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 36),
            children: [
              Text(period.toUpperCase(), style: pixel(context, 10)),
              const SizedBox(height: 8),
              Text(
                '$count $unit${count == 1 ? "" : "s"}',
                style: pixel(context, 19),
              ),
              const SizedBox(height: 22),
              ...children,
            ],
          ),
        ),
      ),
    ),
  );
}
