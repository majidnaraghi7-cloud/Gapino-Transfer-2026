import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'api_service.dart';
import 'wallet_page.dart';
import 'theme/gapino_visual_system.dart';

const _goldInk = Color(0xFF08090D);
const _goldPanel = Color(0xFF17191F);
const _goldAccent = Color(0xFFFFD66B);

class GoldHubPage extends StatelessWidget {
  const GoldHubPage({super.key, this.initialTab = 0});

  /// Opens the wallet tab directly when a player arrives from a game purchase action.
  final int initialTab;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    initialIndex: initialTab.clamp(0, 1),
    length: 2,
    child: Scaffold(
      backgroundColor: _goldInk,
      appBar: AppBar(
        backgroundColor: _goldInk,
        title: const Text('گپینو گلد', style: TextStyle(color: _goldAccent, fontWeight: FontWeight.w900)),
        bottom: const TabBar(
          indicatorColor: _goldAccent,
          labelColor: _goldAccent,
          unselectedLabelColor: Colors.white54,
          tabs: [
            Tab(text: 'اشتراک Gold', icon: Icon(Icons.workspace_premium_rounded)),
            Tab(text: 'کیف پول و تراکنش‌ها', icon: Icon(Icons.account_balance_wallet_rounded)),
          ],
        ),
      ),
      body: GapinoAtmosphere(
        palette: GapinoPalette.home,
        child: const TabBarView(
          children: [_GoldPlansTab(), WalletPage()],
        ),
      ),
    ),
  );
}

class _GoldPlansTab extends StatefulWidget {
  const _GoldPlansTab();

  @override
  State<_GoldPlansTab> createState() => _GoldPlansTabState();
}

class _GoldPlansTabState extends State<_GoldPlansTab> {
  late Future<List<Map<String, dynamic>>> _plans;

  @override
  void initState() {
    super.initState();
    // The plan catalogue is public; account sign-in is only needed for wallet actions.
    _plans = Future<List<Map<String, dynamic>>>.sync(
      () => ApiService.instance.goldPlans(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = ApiService.instance;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _plans,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: _goldAccent));
        }
        if (snapshot.hasError) {
          return _GoldMessage(
            icon: Icons.cloud_off_rounded,
            title: 'طرح‌ها در دسترس نیستند',
            message: 'اتصال امن به سرور برقرار نشد. لطفاً دوباره تلاش کنید.',
            action: TextButton.icon(
              onPressed: () => setState(() => _plans = api.goldPlans()),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('تلاش دوباره'),
            ),
          );
        }
        final plans = snapshot.data ?? const <Map<String, dynamic>>[];
        if (plans.isEmpty) {
          return const _GoldMessage(
            icon: Icons.workspace_premium_outlined,
            title: 'طرح فعالی ثبت نشده است',
            message: 'پس از ثبت و انتشار طرح‌های معتبر در سرور، گزینه‌ها در این بخش نمایش داده می‌شوند.',
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF604B24), Color(0xFF2A2131), _goldInk],
                ),
                border: Border.all(color: _goldAccent.withValues(alpha: .3)),
              ),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.workspace_premium_rounded, color: _goldAccent, size: 34),
                  Spacer(),
                  SizedBox(width: 150, height: 112, child: SvgPicture.asset('assets/visuals/gold_chest.svg', fit: BoxFit.contain)),
                  SizedBox(width: 42, height: 52, child: SvgPicture.asset('assets/visuals/diamond.svg', fit: BoxFit.contain)),
                ]),
                SizedBox(height: 12),
                Text('GAPINO GOLD', style: TextStyle(color: _goldAccent, fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w900)),
                SizedBox(height: 6),
                Text('مزایای حساب خود را یک‌جا مدیریت کنید', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                SizedBox(height: 5),
                Text('جزئیات و قیمت‌ها از سرور دریافت می‌شوند؛ هیچ مبلغی بدون درگاه پرداخت معتبر دریافت نخواهد شد.', style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.8)),
              ]),
            ),
            const SizedBox(height: 14),
            for (final plan in plans)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _goldPanel,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _goldAccent.withValues(alpha: .18)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((plan['title'] ?? 'اشتراک Gold').toString(), style: const TextStyle(color: _goldAccent, fontSize: 16, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 7),
                  Text('مدت: ${plan['days'] ?? '—'} روز', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text('قیمت: ${plan['price'] ?? '—'} ریال', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  const SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: null,
                      child: Text('خرید غیرفعال است؛ درگاه امن هنوز متصل نشده'),
                    ),
                  ),
                ]),
              ),
          ],
        );
      },
    );
  }
}

class _GoldMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  const _GoldMessage({required this.icon, required this.title, required this.message, this.action});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: _goldAccent, size: 48),
        const SizedBox(height: 14),
        Text(title, style: const TextStyle(color: _goldAccent, fontSize: 17, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.8)),
        if (action != null) ...[const SizedBox(height: 12), action!],
      ]),
    ),
  );
}
