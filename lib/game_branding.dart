import 'package:flutter/material.dart';

/// Consistent creator signature used on every Gapino game surface.
class GameBrandFooter extends StatelessWidget {
  const GameBrandFooter({super.key});

  static const Color _gold = Color(0xFFFFD27A);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Divider(color: _gold.withValues(alpha: .22), height: 18),
        const Text(
          'GAPINO GAME STUDIO',
          style: TextStyle(
            color: Colors.white54,
            fontSize: 9,
            letterSpacing: 2,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Majid Naraghizadeh',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _gold,
            fontSize: 14,
            letterSpacing: .7,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'Creator & Developer',
          style: TextStyle(color: Colors.white54, fontSize: 9, letterSpacing: .6),
        ),
      ],
    ),
  );
}
