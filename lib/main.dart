
import 'package:flutter/material.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GapinoApp());
}

// =====================================================
// GAPINO 0.9.0 - PREMIUM APPLICATION CORE
// Founder & Designer: Majid Naraghizadeh
// =====================================================

class GapinoColors {
  static const background = Color(0xFF090A12);
  static const surface = Color(0xFF151725);
  static const surfaceLight = Color(0xFF202338);
  static const purple = Color(0xFF9275FF);
  static const violet = Color(0xFF6245D9);
  static const gold = Color(0xFFD8B875);
  static const silver = Color(0xFFD7D9E5);
  static const muted = Color(0xFF9295A8);
}

class GapinoApp extends StatelessWidget {
  const GapinoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GAPINO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: GapinoColors.background,
        colorScheme: const ColorScheme.dark(
          primary: GapinoColors.purple,
          secondary: GapinoColors.gold,
          surface: GapinoColors.surface,
        ),
        fontFamily: 'Roboto',
      ),
      home: const GapinoNavigation(),
    );
  }
}

// =====================================================
// BRAND IDENTITY
// =====================================================

class GapinoLogo extends StatelessWidget {
  final double size;
  final bool showSignature;

  const GapinoLogo({
    super.key,
    this.size = 55,
    this.showSignature = true,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * 0.30),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFB4A0FF),
                Color(0xFF7254DC),
                Color(0xFF34235F),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: GapinoColors.purple.withOpacity(0.25),
                blurRadius: 18,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Center(
            child: Text(
              'G',
              style: TextStyle(
                fontSize: size * 0.69,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                fontFamily: 'Georgia',
              ),
            ),
          ),
        ),
        if (showSignature) ...[
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'GAPINO',
                style: TextStyle(
                  fontSize: 22,
                  letterSpacing: 4,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Majid Naraghizadeh',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontStyle: FontStyle.italic,
                  fontSize: 12,
                  letterSpacing: 0.5,
                  color: GapinoColors.gold,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// =====================================================
// MAIN NAVIGATION
// =====================================================

class GapinoNavigation extends StatefulWidget {
  const GapinoNavigation({super.key});

  @override
  State<GapinoNavigation> createState() =>
      _GapinoNavigationState();
}

class _GapinoNavigationState extends State<GapinoNavigation> {
  int currentIndex = 0;

  final List<Widget> screens = const [
    HomeScreen(),
    GamesScreen(),
    KnowledgeScreen(),
    MessagesScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: IndexedStack(
            index: currentIndex,
            children: screens,
          ),
        ),
        bottomNavigationBar: NavigationBar(
          height: 72,
          backgroundColor: GapinoColors.surface,
          indicatorColor: GapinoColors.purple.withOpacity(0.18),
          selectedIndex: currentIndex,
          onDestinationSelected: (index) {
            setState(() => currentIndex = index);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'خانه',
            ),
            NavigationDestination(
              icon: Icon(Icons.sports_esports_outlined),
              label: 'بازی‌ها',
            ),
            NavigationDestination(
              icon: Icon(Icons.psychology_outlined),
              label: 'دانایی',
            ),
            NavigationDestination(
              icon: Icon(Icons.forum_outlined),
              label: 'پیام‌ها',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              label: 'پروفایل',
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================
// HOME
// =====================================================

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
      children: [
        Row(
          children: [
            const GapinoLogo(size: 48),
            const Spacer(),
            IconButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ProfileScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.account_circle_outlined),
            ),
          ],
        ),
        const SizedBox(height: 30),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                Color(0xFF49358F),
                Color(0xFF282044),
                Color(0xFF171827),
              ],
            ),
            border: Border.all(
              color: GapinoColors.purple.withOpacity(0.25),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'WELCOME TO GAPINO',
                style: TextStyle(
                  color: GapinoColors.gold,
                  letterSpacing: 2,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'فراتر از سرگرمی،\nفراتر از ارتباط.',
                style: TextStyle(
                  fontSize: 27,
                  height: 1.6,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'دنیایی برای اندیشیدن، رقابت و کشف توانایی‌ها.',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'CONNECT  •  PLAY  •  DISCOVER',
                style: TextStyle(
                  color: GapinoColors.gold,
                  fontSize: 10,
                  letterSpacing: 1.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 30),
        const SectionHeading(title: 'جهان گپینو'),
        const SizedBox(height: 15),
        const FeatureTile(
          icon: Icons.extension,
          title: 'پنج دنیای بازی',
          subtitle: 'استدلال، حافظه، کلمات، معما و رقابت',
          color: GapinoColors.purple,
        ),
        const FeatureTile(
          icon: Icons.lightbulb_outline,
          title: 'بانک ۵۰۰ پرسش',
          subtitle: 'دانش، اطلاعات عمومی و چالش ذهنی',
          color: GapinoColors.gold,
        ),
        const FeatureTile(
          icon: Icons.forum_outlined,
          title: 'ارتباطات گپینو',
          subtitle: 'پیام‌رسانی و همگام‌سازی گفتگوها',
          color: Color(0xFF54C9B0),
        ),
        const SizedBox(height: 35),
        const Center(
          child: Text(
            'Designed by Majid Naraghizadeh',
            style: TextStyle(
              fontFamily: 'Georgia',
              fontStyle: FontStyle.italic,
              color: GapinoColors.gold,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

// =====================================================
// SHARED COMPONENTS
// =====================================================

class SectionHeading extends StatelessWidget {
  final String title;

  const SectionHeading({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

class FeatureTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  const FeatureTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: GapinoColors.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withOpacity(0.13),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: color, size: 25),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: GapinoColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_back_ios_new,
            size: 14,
            color: GapinoColors.muted,
          ),
        ],
      ),
    );
  }
}

// =====================================================
// GAMES HUB
// =====================================================

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  static const games = [
    ('CODE BREAKER', 'رمزگشا', 'کشف الگو و رمزهای منطقی',
      Icons.lock_outline, GapinoColors.purple),
    ('MIND MATRIX', 'ذهن برتر', 'حافظه و تشخیص توالی‌ها',
      Icons.grid_view, Color(0xFF54C9B0)),
    ('WORD FORGE', 'واژه‌ساز', 'چالش واژگان و خلاقیت',
      Icons.abc, GapinoColors.gold),
    ('MYSTERY CASE', 'پرونده مرموز', 'تحلیل سرنخ‌ها و معماها',
      Icons.manage_search, Color(0xFFFF8B83)),
    ('KNOWLEDGE ARENA', 'نبرد دانایی', 'رقابت اطلاعات عمومی',
      Icons.emoji_events_outlined, Color(0xFF70A9FF)),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const GapinoLogo(size: 45),
        const SizedBox(height: 28),
        const SectionHeading(title: 'پنج دنیای متفاوت'),
        const SizedBox(height: 8),
        const Text(
          'هر بازی با قوانین و موتور اختصاصی خود.',
          style: TextStyle(color: GapinoColors.muted),
        ),
        const SizedBox(height: 22),
        ...games.map((game) => Container(
          margin: const EdgeInsets.only(bottom: 13),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: GapinoColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white10),
          ),
          child: Row(
            children: [
              Icon(game.$4, color: game.$5, size: 32),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(game.$2,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(game.$3,
                      style: const TextStyle(
                        color: GapinoColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(game.$1,
                      style: TextStyle(
                        color: game.$5,
                        fontSize: 9,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        )),
      ],
    );
  }
}

// =====================================================
// KNOWLEDGE HUB
// =====================================================

class KnowledgeScreen extends StatelessWidget {
  const KnowledgeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GapinoLogo(size: 45),
          SizedBox(height: 30),
          SectionHeading(title: 'دانش و دانستنی‌ها'),
          SizedBox(height: 15),
          Text(
            'بانک هدف: ۵۰۰ پرسش واقعی، '
            'دسته‌بندی‌شده و دارای پاسخ معتبر.',
            style: TextStyle(
              color: GapinoColors.muted,
              height: 1.8,
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================
// MESSAGES
// =====================================================

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GapinoLogo(size: 45),
          SizedBox(height: 30),
          SectionHeading(title: 'ارتباطات'),
          SizedBox(height: 12),
          Text(
            'زیرساخت پیام‌رسانی، ذخیره محلی '
            'و همگام‌سازی آنلاین در ماژول ارتباطات '
            'پیاده‌سازی خواهد شد.',
            style: TextStyle(
              color: GapinoColors.muted,
              height: 1.8,
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================
// PROFILE AND ABOUT
// =====================================================

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const GapinoLogo(size: 48),
        const SizedBox(height: 35),
        const Center(
          child: CircleAvatar(
            radius: 43,
            backgroundColor: Color(0xFF30265D),
            child: Icon(
              Icons.person_outline,
              size: 45,
              color: GapinoColors.gold,
            ),
          ),
        ),
        const SizedBox(height: 17),
        const Center(
          child: Text(
            'Majid Naraghizadeh',
            style: TextStyle(
              fontFamily: 'Georgia',
              fontStyle: FontStyle.italic,
              fontSize: 21,
              color: GapinoColors.gold,
            ),
          ),
        ),
        const SizedBox(height: 7),
        const Center(
          child: Text(
            'Founder & Designer of GAPINO',
            style: TextStyle(color: GapinoColors.muted),
          ),
        ),
        const SizedBox(height: 30),
        const SectionHeading(title: 'درباره سازنده'),
        const SizedBox(height: 12),
        const Text(
          'مجید نراقی‌زاده، علاقه‌مند به روان‌شناسی، '
          'فلسفه، رشد انسانی و فناوری. '
          'گپینو با هدف پیوند ارتباط، دانش و سرگرمی '
          'طراحی شده است.',
          style: TextStyle(
            height: 2,
            color: Colors.white70,
          ),
        ),
        const SizedBox(height: 22),
        const FeatureTile(
          icon: Icons.school_outlined,
          title: 'تحصیلات',
          subtitle: 'علوم تربیتی، دانشگاه شیراز',
          color: GapinoColors.purple,
        ),
        const FeatureTile(
          icon: Icons.work_outline,
          title: 'حوزه فعالیت',
          subtitle: 'امور بهزیستی و خدمات تخصصی',
          color: GapinoColors.gold,
        ),
        const FeatureTile(
          icon: Icons.mail_outline,
          title: 'ایمیل ارتباطی',
          subtitle: 'پس از ثبت نشانی تأییدشده',
          color: Color(0xFF54C9B0),
        ),
        const SizedBox(height: 25),
        const Center(
          child: Text(
            'A VISION BY MAJID NARAGHIZADEH',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: GapinoColors.gold,
              fontSize: 10,
              letterSpacing: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}
