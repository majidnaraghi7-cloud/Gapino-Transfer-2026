import 'package:flutter/material.dart';
import 'api_service.dart';
import 'wallet_state.dart';

const _walletGold = Color(0xFFFFC857);
const _walletBg = Color(0xFF100D1B);
const _walletPanel = Color(0xFF211A32);

class WalletPage extends StatefulWidget {
  const WalletPage({super.key});
  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  bool _loading = true;
  String? _error;
  Map<String,dynamic> _wallet = {};
  List<Map<String,dynamic>> _packages = [];
  List<Map<String,dynamic>> _transactions = [];
  int _loadVersion = 0;
  String? _selectedPackageCode;
  bool _claimingBonus = false;

  Future<void> _claimDailyBonus() async {
    if (_claimingBonus) return;
    setState(() => _claimingBonus = true);
    final ownerId = ApiService.instance.currentUser?['id']?.toString();
    try {
      final result = await ApiService.instance.claimDailyCoinBonus();
      if (mounted && ApiService.instance.currentUser?['id']?.toString() == ownerId) {
        await _load();
      }
      if (!mounted ||
          ApiService.instance.currentUser?['id']?.toString() != ownerId) return;
      final awarded = int.tryParse(result['coins_awarded']?.toString() ?? '0') ?? 0;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(awarded > 0 ? '۱۰ سکه پاداش روزانه به کیف پول اضافه شد.' : 'پاداش امروز قبلاً دریافت شده است.'),
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString().replaceFirst('Exception: ', '')),
        backgroundColor: Colors.red.shade800,
      ));
    } finally {
      if (mounted) setState(() => _claimingBonus = false);
    }
  }

  void _confirmPackage(Map<String, dynamic> package) {
    final code = package['code']?.toString();
    setState(() => _selectedPackageCode = code);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _walletPanel,
        title: const Text('تأیید بسته سکه', style: TextStyle(color: _walletGold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text((package['title'] ?? 'بسته سکه').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('دریافتی: ${_number(package['coins'])} سکه'),
            Text('هدیه: ${_number(package['bonus'])} سکه'),
            Text('مبلغ: ${_number(package['price'])} ریال'),
            const SizedBox(height: 12),
            const Text(
              'درگاه پرداخت هنوز متصل نیست. هیچ مبلغی دریافت و هیچ سکه‌ای شارژ نمی‌شود.',
              style: TextStyle(color: Colors.orangeAccent, height: 1.6, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('متوجه شدم')),
          const FilledButton(onPressed: null, child: Text('پرداخت فعلاً غیرفعال است')),
        ],
      ),
    );
  }


  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final version = ++_loadVersion;
    final ownerId = ApiService.instance.currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !ApiService.instance.isLoggedIn) {
      WalletState.balance.value = 0;
      if (!mounted) return;
      setState(() {
        _wallet = {};
        _packages = [];
        _transactions = [];
        _loading = false;
        _error = 'برای مشاهده کیف پول، ابتدا وارد حساب گپینو شوید.';
      });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      // Wallet and transaction history are independent reads. Fetch them
      // together, and bind the result to the account that started this load.
      final results = await Future.wait<Object>([
        ApiService.instance.wallet(),
        ApiService.instance.walletTransactions(),
      ]);
      if (!mounted || version != _loadVersion) return;
      if (ApiService.instance.currentUser?['id']?.toString() != ownerId ||
          !ApiService.instance.isLoggedIn) {
        await _load();
        return;
      }
      final walletResult = results[0] as Map<String, dynamic>;
      final transactions = results[1] as List<Map<String, dynamic>>;
      final data = Map<String,dynamic>.from(walletResult['wallet'] ?? {});
      WalletState.balance.value = int.tryParse(data['total_balance']?.toString() ?? '') ?? 0;
      setState(() {
        _wallet = data;
        _packages = List<Map<String,dynamic>>.from(walletResult['packages'] ?? []);
        _transactions = transactions;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || version != _loadVersion) return;
      if (ApiService.instance.currentUser?['id']?.toString() != ownerId ||
          !ApiService.instance.isLoggedIn) {
        await _load();
        return;
      }
      setState(() { _loading = false; _error = e.toString().replaceFirst('Exception: ', ''); });
    }
  }

  Widget _panel(Widget child) => Container(
    width: double.infinity, margin: const EdgeInsets.symmetric(horizontal:16,vertical:8),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color:_walletPanel, borderRadius:BorderRadius.circular(22),
      border:Border.all(color:_walletGold.withValues(alpha:.2)),
      boxShadow:[BoxShadow(color:_walletGold.withValues(alpha:.05),blurRadius:18,spreadRadius:1)],
    ), child:child,
  );

  String _number(dynamic value) {
    final n=int.tryParse(value?.toString() ?? '') ?? 0;
    return n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(m)=>',');
  }

  String _type(String? value) => switch(value) {
    'purchase'=>'خرید سکه', 'bonus'=>'هدیه', 'spend'=>'مصرف سکه',
    'refund'=>'بازگشت سکه', 'admin_adjustment'=>'اصلاح مدیریتی',
    _=>'تراکنش',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor:_walletBg,
    appBar:AppBar(
      backgroundColor:_walletBg, title:const Text('گپینو گلد | کیف پول',style:TextStyle(color:_walletGold,fontWeight:FontWeight.bold)),
      actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh_rounded,color:_walletGold))],
    ),
    body:_loading ? const Center(child:CircularProgressIndicator(color:_walletGold))
      : _error != null ? Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Icon(Icons.account_balance_wallet_outlined,color:_walletGold,size:48),
        const SizedBox(height:12),Text(_error!,textAlign:TextAlign.center),
        const SizedBox(height:12),FilledButton(onPressed:_load,child:const Text('تلاش دوباره')),
      ])))
      : RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.only(top:10,bottom:28),children:[
        _panel(Column(children:[
          const Row(mainAxisAlignment:MainAxisAlignment.center,children:[
            Icon(Icons.diamond_outlined,color:_walletGold,size:26),SizedBox(width:8),
            Text('موجودی کل سکه‌ها',style:TextStyle(color:_walletGold,fontWeight:FontWeight.bold,fontSize:17)),
          ]),
          const SizedBox(height:14),
          Text(_number(_wallet['total_balance']),style:const TextStyle(color:Colors.white,fontSize:38,fontWeight:FontWeight.w800)),
          const SizedBox(height:16),
          Row(children:[
            Expanded(child:Column(children:[const Text('خریداری‌شده',style:TextStyle(color:Colors.white60,fontSize:12)),const SizedBox(height:5),Text(_number(_wallet['purchased_balance']),style:const TextStyle(color:_walletGold,fontSize:19,fontWeight:FontWeight.bold))])),
            Container(width:1,height:42,color:Colors.white12),
            Expanded(child:Column(children:[const Text('هدیه‌ای',style:TextStyle(color:Colors.white60,fontSize:12)),const SizedBox(height:5),Text(_number(_wallet['bonus_balance']),style:const TextStyle(color:Colors.lightGreenAccent,fontSize:19,fontWeight:FontWeight.bold))])),
          ]),
          const SizedBox(height:12),
          const Text('موجودی از سرور دریافت می‌شود و در گوشی قابل دستکاری نیست.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white54,fontSize:11)),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _claimingBonus ? null : _claimDailyBonus,
              icon: _claimingBonus
                  ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.card_giftcard_rounded),
              label: const Text('دریافت پاداش روزانه • ۱۰ سکه'),
            ),
          ),

        ])),
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('بسته‌های سکه',style:TextStyle(color:_walletGold,fontWeight:FontWeight.bold,fontSize:18)),
          const SizedBox(height:8),

          if (_packages.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(child: Text('بسته‌ای از سرور دریافت نشد؛ برای تازه‌سازی صفحه را به پایین بکشید.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54))),
            ),
          ..._packages.map((p) {
            final selected = _selectedPackageCode == p['code']?.toString();
            return Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: () => _confirmPackage(p),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: selected ? const Color(0xFF342A40) : _walletBg,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: selected ? _walletGold : Colors.white10),
                  ),
                  child: Row(children: [
                    const Icon(Icons.toll_rounded, color: _walletGold, size: 28),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((p['title'] ?? 'بسته سکه').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('هدیه: ${_number(p['bonus'])} سکه', style: const TextStyle(color: Colors.white54, fontSize: 11)),
                    ])),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('${_number(p['coins'])} سکه', style: const TextStyle(color: _walletGold, fontWeight: FontWeight.bold)),
                      Text((int.tryParse(p['price']?.toString() ?? '0') ?? 0) > 0 ? 'قیمت: ${_number(p['price'])} ریال' : 'قیمت تعیین نشده', style: const TextStyle(color: Colors.white54, fontSize: 10)),
                    ]),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_left_rounded, color: _walletGold),
                  ]),
                ),
              ),
            );
          }),
          const SizedBox(height:8),
          const Text('خرید آنلاین تا اتصال درگاه امن غیرفعال است؛ هیچ مبلغی دریافت نمی‌شود.',style:TextStyle(color:Colors.orangeAccent,fontSize:11,height:1.6)),
        ])),
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('تاریخچه تراکنش‌ها',style:TextStyle(color:_walletGold,fontWeight:FontWeight.bold,fontSize:18)),
          const SizedBox(height:8),
          if(_transactions.isEmpty) const Padding(padding:EdgeInsets.symmetric(vertical:18),child:Center(child:Text('هنوز تراکنشی ثبت نشده است.',style:TextStyle(color:Colors.white54)))),
          ..._transactions.map((t){
            final purchased=int.tryParse(t['purchased_delta']?.toString()??'0')??0;
            final bonus=int.tryParse(t['bonus_delta']?.toString()??'0')??0;
            final delta=purchased+bonus;
            return ListTile(
              contentPadding:EdgeInsets.zero,
              leading:CircleAvatar(backgroundColor:delta>=0?Colors.green.withValues(alpha:.15):Colors.red.withValues(alpha:.15),child:Icon(delta>=0?Icons.add:Icons.remove,color:delta>=0?Colors.lightGreenAccent:Colors.redAccent)),
              title:Text(_type(t['transaction_type']?.toString()),style:const TextStyle(fontSize:13)),
              subtitle:Text((t['description']??'').toString(),style:const TextStyle(color:Colors.white54,fontSize:11)),
              trailing:Text('${delta>0?'+':''}${_number(delta)}',style:TextStyle(color:delta>=0?Colors.lightGreenAccent:Colors.orangeAccent,fontWeight:FontWeight.bold)),
            );
          }),
        ])),
      ])),
  );
}
