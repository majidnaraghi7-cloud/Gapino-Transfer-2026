import 'dart:math' as math;

import 'package:flutter/material.dart';

class GapinoMotion {
  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
}

/// Shared visual layer for Gapino pages.
/// The optimized image is registered in pubspec.yaml. A branded gradient
/// remains as a safe fallback if the asset cannot be loaded.
class GapinoVisualBackground extends StatelessWidget {
  const GapinoVisualBackground({
    super.key,
    required this.child,
    this.tint = const Color(0xFF8B001B),
    this.imageOpacity = 0.42,
    this.assetPath = 'assets/gapino_home_background.webp',
  });

  final Widget child;
  final Color tint;
  final double imageOpacity;
  final String assetPath;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF09090B),
                Color(0xFF250711),
                Color(0xFF09090B),
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: Opacity(
            opacity: imageOpacity.clamp(0.0, 1.0).toDouble(),
            child: Image.asset(
              assetPath,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0x3309090B),
                  tint.withValues(alpha: 0.16),
                  const Color(0x8809090B),
                ],
                stops: const [0.0, 0.56, 1.0],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(child: _GapinoParticleLayer(color: tint)),
        ),
        child,
      ],
    );
  }
}

/// Brand slogan as live, accessible UI text (not baked into the background).
class GapinoBrandSlogan extends StatelessWidget {
  const GapinoBrandSlogan({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'گپینو؛ یک هویت تازه',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: const Color(0xFFFFD978),
            fontSize: compact ? 17 : 22,
            fontWeight: FontWeight.w900,
            shadows: const [
              Shadow(color: Color(0xAA8B001B), blurRadius: 12),
            ],
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'GAPINO — A New Identity',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.88),
            fontSize: compact ? 11 : 13,
            fontStyle: FontStyle.italic,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );
  }
}

/// Global ambient light wash mounted above the app navigator so every route
/// receives the multicolor light treatment, including pages with opaque scaffolds.
class GapinoLightShowOverlay extends StatefulWidget {
  const GapinoLightShowOverlay({super.key});

  @override
  State<GapinoLightShowOverlay> createState() => _GapinoLightShowOverlayState();
}

class _GapinoLightShowOverlayState extends State<GapinoLightShowOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _motionAllowed = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 42));
    GapinoMotion.enabled.addListener(_syncMotion);
    _syncMotion();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motionAllowed = !MediaQuery.of(context).disableAnimations && TickerMode.of(context);
    _syncMotion();
  }

  void _syncMotion() {
    if (GapinoMotion.enabled.value && _motionAllowed) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    GapinoMotion.enabled.removeListener(_syncMotion);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => ValueListenableBuilder<bool>(
      valueListenable: GapinoMotion.enabled,
      builder: (context, enabled, _) => RepaintBoundary(
        child: CustomPaint(
          painter: _GapinoLightWashPainter(
            progress: enabled && _motionAllowed ? _controller.value : 0.18,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}

class _GapinoLightWashPainter extends CustomPainter {
  const _GapinoLightWashPainter({required this.progress});
  final double progress;

  static const List<Color> _palette = [
    Color(0xFF20D9E8),
    Color(0xFF756BFF),
    Color(0xFFFF4FA3),
    Color(0xFFFFB347),
    Color(0xFF65E6A5),
    Color(0xFF438CFF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final phase = progress * math.pi * 2;
    final glow = Paint()
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 62);
    for (var i = 0; i < _palette.length; i++) {
      final angle = phase * 0.28 + i * (math.pi * 2 / _palette.length);
      final x = size.width * (0.5 + math.cos(angle) * 0.39);
      final y = size.height * (0.5 + math.sin(angle * 0.81 + i * 0.7) * 0.36);
      final pulse = 0.5 + 0.5 * math.sin(phase * 0.48 + i * 1.17);
      final radius = math.min(size.width, size.height) * (0.17 + pulse * 0.035);
      glow.color = _palette[i].withValues(alpha: 0.035 + pulse * 0.025);
      canvas.drawCircle(Offset(x, y), radius, glow);
    }
  }

  @override
  bool shouldRepaint(covariant _GapinoLightWashPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Lightweight animated particles shared by pages using the brand backdrop.
class _GapinoParticleLayer extends StatefulWidget {
  const _GapinoParticleLayer({required this.color});
  final Color color;
  @override
  State<_GapinoParticleLayer> createState() => _GapinoParticleLayerState();
}

class _GapinoParticleLayerState extends State<_GapinoParticleLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _motionAllowed = true;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 34));
    GapinoMotion.enabled.addListener(_syncMotion);
    _syncMotion();
  }
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motionAllowed = !MediaQuery.of(context).disableAnimations && TickerMode.of(context);
    _syncMotion();
  }
  void _syncMotion() {
    if (GapinoMotion.enabled.value && _motionAllowed) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }
  @override
  void dispose() {
    GapinoMotion.enabled.removeListener(_syncMotion);
    _controller.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: GapinoMotion.enabled,
    builder: (context, enabled, _) {
      if (!enabled || !_motionAllowed) {
        return RepaintBoundary(
          child: CustomPaint(
            painter: _GapinoParticlePainter(progress: 0.12, color: widget.color),
          ),
        );
      }
      return RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: _GapinoParticlePainter(progress: _controller.value, color: widget.color),
          ),
        ),
      );
    },
  );
}

class _GapinoParticlePainter extends CustomPainter {
  const _GapinoParticlePainter({required this.progress, required this.color});
  final double progress;
  final Color color;
  static const List<Offset> _seeds = [
    Offset(.04, .12), Offset(.13, .28), Offset(.22, .08), Offset(.31, .42),
    Offset(.39, .17), Offset(.48, .31), Offset(.57, .10), Offset(.66, .38),
    Offset(.75, .19), Offset(.84, .09), Offset(.94, .33), Offset(.08, .61),
    Offset(.19, .78), Offset(.29, .57), Offset(.41, .86), Offset(.52, .66),
    Offset(.63, .82), Offset(.73, .58), Offset(.82, .76), Offset(.93, .64),
    Offset(.15, .94), Offset(.36, .96), Offset(.59, .96), Offset(.88, .92),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // Slow, multi-hue ambient lights add color independent of the active page theme.
    // They are painted behind content and particles, so text and controls stay clear.
    const lightPalette = <Color>[
      Color(0xFF20D9E8),
      Color(0xFF756BFF),
      Color(0xFFFF4FA3),
      Color(0xFFFFB347),
      Color(0xFF65E6A5),
      Color(0xFF438CFF),
    ];
    final lightGlow = Paint()
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 58);
    final phase = progress * math.pi * 2;
    for (var i = 0; i < lightPalette.length; i++) {
      final angle = phase * 0.34 + i * (math.pi * 2 / lightPalette.length);
      final x = size.width * (0.5 + math.cos(angle) * 0.37);
      final y = size.height * (0.5 + math.sin(angle * 0.83 + i) * 0.34);
      final pulse = 0.5 + 0.5 * math.sin(phase * 0.55 + i * 1.2);
      final radius = math.min(size.width, size.height) * (0.16 + pulse * 0.045);
      lightGlow.color = lightPalette[i].withValues(alpha: 0.075 + pulse * 0.045);
      canvas.drawCircle(Offset(x, y), radius, lightGlow);
    }

    final dot = Paint()..style = PaintingStyle.fill;
    final glow = Paint()..style = PaintingStyle.fill..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final phase = progress * math.pi * 2;
    for (var i = 0; i < _seeds.length; i++) {
      final seed = _seeds[i];
      final drift = (progress * (0.025 + (i % 5) * 0.009)) % 1.0;
      final x = ((seed.dx + drift) % 1.0) * size.width;
      final wave = math.sin(phase + i * 1.73) * (5 + (i % 4) * 2);
      final y = (seed.dy * size.height + wave).clamp(0.0, size.height).toDouble();
      final pulse = 0.55 + 0.35 * math.sin(phase * 0.7 + i);
      final radius = 1.0 + (i % 3) * 0.55;
      final opacity = (0.12 + pulse * 0.24).clamp(0.0, 0.42).toDouble();
      glow.color = color.withValues(alpha: opacity * 0.55);
      canvas.drawCircle(Offset(x, y), radius * 2.8, glow);
      dot.color = Color.lerp(Colors.white, color, 0.38)!.withValues(alpha: opacity);
      canvas.drawCircle(Offset(x, y), radius, dot);
    }
  }
  @override
  bool shouldRepaint(covariant _GapinoParticlePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
