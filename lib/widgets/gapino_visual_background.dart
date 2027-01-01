import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Shared animated visual layer for Gapino pages.
/// All original page content remains live Flutter widgets above this layer.
class GapinoVisualBackground extends StatefulWidget {
  const GapinoVisualBackground({
    super.key,
    required this.child,
    this.tint = const Color(0xFF8B001B),
    this.secondaryTint = const Color(0xFFD6AD55),
    this.tertiaryTint = const Color(0xFF58BFD8),
    this.imageOpacity = 0.42,
    this.assetPath = 'assets/gapino_home_background.webp',
  });

  final Widget child;
  final Color tint;
  final Color secondaryTint;
  final Color tertiaryTint;
  final double imageOpacity;
  final String assetPath;

  @override
  State<GapinoVisualBackground> createState() => _GapinoVisualBackgroundState();
}

class _GapinoVisualBackgroundState extends State<GapinoVisualBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _lightController = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  );
  bool _animationsEnabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (enabled == _animationsEnabled && (_lightController.isAnimating || !enabled)) return;
    _animationsEnabled = enabled;
    if (enabled) {
      _lightController.repeat();
    } else {
      _lightController.stop();
      _lightController.value = 0.25;
    }
  }

  @override
  void dispose() {
    _lightController.dispose();
    super.dispose();
  }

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
                Color(0xFF070709),
                Color(0xFF250711),
                Color(0xFF09090B),
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: Opacity(
            opacity: widget.imageOpacity.clamp(0.0, 1.0),
            child: Image.asset(
              widget.assetPath,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
        Positioned.fill(
          child: ColoredBox(color: widget.tint.withValues(alpha: 0.20)),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: _animationsEnabled
                  ? AnimatedBuilder(
                      animation: _lightController,
                      builder: (context, _) => CustomPaint(
                        painter: _GapinoLightPainter(
                          progress: _lightController.value,
                          tint: widget.tint,
                          secondaryTint: widget.secondaryTint,
                          tertiaryTint: widget.tertiaryTint,
                        ),
                      ),
                    )
                  : CustomPaint(
                      painter: _GapinoLightPainter(
                        progress: _lightController.value,
                        tint: widget.tint,
                        secondaryTint: widget.secondaryTint,
                        tertiaryTint: widget.tertiaryTint,
                      ),
                    ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _GapinoLightPainter extends CustomPainter {
  const _GapinoLightPainter({
    required this.progress,
    required this.tint,
    required this.secondaryTint,
    required this.tertiaryTint,
  });

  final double progress;
  final Color tint;
  final Color secondaryTint;
  final Color tertiaryTint;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final phase = progress * math.pi * 2;
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          tint.withValues(alpha: 0.23),
          secondaryTint.withValues(alpha: 0.16),
          tertiaryTint.withValues(alpha: 0.10),
          Colors.transparent,
        ],
        stops: const [0, 0.24, 0.52, 1],
      ).createShader(Rect.fromCircle(
        center: Offset(
          size.width * (0.18 + 0.64 * (0.5 + 0.5 * math.sin(phase))),
          size.height * (0.18 + 0.12 * math.cos(phase * 0.7)),
        ),
        radius: size.width * 0.62,
      ));
    canvas.drawRect(Offset.zero & size, glowPaint);

    final sweepX = size.width * (-0.35 + 1.7 * progress);
    final path = Path()
      ..moveTo(sweepX - size.width * 0.20, 0)
      ..cubicTo(
        sweepX + size.width * 0.18, size.height * 0.28,
        sweepX - size.width * 0.12, size.height * 0.64,
        sweepX + size.width * 0.10, size.height,
      );
    final sweepPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, size.width * 0.003)
      ..shader = LinearGradient(
        colors: [
          Colors.transparent,
          tint.withValues(alpha: 0.02),
          secondaryTint.withValues(alpha: 0.18),
          tertiaryTint.withValues(alpha: 0.10),
          tint.withValues(alpha: 0.02),
          Colors.transparent,
        ],
        stops: const [0, 0.18, 0.42, 0.58, 0.82, 1],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(path, sweepPaint);
  }

  @override
  bool shouldRepaint(covariant _GapinoLightPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.tint != tint ||
      oldDelegate.secondaryTint != secondaryTint ||
      oldDelegate.tertiaryTint != tertiaryTint;
}

/// Brand slogan remains live, accessible UI text with its exact original wording.
class GapinoBrandSlogan extends StatefulWidget {
  const GapinoBrandSlogan({super.key, this.compact = false});

  final bool compact;

  @override
  State<GapinoBrandSlogan> createState() => _GapinoBrandSloganState();
}

class _GapinoBrandSloganState extends State<GapinoBrandSlogan>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glowController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );
  bool _animationsEnabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (enabled == _animationsEnabled && (_glowController.isAnimating || !enabled)) return;
    _animationsEnabled = enabled;
    if (enabled) {
      _glowController.repeat(reverse: true);
    } else {
      _glowController.stop();
      _glowController.value = 0.35;
    }
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double glow = _animationsEnabled ? 7.0 + (_glowController.value * 7.0) : 9.0;
    return AnimatedBuilder(
      animation: _glowController,
      builder: (context, _) {
        final double currentGlow = _animationsEnabled ? glow : 9.0;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'در لحظه زندگی کن',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: const Color(0xFFFFE7A0),
                fontSize: widget.compact ? 17 : 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.15,
                shadows: [
                  const Shadow(color: Color(0xFF3A0710), offset: Offset(0, 4), blurRadius: 1),
                  const Shadow(color: Color(0xFF8B001B), offset: Offset(0, 2), blurRadius: 3),
                  const Shadow(color: Color(0xFFD6AD55), offset: Offset(0, -1), blurRadius: 2),
                  Shadow(color: const Color(0xFFD6AD55).withValues(alpha: 0.55), offset: const Offset(0, 3), blurRadius: currentGlow),
                  Shadow(color: const Color(0xAA8B001B), offset: const Offset(0, 5), blurRadius: currentGlow + 5),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Live in the Moment',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: widget.compact ? 11 : 13,
                fontStyle: FontStyle.italic,
                letterSpacing: 0.8,
                shadows: [
                  Shadow(color: const Color(0xFFD6AD55).withValues(alpha: 0.25), blurRadius: currentGlow),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
