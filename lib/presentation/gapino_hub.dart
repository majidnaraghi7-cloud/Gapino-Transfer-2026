import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

const _ink = Color(0xFF0B0A12);
const _surface = Color(0xFF171421);
const _gold = Color(0xFFFFC96B);
const _violet = Color(0xFF8057FF);
const _muted = Color(0xFFAAA5B8);

class GapinoDashboard extends StatelessWidget {
  const GapinoDashboard({
    super.key,
    required this.coins,
    required this.onOpenGames,
    required this.onOpenBooks,
    required this.onOpenFilms,
    required this.onOpenFortune,
    required this.onOpenAds,
    required this.onOpenMessages,
  });

  final ValueListenable<int> coins;
  final VoidCallback onOpenGames;
  final VoidCallback onOpenBooks;
  final VoidCallback onOpenFilms;
  final VoidCallback onOpenFortune;
  final VoidCallback onOpenAds;
  final VoidCallback onOpenMessages;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _ink,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFD98D), Color(0xFFC17B32)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Icon(Icons.bolt_rounded, color: _ink, size: 29),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('GAPINO', style: TextStyle(
                      fontSize: 23, letterSpacing: 2.2,
                      fontWeight: FontWeight.w900, color: Colors.white,
                    )),
                    Text('بازی کن • کشف کن • ارتباط بگیر',
                      style: TextStyle(fontSize: 11, color: _muted)),
                  ],
                ),
              ),
              ValueListenableBuilder<int>(
                valueListenable: coins,
                builder: (_, value, __) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF211B2E),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: _gold.withValues(alpha: .35)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.monetization_on_rounded, color: _gold, size: 17),
                    const SizedBox(width: 5),
                    Text('$value', style: const TextStyle(
                      color: _gold, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          _HeroPanel(onTap: onOpenGames),
          const SizedBox(height: 25),
          const _SectionHeading(title: 'دنیای گپینو', subtitle: 'هر روز چیزی تازه برای تجربه‌کردن'),
          const SizedBox(height: 13),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 11,
            crossAxisSpacing: 11,
            childAspectRatio: 1.55,
            children: [
              _QuickTile(title: 'بازی‌ها', subtitle: '۶ چالش هیجان‌انگیز', icon: Icons.sports_esports_rounded, colors: const [Color(0xFF6D42D8), Color(0xFF34205D)], onTap: onOpenGames),
              _QuickTile(title: 'فال و سرگرمی', subtitle: 'یک تجربه روزانه', icon: Icons.auto_awesome_rounded, colors: const [Color(0xFFB45A78), Color(0xFF5A294D)], onTap: onOpenFortune),
              _QuickTile(title: 'کتابخانه', subtitle: 'خواندنی‌های منتخب', icon: Icons.auto_stories_rounded, colors: const [Color(0xFF287E79), Color(0xFF174B50)], onTap: onOpenBooks),
              _QuickTile(title: 'دنیای فیلم', subtitle: 'کشف فیلم‌های تازه', icon: Icons.local_movies_rounded, colors: const [Color(0xFFB66C36), Color(0xFF61351F)], onTap: onOpenFilms),
              _QuickTile(title: 'گفت‌وگوها', subtitle: 'فضای ارتباطی گپینو', icon: Icons.forum_rounded, colors: const [Color(0xFF386EAA), Color(0xFF203B65)], onTap: onOpenMessages),
              _QuickTile(title: 'مرکز تبلیغات', subtitle: 'معرفی کسب‌وکارها', icon: Icons.campaign_rounded, colors: const [Color(0xFF8B6A2B), Color(0xFF51401E)], onTap: onOpenAds),
            ],
          ),
          const SizedBox(height: 25),
          const _SectionHeading(title: 'پیشنهاد امروز', subtitle: 'برای شروع، یک چالش را انتخاب کن'),
          const SizedBox(height: 12),
          _FeaturedTile(
            title: 'کدام بازی را انتخاب می‌کنی؟',
            subtitle: 'از میان شش بازی، چالش مورد علاقه‌ات را شروع کن.',
            label: 'شروع سریع',
            icon: Icons.manage_search_rounded,
            onTap: onOpenGames,
          ),
          const SizedBox(height: 22),
          const Center(child: Text('GAPINO  •  PLAY / LEARN / CONNECT',
            style: TextStyle(color: Color(0xFF686273), fontSize: 10, letterSpacing: 1.1))),
        ],
      ),
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    height: 218,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(27),
      gradient: const LinearGradient(
        colors: [Color(0xFF5738A7), Color(0xFF251C49), Color(0xFF171323)],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
      border: Border.all(color: Colors.white.withValues(alpha: .10)),
      boxShadow: [BoxShadow(color: _violet.withValues(alpha: .18), blurRadius: 28, offset: const Offset(0, 12))],
    ),
    child: Stack(children: [
      Positioned(left: -30, top: -48, child: Container(
        width: 190, height: 190,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .045)),
      )),
      Positioned(left: 18, bottom: 10, child: Icon(Icons.sports_esports_rounded,
        size: 125, color: Colors.white.withValues(alpha: .10))),
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: _gold.withValues(alpha: .15), borderRadius: BorderRadius.circular(30)),
            child: const Text('دنیای سرگرمی تو', style: TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.bold)),
          ),
          const Spacer(),
          const Text('یک قدم جلوتر،\nیک تجربه هیجان‌انگیزتر',
            style: TextStyle(fontSize: 24, height: 1.35, fontWeight: FontWeight.w900, color: Colors.white)),
          const SizedBox(height: 7),
          const Text('بازی، دانایی و سرگرمی در یک جا',
            style: TextStyle(color: Color(0xFFD2CBE7), fontSize: 12)),
          const SizedBox(height: 13),
          SizedBox(height: 39, child: FilledButton(
            onPressed: onTap,
            style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: _ink,
              padding: const EdgeInsets.symmetric(horizontal: 18)),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Text('ورود به بازی‌ها', style: TextStyle(fontWeight: FontWeight.w800)),
              SizedBox(width: 7), Icon(Icons.arrow_back_rounded, size: 17),
            ]),
          )),
        ]),
      ),
    ]),
  );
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
    _GameInfo('chase', 'تعقیب بی‌پایان', 'از موانع فرار کن و رکورد بزن', Icons.directions_run_rounded, [Color(0xFFB64E5B), Color(0xFF572B49)], 'سرعت عمل'),
    _GameInfo('freefall', 'سقوط آزاد', 'مسیر امن را در آسمان پیدا کن', Icons.paragliding_rounded, [Color(0xFF3189A5), Color(0xFF24466F)], 'تمرکز'),
    _GameInfo('penalty', 'پنالتی و ضربه آزاد', 'دروازه‌بان را غافلگیر کن', Icons.sports_soccer_rounded, [Color(0xFF398C68), Color(0xFF205344)], 'مهارت'),
    _GameInfo('drone', 'نبرد پهپادی', 'در نبرد هوایی پیروز شو', Icons.flight_rounded, [Color(0xFF7658C9), Color(0xFF392D70)], 'واکنش'),
    _GameInfo('motor', 'موتورسوار تعقیبی', 'سبقت بگیر و از تعقیب فرار کن', Icons.motorcycle_rounded, [Color(0xFFB87935), Color(0xFF69401F)], 'سرعت'),
    _GameInfo('highway', 'مسابقه بزرگراه', 'از ترافیک عبور کن و نیترو بزن', Icons.directions_car_filled_rounded, [Color(0xFF4775C2), Color(0xFF293C72)], 'رانندگی'),
  ];

  @override
  Widget build(BuildContext context) => Container(
    color: _ink,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      children: [
        const Text('میدان رقابت', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
        const SizedBox(height: 5),
        const Text('شش بازی؛ شش راه برای ثبت یک رکورد تازه', style: TextStyle(color: _muted, fontSize: 13)),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(colors: [Color(0xFF34265B), Color(0xFF1B1728)], begin: Alignment.topRight, end: Alignment.bottomLeft),
            border: Border.all(color: _violet.withValues(alpha: .35)),
          ),
          child: Row(children: [
            Container(width: 49, height: 49, decoration: BoxDecoration(
              color: _gold.withValues(alpha: .13), borderRadius: BorderRadius.circular(15)),
              child: const Icon(Icons.emoji_events_rounded, color: _gold, size: 28)),
            const SizedBox(width: 12),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('آماده‌ای رکورد بزنی؟', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              SizedBox(height: 4),
              Text('چهار مرحله آغازین هر بازی رایگان است.', style: TextStyle(color: _muted, fontSize: 11)),
            ])),
            ValueListenableBuilder<int>(
              valueListenable: coins,
              builder: (_, value, __) => Column(children: [
                const Icon(Icons.toll_rounded, color: _gold, size: 20),
                Text('$value', style: const TextStyle(color: _gold, fontWeight: FontWeight.bold)),
                const Text('سکه', style: TextStyle(color: _muted, fontSize: 10)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 22),
        const Text('انتخاب بازی', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth > 520 ? 3 : 2;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _games.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns, crossAxisSpacing: 11, mainAxisSpacing: 11,
              childAspectRatio: columns == 3 ? 1.05 : .86,
            ),
            itemBuilder: (context, index) {
              final game = _games[index];
              return _GameTile(game: game, onTap: () => onGameTap(game.id));
            },
          );
        }),
        const SizedBox(height: 18),
        _FeaturedTile(
          title: 'فال و سرگرمی روزانه',
          subtitle: 'برای تنوع، سری به بخش سرگرمی‌های روزانه بزن.',
          label: 'بخش سرگرمی',
          icon: Icons.auto_awesome_rounded,
          onTap: onOpenFortune,
        ),
      ],
    ),
  );
}

class _GameInfo {
  const _GameInfo(this.id, this.title, this.subtitle, this.icon, this.colors, this.tag);
  final String id, title, subtitle, tag;
  final IconData icon;
  final List<Color> colors;
}

class _GameTile extends StatelessWidget {
  const _GameTile({required this.game, required this.onTap});
  final _GameInfo game;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(colors: game.colors, begin: Alignment.topRight, end: Alignment.bottomLeft),
          border: Border.all(color: Colors.white.withValues(alpha: .10)),
          boxShadow: [BoxShadow(color: game.colors.first.withValues(alpha: .15), blurRadius: 15, offset: const Offset(0, 7))],
        ),
        child: Stack(children: [
          Positioned(left: -14, bottom: -22, child: Icon(game.icon, size: 105, color: Colors.white.withValues(alpha: .10))),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 39, height: 39, decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(13)),
                  child: Icon(game.icon, color: Colors.white, size: 22)),
                const Spacer(),
                const Icon(Icons.arrow_outward_rounded, color: Colors.white70, size: 17),
              ]),
              const Spacer(),
              Text(game.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15, height: 1.3)),
              const SizedBox(height: 5),
              Text(game.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFFE8E3F0), fontSize: 10, height: 1.4)),
              const SizedBox(height: 9),
              Align(alignment: Alignment.centerRight, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: .18), borderRadius: BorderRadius.circular(30)),
                child: Text(game.tag, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
              )),
            ]),
          ),
        ]),
      ),
    ),
  );
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.title, required this.subtitle, required this.icon, required this.colors, required this.onTap});
  final String title, subtitle;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(19),
      child: Ink(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(19),
          gradient: LinearGradient(colors: colors, begin: Alignment.topRight, end: Alignment.bottomLeft),
          border: Border.all(color: Colors.white.withValues(alpha: .08)),
        ),
        child: Row(children: [
          Icon(icon, color: Colors.white, size: 27),
          const SizedBox(width: 9),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
            const SizedBox(height: 3),
            Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFFD8D3E1), fontSize: 9)),
          ])),
        ]),
      ),
    ),
  );
}

class _FeaturedTile extends StatelessWidget {
  const _FeaturedTile({required this.title, required this.subtitle, required this.label, required this.icon, required this.onTap});
  final String title, subtitle, label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(21),
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _surface, borderRadius: BorderRadius.circular(21),
          border: Border.all(color: _gold.withValues(alpha: .2)),
        ),
        child: Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(
            color: _gold.withValues(alpha: .12), borderRadius: BorderRadius.circular(15)),
            child: Icon(icon, color: _gold, size: 27)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: _gold, fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 3),
            Text(subtitle, style: const TextStyle(color: _muted, fontSize: 11, height: 1.4)),
          ])),
          const Icon(Icons.chevron_left_rounded, color: _gold),
        ]),
      ),
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
    const SizedBox(height: 4),
    Text(subtitle, style: const TextStyle(color: _muted, fontSize: 11)),
  ]);
}
