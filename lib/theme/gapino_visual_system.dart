import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Gapino's shared visual language. Each destination owns a palette while
/// sharing depth, lighting, motion and the founder's signature emblem.
enum GapinoPageTheme { homeGold, speedPink, mysteryBurgundy, knowledgeOrange, neutral }

class GapinoPalette {
  final Color background;
  final Color surface;
  final Color accent;
  final Color accent2;
  final Color glow;
  const GapinoPalette(this.background, this.surface, this.accent, this.accent2, this.glow);

  static const home = GapinoPalette(
    Color(0xFF08090D), Color(0xFF17191F), Color(0xFFFFC928), Color(0xFFFFE7A0), Color(0x66FFC928));
  static const speed = GapinoPalette(
    Color(0xFF09070D), Color(0xFF1C111D), Color(0xFFFF3FA4), Color(0xFFFF9BD0), Color(0x66FF3FA4));
  static const mystery = GapinoPalette(
    Color(0xFF0C080B), Color(0xFF211117), Color(0xFFB94762), Color(0xFFE6A0AE), Color(0x66B94762));
  static const knowledge = GapinoPalette(
    Color(0xFF0B0907), Color(0xFF21170F), Color(0xFFFF8A24), Color(0xFFFFC078), Color(0x66FF8A24));
  static const neutral = GapinoPalette(
    Color(0xFF090B10), Color(0xFF171C25), Color(0xFF79B9FF), Color(0xFFB9D9FF), Color(0x6679B9FF));

  static GapinoPalette forPage(GapinoPageTheme theme) => switch (theme) {
    GapinoPageTheme.homeGold => home,
    GapinoPageTheme.speedPink => speed,
    GapinoPageTheme.mysteryBurgundy => mystery,
    GapinoPageTheme.knowledgeOrange => knowledge,
    GapinoPageTheme.neutral => neutral,
  };
}

/// Brand lockup: raised red G, gold crown with a ruby diamond, a dimensional
/// gold semicircular orbit, and the exact creator name beneath the emblem.
class GapinoBrandMark extends StatelessWidget {
  final double size;
  final bool showCreator;
  const GapinoBrandMark({super.key, this.size = 150, this.showCreator = true});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size * 1.48,
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        width: size * 1.38,
        height: size * 1.05,
        child: CustomPaint(painter: _GapinoMarkPainter()),
      ),
      if (showCreator) ...[
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Majid Naraghizadeh',
            style: TextStyle(
              color: const Color(0xFFFFD66B),
              fontSize: size * .105,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.15,
              shadows: const [Shadow(color: Color(0x99FFC928), blurRadius: 9)],
            )),
        ),
      ],
    ]),
  );
}

class _GapinoMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final center = Offset(w * .5, h * .57);
    final radius = w * .39;

    // Back rim and front-lit metallic orbit: open at the bottom like a halo.
    final orbit = Rect.fromCircle(center: center.translate(0, h * .02), radius: radius);
    canvas.drawArc(orbit, math.pi * 1.05, math.pi * .90, false,
      Paint()..style = PaintingStyle.stroke..strokeWidth = w * .045
        ..shader = const LinearGradient(colors: [Color(0xFF6C4300), Color(0xFFFFE89A), Color(0xFFB87908), Color(0xFFFFD45D)])
          .createShader(orbit));
    canvas.drawArc(orbit.deflate(w * .025), math.pi * 1.05, math.pi * .90, false,
      Paint()..style = PaintingStyle.stroke..strokeWidth = w * .012
        ..color = const Color(0xFFFFF0B8).withValues(alpha: .8));

    // Soft floor reflection and extruded G body.
    final gRect = Rect.fromCenter(center: center.translate(0, h * .015),
      width: w * .57, height: h * .62);
    canvas.drawOval(Rect.fromCenter(center: Offset(center.dx, h * .94),
      width: w * .55, height: h * .07),
      Paint()..color = const Color(0x66D79B24)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    final textPainter = TextPainter(
      text: const TextSpan(text: 'G', style: TextStyle(
        fontFamily: 'Arial', fontSize: 100, fontWeight: FontWeight.w900,
        letterSpacing: -8, color: Color(0xFFE31E36),
        shadows: [Shadow(color: Color(0xFF65000D), offset: Offset(5, 7), blurRadius: 1)],
      )),
      textDirection: TextDirection.ltr,
    )..layout();
    final scale = math.min(gRect.width / textPainter.width, gRect.height / textPainter.height);
    canvas.save();
    canvas.translate(center.dx - textPainter.width * scale / 2,
      center.dy - textPainter.height * scale / 2 + h * .035);
    canvas.scale(scale);
    textPainter.paint(canvas, Offset.zero);
    canvas.restore();

    // Gold crown above G; red diamond is the unmistakable center stone.
    final crown = Path()
      ..moveTo(w * .29, h * .30)
      ..lineTo(w * .25, h * .12)
      ..lineTo(w * .39, h * .22)
      ..lineTo(w * .50, h * .07)
      ..lineTo(w * .61, h * .22)
      ..lineTo(w * .75, h * .12)
      ..lineTo(w * .71, h * .30)
      ..close();
    canvas.drawPath(crown.shift(const Offset(0, 3)),
      Paint()..color = const Color(0xFF6E4500));
    canvas.drawPath(crown, Paint()
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xFFFFF2A8), Color(0xFFFFC928), Color(0xFFB87508)])
        .createShader(Rect.fromLTWH(w * .25, h * .07, w * .5, h * .25)));
    canvas.drawPath(crown, Paint()..style = PaintingStyle.stroke
      ..strokeWidth = 1.4..color = const Color(0xFFFFF0B8));
    final gem = Path()
      ..moveTo(w * .5, h * .125)..lineTo(w * .545, h * .18)
      ..lineTo(w * .5, h * .235)..lineTo(w * .455, h * .18)..close();
    canvas.drawPath(gem, Paint()
      ..shader = const LinearGradient(colors: [Color(0xFFFFA2A8), Color(0xFFD90024), Color(0xFF780014)])
        .createShader(Rect.fromLTWH(w * .45, h * .12, w * .1, h * .12)));
    canvas.drawPath(gem, Paint()..style = PaintingStyle.stroke..strokeWidth = 1
      ..color = const Color(0xFFFFD7D7));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Slow animated atmospheric backdrop. Uses lightweight canvas shapes instead
/// of heavy real-time 3D rendering; page-specific 3D assets can sit above it.
class GapinoAtmosphere extends StatefulWidget {
  final GapinoPalette palette;
  final Widget child;
  const GapinoAtmosphere({super.key, required this.palette, required this.child});

  @override
  State<GapinoAtmosphere> createState() => _GapinoAtmosphereState();
}

class _GapinoAtmosphereState extends State<GapinoAtmosphere>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this, duration: const Duration(seconds: 18));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _motion.stop();
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() { _motion.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _motion,
    builder: (context, _) => Stack(fit: StackFit.expand, children: [
      DecoratedBox(decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft,
          colors: [widget.palette.background, widget.palette.surface, widget.palette.background]))),
      CustomPaint(painter: _AtmospherePainter(widget.palette, _motion.value)),
      widget.child,
    ]),
  );
}

class _AtmospherePainter extends CustomPainter {
  final GapinoPalette palette;
  final double phase;
  _AtmospherePainter(this.palette, this.phase);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p1 = Offset(w * (.82 + .035 * math.sin(phase * math.pi * 2)), h * .12);
    final p2 = Offset(w * (.12 + .025 * math.cos(phase * math.pi * 2)), h * .72);
    for (final item in [(p1, w * .42), (p2, w * .34)]) {
      canvas.drawCircle(item.$1, item.$2, Paint()
        ..shader = RadialGradient(colors: [palette.glow, palette.glow.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: item.$1, radius: item.$2)));
    }
    final arcRect = Rect.fromCircle(center: Offset(w * .84, h * .32), radius: w * .43);
    canvas.drawArc(arcRect, phase * math.pi * 2, math.pi * .58, false,
      Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2
        ..color = palette.accent.withValues(alpha: .16));
    final gridPaint = Paint()..color = Colors.white.withValues(alpha: .025)..strokeWidth = .7;
    for (var x = 0.0; x < w; x += 34) canvas.drawLine(Offset(x, 0), Offset(x, h), gridPaint);
    for (var y = 0.0; y < h; y += 34) canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    for (var i = 0; i < 24; i++) {
      final x = (i * 73.0 + phase * 28) % w;
      final y = (i * 131.0 + math.sin(phase * 6 + i) * 18) % h;
      canvas.drawCircle(Offset(x, y), i % 4 == 0 ? 1.8 : 1,
        Paint()..color = palette.accent2.withValues(alpha: .28));
    }
  }

  @override
  bool shouldRepaint(covariant _AtmospherePainter old) =>
      old.phase != phase || old.palette != palette;
}

/// Reusable luminous glass panel with restrained perspective-like elevation
/// and a small tactile press response. This is UI depth, not 3D geometry.
class GapinoGlassPanel extends StatefulWidget {
  final Widget child;
  final GapinoPalette palette;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  const GapinoGlassPanel({super.key, required this.child, required this.palette,
    this.padding = const EdgeInsets.all(18), this.onTap});

  @override
  State<GapinoGlassPanel> createState() => _GapinoGlassPanelState();
}

class _GapinoGlassPanelState extends State<GapinoGlassPanel> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _pressed && widget.onTap != null ? .985 : 1,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 140),
    curve: Curves.easeOutCubic,
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [widget.palette.surface.withValues(alpha: .96), widget.palette.background.withValues(alpha: .92)]),
        border: Border.all(color: widget.palette.accent.withValues(alpha: .35)),
        boxShadow: [
          BoxShadow(color: widget.palette.glow, blurRadius: 26, spreadRadius: -8, offset: const Offset(0, 10)),
          const BoxShadow(color: Color(0x88000000), blurRadius: 18, offset: Offset(0, 9)),
        ],
      ),
      child: Material(color: Colors.transparent, child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: widget.onTap,
        onHighlightChanged: widget.onTap == null
            ? null
            : (value) => setState(() => _pressed = value),
        child: Padding(padding: widget.padding, child: widget.child))),
    ),
  );
}
