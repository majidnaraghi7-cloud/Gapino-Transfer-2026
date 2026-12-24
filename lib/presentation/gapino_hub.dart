import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

const _ink = Color(0xFF08090B);
const _surface2 = Color(0xFF171719);
const _gold = Color(0xFFFFD43B);
const _violet = Color(0xFF9B3047);
const _cyan = Color(0xFFE9C66A);
const _muted = Color(0xFFB7B1B5);
const _speedPink = Color(0xFFFF4FA3);
const _caseBurgundy = Color(0xFF9B3047);

class GapinoDashboard extends StatelessWidget {
  const GapinoDashboard({
    super.key,
    required this.onOpenChat,
    required this.onOpenGames,
    required this.onOpenChallenge,
  });

  final VoidCallback onOpenChat;
  final VoidCallback onOpenGames;
  final VoidCallback onOpenChallenge;

  @override
  Widget build(BuildContext context) {
    return _Atmosphere(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            sliver: SliverToBoxAdapter(child: _TopBar()),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            sliver: SliverToBoxAdapter(child: _CinematicHero(onTap: onOpenGames, onChatTap: onOpenChat)),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            sliver: SliverToBoxAdapter(
              child: _WorldCard(
                title: 'گفتگوها',
                subtitle: 'ارتباط با دوستان و جامعه گپینو',
                icon: Icons.forum_rounded,
                accent: _violet,
                height: 118,
                onTap: onOpenChat,
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
            sliver: SliverToBoxAdapter(
              child: _SectionTitle(
                eyebrow: 'EXPLORE GAPINO',
                title: 'دنیای خودت را کشف کن',
                subtitle: 'تجربه‌هایی برای بازی، کشف و الهام',
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            sliver: SliverToBoxAdapter(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final challenge = _WorldCard(
                    title: 'چالش روزانه',
                    subtitle: '۵ پرسش؛ امتیاز و رکورد',
                    icon: Icons.bolt_rounded,
                    accent: _gold,
                    height: 170,
                    onTap: onOpenChallenge,
                  );
                  final games = _WorldCard(
                    title: 'بازی‌ها',
                    subtitle: 'وارد میدان شو',
                    icon: Icons.sports_esports_rounded,
                    accent: const Color(0xFFE0444F),
                    height: 170,
                    onTap: onOpenGames,
                  );
                  if (constraints.maxWidth < 420) {
                    return Column(children: [
                      SizedBox(width: double.infinity, child: challenge),
                      const SizedBox(height: 12),
                      SizedBox(width: double.infinity, child: games),
                    ]);
                  }
                  return Row(children: [
                    Expanded(child: challenge),
                    const SizedBox(width: 12),
                    Expanded(child: games),
                  ]);
                },
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 8),
            sliver: SliverToBoxAdapter(
              child: _SectionTitle(
                eyebrow: 'YOUR NEXT MOVE',
                title: 'آماده یک تجربه تازه‌ای؟',
                subtitle: 'مسابقه سرعت یا پرونده مرموز؛ انتخاب با توست.',
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
            sliver: SliverToBoxAdapter(child: _NextExperience(onTap: onOpenGames)),
          ),
        ],
      ),
    );
  }
}

class _Atmosphere extends StatelessWidget {
  const _Atmosphere({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [_ink, Color(0xFF171719), Color(0xFF0D0E11)],
      ),
    ),
    child: Stack(children: [
      Positioned(top: -100, right: -110, child: _GlowOrb(color: _violet.withValues(alpha: .16), size: 300)),
      Positioned(top: 420, left: -130, child: _GlowOrb(color: _cyan.withValues(alpha: .08), size: 280)),
      Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _StarFieldPainter()))),
      child,
    ]),
  );
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.color, required this.size});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => ImageFiltered(
    imageFilter: ui.ImageFilter.blur(sigmaX: 48, sigmaY: 48),
    child: Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
  );
}

class _StarFieldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white.withValues(alpha: .13);
    for (var i = 0; i < 42; i++) {
      final x = (i * 73.7) % size.width;
      final y = (i * 127.3) % size.height;
      canvas.drawCircle(Offset(x, y), i % 5 == 0 ? 1.2 : .65, p);
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) => Row(children: [
    Container(
      width: 48, height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(colors: [_gold, Color(0xFFC68B42)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: [BoxShadow(color: _gold.withValues(alpha: .22), blurRadius: 22, offset: const Offset(0, 7))],
      ),
      child: const Icon(Icons.bolt_rounded, color: _ink, size: 29),
    ),
    const SizedBox(width: 12),
    const Expanded(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('GAPINO', style: TextStyle(fontSize: 22, letterSpacing: 2.8, fontWeight: FontWeight.w900, color: Colors.white, height: 1.1)),
        SizedBox(height: 4),
        Text('PLAY  •  DISCOVER  •  CONNECT', style: TextStyle(fontSize: 8, letterSpacing: 1.15, color: _muted, fontWeight: FontWeight.w600)),
      ],
    )),
  ]);
}

class _CinematicHero extends StatelessWidget {
  const _CinematicHero({required this.onTap, required this.onChatTap});
  final VoidCallback onTap;
  final VoidCallback onChatTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'بخش ویژه گپینو؛ دسترسی جداگانه به بازی‌ها و گفتگوها',
    child: Container(
    height: MediaQuery.sizeOf(context).width < 340 ? 390 : 320,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(30),
      gradient: const LinearGradient(
        begin: Alignment.topRight, end: Alignment.bottomLeft,
        colors: [Color(0xFF47202B), Color(0xFF21171C), Color(0xFF0B0C0F)],
      ),
      border: Border.all(color: Colors.white.withValues(alpha: .13)),
      boxShadow: [BoxShadow(color: _violet.withValues(alpha: .17), blurRadius: 34, offset: const Offset(0, 15))],
    ),
    child: Stack(children: [
      Positioned(right: 105, top: -70, child: Container(
        width: 230, height: 230,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .10), width: 1.2)),
      )),
      Positioned(right: 135, top: -40, child: Container(
        width: 170, height: 170,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _cyan.withValues(alpha: .20), width: 1)),
      )),
      Positioned(left: -34, bottom: -62, child: Icon(Icons.auto_awesome_rounded, size: 220, color: Colors.white.withValues(alpha: .045))),
      Positioned(right: 190, top: 52, child: Transform.rotate(
        angle: -.35,
        child: Container(width: 52, height: 150, decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(colors: [_cyan.withValues(alpha: .0), _cyan.withValues(alpha: .18), _cyan.withValues(alpha: .0)]),
        )),
      )),
      Padding(
        padding: const EdgeInsets.fromLTRB(23, 22, 23, 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(color: _gold.withValues(alpha: .12), borderRadius: BorderRadius.circular(30), border: Border.all(color: _gold.withValues(alpha: .25))),
            child: const Text('THE PREMIUM WORLD', style: TextStyle(color: _gold, fontSize: 9, letterSpacing: 1.3, fontWeight: FontWeight.w900)),
          ),
          const Spacer(),
          const Text('فراتر از\nیک اپلیکیشن معمولی', style: TextStyle(fontSize: 28, height: 1.28, fontWeight: FontWeight.w900, color: Colors.white)),
          const SizedBox(height: 8),
          const Text('بازی، سرگرمی و کشف دنیایی تازه؛ همه در گپینو.', style: TextStyle(fontSize: 12, color: Color(0xFFD0D4E7), height: 1.7)),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.start,
            spacing: 8,
            runSpacing: 6,
            children: [
              SizedBox(
                height: 40,
                child: FilledButton(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: _ink, padding: const EdgeInsets.symmetric(horizontal: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('ورود به بازی‌ها', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                      SizedBox(width: 7),
                      Icon(Icons.arrow_back_rounded, size: 16),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: onChatTap,
                style: TextButton.styleFrom(foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 8)),
                icon: const Icon(Icons.forum_outlined, size: 16),
                label: const Text('گفتگوها', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ]),
      ),
    ]),
  ));
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.eyebrow, required this.title, required this.subtitle});
  final String eyebrow, title, subtitle;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(eyebrow, style: const TextStyle(color: _cyan, fontSize: 9, letterSpacing: 1.8, fontWeight: FontWeight.w900)),
      const SizedBox(height: 7),
      Text(title, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
      const SizedBox(height: 5),
      Text(subtitle, style: const TextStyle(color: _muted, fontSize: 11, height: 1.6)),
    ]),
  );
}

class _WorldCard extends StatelessWidget {
  const _WorldCard({required this.title, required this.subtitle, required this.icon, required this.accent, required this.height, required this.onTap});
  final String title, subtitle;
  final IconData icon;
  final Color accent;
  final double height;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$title، $subtitle',
    child: SizedBox(
    height: height,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(23),
        child: Ink(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(23),
            gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [accent.withValues(alpha: .22), const Color(0xFF171719), const Color(0xFF090A0C)]),
            border: Border.all(color: accent.withValues(alpha: .28)),
            boxShadow: [BoxShadow(color: accent.withValues(alpha: .07), blurRadius: 20, offset: const Offset(0, 8))],
          ),
          child: Stack(children: [
            Positioned(left: -18, bottom: -23, child: Icon(icon, size: 102, color: accent.withValues(alpha: .10))),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 38, height: 38,
                decoration: BoxDecoration(color: accent.withValues(alpha: .14), borderRadius: BorderRadius.circular(13), border: Border.all(color: accent.withValues(alpha: .25))),
                child: Icon(icon, color: accent, size: 21),
              ),
              const Spacer(),
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14, height: 1.15)),
              const SizedBox(height: 3),
              Row(children: [
                Expanded(child: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 9, height: 1.1))),
                Icon(Icons.arrow_outward_rounded, color: accent, size: 14),
              ]),
            ]),
          ]),
        ),
      ),
    ),
  ));
}

class _NextExperience extends StatelessWidget {
  const _NextExperience({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'انتخاب تجربه بعدی، مسابقه سرعت یا پرونده مرموز',
    child: Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(23),
      child: Ink(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .045),
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: Colors.white.withValues(alpha: .10)),
        ),
        child: Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: const LinearGradient(colors: [_violet, Color(0xFF4939A0)]),
          ), child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 28)),
          const SizedBox(width: 13),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('انتخاب تجربه بعدی', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
            SizedBox(height: 4),
            Text('مسابقه سرعت یا پرونده مرموز', style: TextStyle(color: _muted, fontSize: 11)),
          ])),
          const Icon(Icons.chevron_left_rounded, color: _gold),
        ]),
      ),
    ),
  ));
}

class GapinoGamesHub extends StatelessWidget {
  const GapinoGamesHub({
    super.key,
    required this.coins,
    required this.onGameTap,
    required this.onOpenFortune,
  });

  final ValueListenable<int> coins;
  final ValueChanged<String> onGameTap;
  final VoidCallback onOpenFortune;

  static const _games = <_GameInfo>[
    _GameInfo('highway', 'مسابقه سرعت', 'رانندگی، سبقت و واکنش سریع', Icons.directions_car_filled_rounded, _speedPink, 'RACING'),
    _GameInfo('mystery', 'پرونده مرموز', 'سرنخ‌ها را پیدا کن و راز را کشف کن', Icons.manage_search_rounded, _caseBurgundy, 'DETECTIVE'),
  ];

  @override
  Widget build(BuildContext context) => _Atmosphere(
    child: CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(padding: const EdgeInsets.fromLTRB(20, 22, 20, 0), sliver: SliverToBoxAdapter(
          child: Row(children: [
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('GAPINO ARCADE', style: TextStyle(color: _cyan, fontSize: 9, letterSpacing: 2, fontWeight: FontWeight.w900)),
              SizedBox(height: 7),
              Text('میدان رقابت', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
              SizedBox(height: 5),
              Text('وارد تجربه شو؛ رکورد خودت را بشکن.', style: TextStyle(color: _muted, fontSize: 12)),
            ])),
            ValueListenableBuilder<int>(valueListenable: coins, builder: (_, value, __) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: _surface2, borderRadius: BorderRadius.circular(15), border: Border.all(color: _gold.withValues(alpha: .3))),
              child: Row(children: [const Icon(Icons.toll_rounded, color: _gold, size: 17), const SizedBox(width: 6), Text('$value', style: const TextStyle(color: _gold, fontWeight: FontWeight.w900))]),
            )),
          ]),
        )),
        SliverPadding(padding: const EdgeInsets.fromLTRB(20, 22, 20, 0), sliver: SliverToBoxAdapter(
          child: Container(
            height: 172,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(25),
              gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF40202E), Color(0xFF171216), Color(0xFF090A0C)]),
              border: Border.all(color: _violet.withValues(alpha: .32)),
            ),
            child: Stack(children: [
              const Positioned(left: 0, bottom: -22, child: Icon(Icons.sports_esports_rounded, size: 125, color: Color(0x1FFFFFFF))),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('TWO WORLDS. ONE CHOICE.', style: TextStyle(color: _gold, fontSize: 9, letterSpacing: 1.4, fontWeight: FontWeight.w900)),
                const Spacer(),
                const Text('امروز قهرمان کدام دنیا می‌شوی؟', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 5),
                const Text('دو بازی منتخب گپینو؛ دو تجربه متفاوت.', style: TextStyle(color: Color(0xFFD0D4E7), fontSize: 11)),
              ]),
            ]),
          ),
        )),
        SliverPadding(padding: const EdgeInsets.fromLTRB(20, 26, 20, 12), sliver: const SliverToBoxAdapter(
          child: _SectionTitle(eyebrow: 'CHOOSE YOUR MODE', title: 'انتخاب بازی', subtitle: 'هر بازی با فضای بصری و سبک مستقل'),
        )),
        SliverPadding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), sliver: SliverList(
          delegate: SliverChildListDelegate([
            for (final game in _games)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _LargeGameCard(game: game, onTap: () => onGameTap(game.id)),
              ),
            _NextExperience(onTap: onOpenFortune),
          ]),
        )),
      ],
    ),
  );
}

class _GameInfo {
  const _GameInfo(this.id, this.title, this.subtitle, this.icon, this.accent, this.tag);
  final String id, title, subtitle, tag;
  final IconData icon;
  final Color accent;
}

class _LargeGameCard extends StatelessWidget {
  const _LargeGameCard({required this.game, required this.onTap});
  final _GameInfo game;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(26),
      child: Ink(
        height: 222,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [game.accent.withValues(alpha: .25), const Color(0xFF171719), const Color(0xFF090A0C)]),
          border: Border.all(color: game.accent.withValues(alpha: .35)),
          boxShadow: [BoxShadow(color: game.accent.withValues(alpha: .09), blurRadius: 22, offset: const Offset(0, 9))],
        ),
        child: Stack(children: [
          Positioned(left: -10, bottom: -38, child: Icon(game.icon, size: 180, color: game.accent.withValues(alpha: .10))),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 42, height: 42, decoration: BoxDecoration(color: game.accent.withValues(alpha: .15), borderRadius: BorderRadius.circular(14)), child: Icon(game.icon, color: game.accent, size: 23)),
              const SizedBox(width: 10),
              Text(game.tag, style: TextStyle(color: game.accent, fontSize: 9, letterSpacing: 1.7, fontWeight: FontWeight.w900)),
              const Spacer(),
              const Icon(Icons.north_west_rounded, color: Colors.white70, size: 18),
            ]),
            const Spacer(),
            Text(game.title, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
            const SizedBox(height: 5),
            Text(game.subtitle, style: const TextStyle(color: _muted, fontSize: 11)),
            const SizedBox(height: 12),
            Row(children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(color: game.accent.withValues(alpha: .16), borderRadius: BorderRadius.circular(12)), child: Text('شروع بازی', style: TextStyle(color: game.accent, fontSize: 11, fontWeight: FontWeight.w900))),
              const SizedBox(width: 8),
              const Text('ورود به تجربه', style: TextStyle(color: _muted, fontSize: 10)),
            ]),
          ]),
        ]),
      ),
    ),
  );
}
