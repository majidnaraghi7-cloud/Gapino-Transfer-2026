import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'games/real_3d_games.dart';
import 'game_stages_page.dart';
import 'gold_hub.dart';
import 'game_branding.dart';
import 'theme/gapino_visual_system.dart';

const _ink = Color(0xFF08090D);
const _gold = Color(0xFFFFD66B);
const _violet = Color(0xFFE31E36);

/// The active Gapino game catalogue intentionally contains only the two
/// product-approved experiences: Speed Race and Mystery Case.
class BoardGamesHubPage extends StatelessWidget {
  const BoardGamesHubPage({super.key, this.onScore});
  final ValueChanged<int>? onScore;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _ink,
    body: GapinoAtmosphere(
      palette: GapinoPalette.home,
      child: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => const GoldHubPage()),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF3B3020),
                foregroundColor: _gold,
              ),
              icon: const Icon(Icons.workspace_premium_rounded),
              label: const Text('گپینو گلد • بسته‌ها و کیف پول'),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'GAPINO • GAME STUDIO',
            style: TextStyle(
              color: const Color(0xFFFFD66B),
              letterSpacing: 2.2,
              fontSize: 10,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 9),
          const Text(
            'دنیای بازی‌های گپینو',
            style: TextStyle(
              color: _gold,
              fontSize: 27,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'دو تجربه اختصاصی؛ دو مسیر متفاوت برای هیجان و کشف.',
            style: TextStyle(color: Colors.white70, height: 1.7),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(19),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF5B430B), Color(0xFF211B10), Color(0xFF09090D)],
              ),
              border: Border.all(color: _gold.withValues(alpha: .42)),
              boxShadow: [
                BoxShadow(
                  color: _violet.withValues(alpha: .22),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TWO WORLDS. ONE GAPINO.',
                  style: TextStyle(
                    color: _gold,
                    letterSpacing: 1.8,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'آماده‌ای وارد بازی شوی؟',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
                ),
                SizedBox(height: 5),
                Text(
                  'در جاده سرعتت را ثابت کن یا در صحنه جرم حقیقت را پیدا کن.',
                  style: TextStyle(color: Colors.white70, height: 1.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _GameCard(
            title: 'مسابقه سرعت',
            english: 'SPEED RACE',
            description: 'پشت فرمان بنشین، از موانع عبور کن و رکوردت را ارتقا بده.',
            icon: Icons.speed_rounded,
            accent: const Color(0xFFFF3FA4),
            tag: 'هیجان و واکنش سریع',
            onTap: () => _openStageFlow(
              context,
              gameCode: 'speed_race',
              gameTitle: 'مسابقه سرعت',
              gameBuilder: (stage) => Real3DSpeedRacePage(
                onScore: onScore ?? (_) {},
                stage: stage,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                final stage = await Navigator.push<int>(
                  context,
                  MaterialPageRoute(builder: (_) => const GameStagesPage(
                    gameCode: 'speed_race',
                    gameTitle: 'مسابقه سرعت',
                  )),
                );
                if (stage == null || !context.mounted) return;
                Navigator.push(context, MaterialPageRoute(
                  builder: (_) => Real3DSpeedRacePage(
                    onScore: onScore ?? (_) {},
                    stage: stage,
                  ),
                ));
              },
              icon: const Icon(Icons.lock_open_rounded, color: _gold),
              label: const Text('مراحل و بازکردن مسیرها'),
            ),
          ),
          const SizedBox(height: 16),
          _GameCard(
            title: 'پرونده مرموز',
            english: 'MYSTERY CASE',
            description: 'صحنه را بررسی کن، شواهد را پیدا کن و راز پرونده را کشف کن.',
            icon: Icons.manage_search_rounded,
            accent: const Color(0xFFB94762),
            tag: 'تحقیق و استدلال',
            onTap: () => _openStageFlow(
              context,
              gameCode: 'mystery_case',
              gameTitle: 'پرونده مرموز',
              gameBuilder: (stage) => Real3DMysteryCasePage(
                onScore: onScore ?? (_) {},
                stage: stage,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                final stage = await Navigator.push<int>(
                  context,
                  MaterialPageRoute(builder: (_) => const GameStagesPage(
                    gameCode: 'mystery_case',
                    gameTitle: 'پرونده مرموز',
                  )),
                );
                if (stage == null || !context.mounted) return;
                Navigator.push(context, MaterialPageRoute(
                  builder: (_) => Real3DMysteryCasePage(
                    onScore: onScore ?? (_) {},
                    stage: stage,
                  ),
                ));
              },
              icon: const Icon(Icons.lock_open_rounded, color: _gold),
              label: const Text('مراحل و بازکردن پرونده‌ها'),
            ),
          ),
          const SizedBox(height: 26),
          const GameBrandFooter(),
        ],
      ),
    ),
    ),
  );
}

Future<void> _openStageFlow(
  BuildContext context, {
  required String gameCode,
  required String gameTitle,
  required Widget Function(int stage) gameBuilder,
}) async {
  final stage = await Navigator.push<int>(
    context,
    MaterialPageRoute(
      builder: (_) => GameStagesPage(gameCode: gameCode, gameTitle: gameTitle),
    ),
  );
  if (stage == null || !context.mounted) return;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => gameBuilder(stage)),
  );
}

class _GameCard extends StatefulWidget {
  const _GameCard({
    required this.title,
    required this.english,
    required this.description,
    required this.icon,
    required this.accent,
    required this.tag,
    required this.onTap,
  });

  final String title;
  final String english;
  final String description;
  final IconData icon;
  final Color accent;
  final String tag;
  final VoidCallback onTap;

  @override
  State<_GameCard> createState() => _GameCardState();
}

class _GameCardState extends State<_GameCard> {
  bool _pressed = false;
  double _tiltX = 0;
  double _tiltY = 0;

  void _setCardTilt(TapDownDetails details, BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    final size = context.size;
    if (size == null || size.width <= 0 || size.height <= 0) return;
    setState(() {
      _tiltY = (((details.localPosition.dx / size.width) - .5).clamp(-.5, .5) * .045).toDouble();
      _tiltX = (-((details.localPosition.dy / size.height) - .5).clamp(-.5, .5) * .045).toDouble();
    });
  }

  void _resetCardTilt() {
    if (_tiltX == 0 && _tiltY == 0) return;
    setState(() { _tiltX = 0; _tiltY = 0; });
  }

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180),
    curve: Curves.easeOutCubic,
    alignment: Alignment.center,
    transformAlignment: Alignment.center,
    transform: Matrix4.identity()
      ..setEntry(3, 2, .0012)
      ..rotateX(_tiltX)
      ..rotateY(_tiltY),
    child: AnimatedScale(
    scale: _pressed ? .975 : 1,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 130),
    curve: Curves.easeOutCubic,
    child: Material(
    color: Colors.transparent,
    child: InkWell(
      onTapDown: (details) => _setCardTilt(details, context),
      onTapUp: (_) => _resetCardTilt(),
      onTapCancel: _resetCardTilt,
      onHighlightChanged: (value) => setState(() => _pressed = value),
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(27),
      child: Ink(
        height: 178,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(27),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              widget.accent.withValues(alpha: .27),
              const Color(0xFF1C111D),
              const Color(0xFF09070D),
            ],
          ),
          border: Border.all(color: widget.accent.withValues(alpha: .55), width: 1.15),
          boxShadow: [
            BoxShadow(
              color: widget.accent.withValues(alpha: .18),
              blurRadius: 25,
              offset: const Offset(0, 11),
            ),
            const BoxShadow(
              color: Colors.black87,
              blurRadius: 12,
              offset: Offset(0, 7),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -15,
              top: -30,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [widget.accent.withValues(alpha: .24), widget.accent.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 12,
              top: 10,
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [widget.accent.withValues(alpha: .42), const Color(0xFF111421)],
                  ),
                  border: Border.all(color: widget.accent.withValues(alpha: .65)),
                  boxShadow: [
                    BoxShadow(color: widget.accent.withValues(alpha: .24), blurRadius: 18),
                  ],
                ),
                child: widget.title.contains('سرعت')
                    ? SvgPicture.asset('assets/visuals/sports_car.svg', fit: BoxFit.contain)
                    : SvgPicture.asset('assets/visuals/diamond.svg', fit: BoxFit.contain),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: widget.accent,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: widget.accent, blurRadius: 8)],
                      ),
                    ),
                    const SizedBox(width: 9),
                    Text(
                      widget.english,
                      style: TextStyle(
                        color: widget.accent,
                        fontSize: 9,
                        letterSpacing: 1.8,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Spacer(),
                    Icon(Icons.arrow_outward_rounded, color: widget.accent, size: 19),
                  ],
                ),
                const Spacer(),
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 5),
                SizedBox(
                  width: MediaQuery.sizeOf(context).width * .67,
                  child: Text(
                    widget.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.5),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.tag,
                  style: TextStyle(color: widget.accent, fontSize: 10, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
    ),
    ),
  );
}
