import 'package:flutter/material.dart';
import 'api_service.dart';
import 'wallet_page.dart';

const _goldInk = Color(0xFF08090B);
const _goldPanel = Color(0xFF171719);
const _goldAccent = Color(0xFFFFD43B);

class GoldHubPage extends StatelessWidget {
  const GoldHubPage({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      backgroundColor: _goldInk,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _goldInk,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF332807), _goldInk],
            ),
          ),
        ),
        title: const Text('گپینو گلد', style: TextStyle(
          color: _goldAccent,
          fontWeight: FontWeight.w900,
          letterSpacing: .3,
        )),
        bottom: const TabBar(
          indicatorColor: _goldAccent,
          indicatorWeight: 3,
          indicatorSize: TabBarIndicatorSize.label,
          dividerColor: Colors.white10,
          labelColor: _goldAccent,
          unselectedLabelColor: Colors.white54,
          labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
          unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
          tabs: [
            Tab(text: 'اشتراک Gold', icon: Icon(Icons.workspace_premium_rounded)),
            Tab(text: 'کیف پول و تراکنش‌ها', icon: Icon(Icons.account_balance_wallet_rounded)),
          ],
        ),
      ),
      body: const TabBarView(
        children: [_GoldPlansTab(), WalletPage()],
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
  String? _plansOwnerId;
  int _plansRequestVersion = 0;

  @override
  void initState() {
    super.initState();
    // Capture synchronous configuration errors as a Future so an unconfigured
    // server is rendered by the normal error state instead of escaping initState.
    // Do not start a network request for a signed-out visitor. The page
    // renders the sign-in state below and can load plans on a later visit.
    final api = ApiService.instance;
    _plansOwnerId = api.currentUser?['id']?.toString();
    _plans = api.isLoggedIn
        ? Future<List<Map<String, dynamic>>>.sync(() => api.goldPlans())
        : Future<List<Map<String, dynamic>>>.value(const []);
  }

  Future<void> _reloadPlans() async {
    final api = ApiService.instance;
    final ownerId = api.currentUser?['id']?.toString();
    if (!api.isLoggedIn || ownerId == null || ownerId.isEmpty) return;
    final requestVersion = ++_plansRequestVersion;
    final next = Future<List<Map<String, dynamic>>>.sync(
      () => api.goldPlans(),
    );
    setState(() {
      _plansOwnerId = ownerId;
      _plans = next;
    });
    try {
      await next;
    } catch (_) {
      // FutureBuilder renders the retryable error state.
    }
    if (!mounted || requestVersion != _plansRequestVersion) return;
    if (api.currentUser?['id']?.toString() != ownerId) {
      // Do not leave a response from the previous account visible.
      setState(() => _plans = Future.error(
        StateError('حساب کاربری هنگام دریافت طرح‌ها تغییر کرد.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = ApiService.instance;
    if (!api.isLoggedIn) {
      return const _GoldMessage(
        icon: Icons.lock_outline_rounded,
        title: 'ورود به حساب لازم است',
        message: 'برای مشاهده طرح‌های اشتراک، ابتدا وارد حساب گپینو شوید.',
      );
    }
    final currentOwnerId = api.currentUser?['id']?.toString();
    if (_plansOwnerId != currentOwnerId) {
      return _GoldMessage(
        icon: Icons.sync_rounded,
        title: 'حساب کاربری تغییر کرده است',
        message: 'برای دریافت طرح‌های حساب فعلی، فهرست را تازه‌سازی کنید.',
        action: TextButton.icon(
          onPressed: _reloadPlans,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('بارگذاری دوباره'),
        ),
      );
    }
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
              onPressed: _reloadPlans,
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
        return RefreshIndicator(
          onRefresh: _reloadPlans,
          child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF80610A), Color(0xFF302609), _goldInk],
                ),
                border: Border.all(color: _goldAccent.withValues(alpha: .48)),
              ),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.workspace_premium_rounded, color: _goldAccent, size: 34),
                SizedBox(height: 12),
                Text('GAPINO GOLD', style: TextStyle(color: _goldAccent, fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w900)),
                SizedBox(height: 6),
                Text('مزایای حساب خود را یک‌جا مدیریت کنید', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                SizedBox(height: 5),
                Text('جزئیات و قیمت‌ها از سرور دریافت می‌شوند؛ هیچ مبلغی بدون درگاه پرداخت معتبر دریافت نخواهد شد.', style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.8)),
              ]),
            ),
            const SizedBox(height: 14),
            for (var index = 0; index < plans.length; index++)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  color: _goldPanel,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _goldAccent.withValues(alpha: .32)),
                  boxShadow: [
                    BoxShadow(color: _goldAccent.withValues(alpha: .055), blurRadius: 22, offset: const Offset(0, 9)),
                  ],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      width: 43, height: 43,
                      decoration: BoxDecoration(
                        color: _goldAccent.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _goldAccent.withValues(alpha: .24)),
                      ),
                      child: const Icon(Icons.workspace_premium_rounded, color: _goldAccent, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((plan['title'] ?? 'اشتراک Gold').toString(), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 3),
                      Text(index == 0 ? 'GOLD MEMBERSHIP' : 'PREMIUM ACCESS', style: TextStyle(color: _goldAccent.withValues(alpha: .8), fontSize: 9, letterSpacing: 1.4, fontWeight: FontWeight.w800)),
                    ])),
                    const Icon(Icons.verified_rounded, color: _goldAccent, size: 20),
                  ]),
                  const SizedBox(height: 17),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                    decoration: BoxDecoration(
                      color: _goldInk,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: Colors.white.withValues(alpha: .07)),
                    ),
                    child: Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('مدت اشتراک', style: TextStyle(color: Colors.white54, fontSize: 10)),
                        const SizedBox(height: 5),
                        Text('${plan['days'] ?? '—'} روز', style: const TextStyle(color: _goldAccent, fontSize: 16, fontWeight: FontWeight.w900)),
                      ])),
                      Container(width: 1, height: 34, color: Colors.white12),
                      const SizedBox(width: 13),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('مبلغ اعلام‌شده', style: TextStyle(color: Colors.white54, fontSize: 10)),
                        const SizedBox(height: 5),
                        Text('${plan['price'] ?? '—'} ریال', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                      ])),
                    ]),
                  ),
                  const SizedBox(height: 13),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                    decoration: BoxDecoration(
                      color: _goldAccent.withValues(alpha: .07),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: _goldAccent.withValues(alpha: .2)),
                    ),
                    child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.lock_outline_rounded, color: _goldAccent, size: 16),
                      SizedBox(width: 8),
                      Flexible(child: Text('خرید تا اتصال درگاه امن غیرفعال است', textAlign: TextAlign.center, style: TextStyle(color: _goldAccent, fontSize: 11, fontWeight: FontWeight.w800))),
                    ]),
                  ),
                ]),
              ),
          ],
        ),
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
      padding: const EdgeInsets.all(24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
        decoration: BoxDecoration(
          color: _goldPanel,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _goldAccent.withValues(alpha: .22)),
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF242016), _goldPanel, _goldInk],
          ),
          boxShadow: [
            BoxShadow(
              color: _goldAccent.withValues(alpha: .06),
              blurRadius: 24,
              offset: const Offset(0, 9),
            ),
          ],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _goldAccent.withValues(alpha: .09),
              border: Border.all(color: _goldAccent.withValues(alpha: .3)),
            ),
            child: Icon(icon, color: _goldAccent, size: 38),
          ),
          const SizedBox(height: 17),
          Text(title, textAlign: TextAlign.center,
            style: const TextStyle(color: _goldAccent, fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, height: 1.8, fontSize: 12)),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ]),
      ),
    ),
  );
}
