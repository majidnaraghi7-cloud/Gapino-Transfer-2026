import 'package:flutter/material.dart';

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
