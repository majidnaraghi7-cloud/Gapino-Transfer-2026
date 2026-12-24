import 'package:flutter/material.dart';
import 'api_service.dart';

const _walletGold = Color(0xFFFFD43B);
const _walletBg = Color(0xFF08090B);
const _walletPanel = Color(0xFF171719);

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
  String? _transactionsError;
  bool _loadingTransactions = false;
  String _transactionFilter = 'all';
  int _loadVersion = 0;
  int _transactionLoadVersion = 0;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() {
    _loadVersion++;
    _transactionLoadVersion++;
    super.dispose();
  }

  Future<void> _load() async {
    final version = ++_loadVersion;
    final transactionVersion = ++_transactionLoadVersion;
    final ownerId = ApiService.instance.currentUser?['id']?.toString();
    setState(() {
      _loading = true;
      _loadingTransactions = false;
      _error = null;
    });
    if (ownerId == null || ownerId.isEmpty || !ApiService.instance.isLoggedIn) {
      setState(() {
        _wallet = {};
        _packages = [];
        _transactions = [];
        _transactionsError = null;
        _loading = false;
        _error = 'برای مشاهده کیف پول و تراکنش‌ها ابتدا وارد حساب کاربری شوید.';
      });
      return;
    }
    try {
      // Wallet and transaction history are independent reads. Fetch them
      // together, and ignore stale responses from an earlier refresh.
      // Start both independent requests together, but let a transaction
      // history outage degrade only that section instead of hiding the
      // authoritative wallet balance and coin packages.
      final walletFuture = ApiService.instance.wallet();
      String? transactionsError;
      // Attach the error handler immediately: if the wallet request fails
      // first, a later transaction failure must not become an unhandled future.
      final transactionsFuture = ApiService.instance.walletTransactions().catchError(
        (Object error) {
          transactionsError = error.toString().replaceFirst('Exception: ', '');
          return <Map<String, dynamic>>[];
        },
      );
      final walletResult = await walletFuture;
      if (!mounted || version != _loadVersion) return;
      if (ownerId == null || ownerId != ApiService.instance.currentUser?['id']?.toString()) {
        setState(() {
          _wallet = {};
          _packages = [];
          _transactions = [];
          _transactionsError = null;
          _loading = false;
          _error = 'حساب کاربری تغییر کرده است؛ کیف پول را دوباره بارگذاری کنید.';
        });
        return;
      }
      final transactions = await transactionsFuture;
      if (!mounted || version != _loadVersion) return;
      if (ownerId == null || ownerId != ApiService.instance.currentUser?['id']?.toString()) {
        setState(() {
          _wallet = {};
          _packages = [];
          _transactions = [];
          _transactionsError = null;
          _loading = false;
          _error = 'حساب کاربری تغییر کرده است؛ کیف پول را دوباره بارگذاری کنید.';
        });
        return;
      }
      final data = Map<String,dynamic>.from(walletResult['wallet'] ?? {});
      setState(() {
        _wallet = data;
        _packages = List<Map<String,dynamic>>.from(walletResult['packages'] ?? []);
        if (transactionVersion == _transactionLoadVersion) {
          _transactions = transactions;
          _transactionsError = transactionsError;
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted || version != _loadVersion) return;
      if (ownerId != ApiService.instance.currentUser?['id']?.toString() ||
          !ApiService.instance.isLoggedIn) {
        setState(() {
          _wallet = {};
          _packages = [];
          _transactions = [];
          _transactionsError = null;
          _loading = false;
          _error = 'حساب کاربری هنگام دریافت اطلاعات کیف پول تغییر کرد؛ دوباره تلاش کنید.';
        });
        return;
      }
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _retryTransactions() async {
    if (_loadingTransactions || !mounted) return;
    final ownerId = ApiService.instance.currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !ApiService.instance.isLoggedIn) {
      setState(() {
        _transactions = [];
        _transactionsError = 'برای مشاهده تراکنش‌ها ابتدا وارد حساب کاربری شوید.';
      });
      return;
    }
    final transactionVersion = ++_transactionLoadVersion;
    setState(() => _loadingTransactions = true);
    try {
      final transactions = await ApiService.instance.walletTransactions();
      if (!mounted || transactionVersion != _transactionLoadVersion ||
          ownerId != ApiService.instance.currentUser?['id']?.toString()) return;
      setState(() {
        _transactions = transactions;
        _transactionsError = null;
      });
    } catch (error) {
      if (!mounted || transactionVersion != _transactionLoadVersion ||
          ownerId != ApiService.instance.currentUser?['id']?.toString()) return;
      setState(() => _transactionsError = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      // Do not leave the previous account's history visible after a session
      // switch while this independent retry was in flight.
      if (mounted && transactionVersion == _transactionLoadVersion) {
        final activeOwnerId = ApiService.instance.currentUser?['id']?.toString();
        setState(() {
          _loadingTransactions = false;
          if (ownerId != activeOwnerId || !ApiService.instance.isLoggedIn) {
            _transactions = [];
            _transactionsError =
                'حساب کاربری تغییر کرده است؛ برای دریافت تراکنش‌های حساب جدید دوباره بارگذاری کنید.';
          }
        });
      }
    }
  }

  Widget _panel(Widget child) => Container(
    width: double.infinity, margin: const EdgeInsets.symmetric(horizontal:16,vertical:8),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [_walletPanel, _walletBg],
      ),
      borderRadius:BorderRadius.circular(22),
      border:Border.all(color:_walletGold.withValues(alpha:.24)),
      boxShadow:[
        BoxShadow(color:_walletGold.withValues(alpha:.055),blurRadius:22,spreadRadius:1,offset:const Offset(0,8)),
        BoxShadow(color:Colors.black.withValues(alpha:.28),blurRadius:16,offset:const Offset(0,7)),
      ],
    ), child:child,
  );

  String _number(dynamic value) {
    final n=int.tryParse(value?.toString() ?? '') ?? 0;
    return n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(m)=>',');
  }

  String _type(String? value) => switch(value) {
    'purchase'=>'خرید سکه', 'bonus'=>'هدیه', 'spend'=>'مصرف سکه',
    'refund'=>'بازگشت سکه', 'admin_adjustment'=>'اصلاح مدیریتی',
    'game_reward'=>'پاداش بازی',
    _=>'تراکنش',
  };

  String _transactionDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '';
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} • $hour:$minute';
  }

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
        ])),
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('بسته‌های سکه',style:TextStyle(color:_walletGold,fontWeight:FontWeight.bold,fontSize:18)),
          const SizedBox(height:8),
          ..._packages.map((p)=>Container(
            margin:const EdgeInsets.symmetric(vertical:5),padding:const EdgeInsets.all(12),
            decoration:BoxDecoration(color:_walletBg,borderRadius:BorderRadius.circular(15),border:Border.all(color:Colors.white10)),
            child:Row(children:[
              const Icon(Icons.toll_rounded,color:_walletGold,size:28),const SizedBox(width:10),
              Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text((p['title']??'بسته سکه').toString(),style:const TextStyle(fontWeight:FontWeight.bold)),
                Text('هدیه: ${_number(p['bonus'])} سکه',style:const TextStyle(color:Colors.white54,fontSize:11)),
              ])),
              Column(crossAxisAlignment:CrossAxisAlignment.end,children:[
                Text('${_number(p['coins'])} سکه',style:const TextStyle(color:_walletGold,fontWeight:FontWeight.bold)),
                Text((int.tryParse(p['price']?.toString()??'0')??0)>0?'قیمت: ${_number(p['price'])} ریال':'درگاه پرداخت تنظیم نشده',style:const TextStyle(color:Colors.white54,fontSize:10)),
              ]),
            ]),
          )),
          const SizedBox(height:8),
          const Text('خرید آنلاین تا اتصال درگاه امن غیرفعال است؛ هیچ مبلغی دریافت نمی‌شود.',style:TextStyle(color:Colors.orangeAccent,fontSize:11,height:1.6)),
        ])),
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('تاریخچه تراکنش‌ها',style:TextStyle(color:_walletGold,fontWeight:FontWeight.bold,fontSize:18)),
          const SizedBox(height:10),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: const [
              ('all', 'همه'),
              ('purchase', 'خرید'),
              ('bonus', 'هدیه'),
              ('spend', 'مصرف'),
              ('refund', 'بازگشت'),
              ('game_reward', 'پاداش بازی'),
              ('admin_adjustment', 'اصلاح مدیریتی'),
            ].map((filter) => ChoiceChip(
              label: Text(filter.$2),
              selected: _transactionFilter == filter.$1,
              onSelected: (selected) {
                if (selected) setState(() => _transactionFilter = filter.$1);
              },
              selectedColor: _walletGold.withValues(alpha: .22),
              backgroundColor: _walletBg,
              labelStyle: TextStyle(
                color: _transactionFilter == filter.$1 ? _walletGold : Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
              side: BorderSide(color: _walletGold.withValues(alpha: .2)),
              visualDensity: VisualDensity.compact,
            )).toList(),
          ),
          const SizedBox(height:8),
          if (_transactionsError == null && _transactions.isNotEmpty)
            Builder(builder: (context) {
              final filteredTransactions = _transactions.where((transaction) =>
                  _transactionFilter == 'all' ||
                  transaction['transaction_type']?.toString() == _transactionFilter);
              final netChange = filteredTransactions.fold<int>(0, (total, transaction) {
                final purchased = int.tryParse(transaction['purchased_delta']?.toString() ?? '0') ?? 0;
                final bonus = int.tryParse(transaction['bonus_delta']?.toString() ?? '0') ?? 0;
                return total + purchased + bonus;
              });
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _walletBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _walletGold.withValues(alpha: .18)),
                ),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('تراکنش‌های بارگذاری‌شده', style: TextStyle(color: Colors.white54, fontSize: 10)),
                    const SizedBox(height: 4),
                    Text(_number(_transactions.length), style: const TextStyle(color: _walletGold, fontWeight: FontWeight.bold, fontSize: 18)),
                  ])),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    const Text('خالص تغییر فیلتر انتخاب‌شده', style: TextStyle(color: Colors.white54, fontSize: 10)),
                    const SizedBox(height: 4),
                    Text(
                      '${netChange > 0 ? '+' : ''}${_number(netChange)} سکه',
                      style: TextStyle(
                        color: netChange >= 0 ? Colors.lightGreenAccent : Colors.orangeAccent,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ])),
                ]),
              );
            }),
          if (_transactionsError != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.orangeAccent.withValues(alpha: .25)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, color: Colors.orangeAccent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(
                    'تاریخچه موقتاً در دسترس نیست؛ موجودی کیف پول جداگانه دریافت شده است. ${_transactionsError}',
                    style: const TextStyle(color: Colors.orangeAccent, fontSize: 11, height: 1.6),
                  )),
                  IconButton(
                    tooltip: 'تلاش دوباره',
                    onPressed: _loadingTransactions ? null : _retryTransactions,
                    icon: _loadingTransactions
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.orangeAccent))
                        : const Icon(Icons.refresh_rounded, color: Colors.orangeAccent),
                  ),
                ],
              ),
            ),
          if (_transactionsError == null && _transactions.isNotEmpty &&
              !_transactions.any((t) => _transactionFilter == 'all' ||
                  t['transaction_type']?.toString() == _transactionFilter))
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(child: Text('تراکنشی با این نوع فیلتر پیدا نشد.', style: TextStyle(color: Colors.white54))),
            ),
          if(_transactionsError == null && _transactions.isEmpty) const Padding(padding:EdgeInsets.symmetric(vertical:18),child:Center(child:Text('هنوز تراکنشی ثبت نشده است.',style:TextStyle(color:Colors.white54)))),
          ..._transactions.where((t) =>
              _transactionFilter == 'all' ||
              t['transaction_type']?.toString() == _transactionFilter).map((t){
            final purchased=int.tryParse(t['purchased_delta']?.toString()??'0')??0;
            final bonus=int.tryParse(t['bonus_delta']?.toString()??'0')??0;
            final delta=purchased+bonus;
            return ListTile(
              contentPadding:EdgeInsets.zero,
              leading:CircleAvatar(backgroundColor:delta>=0?Colors.green.withValues(alpha:.15):Colors.red.withValues(alpha:.15),child:Icon(delta>=0?Icons.add:Icons.remove,color:delta>=0?Colors.lightGreenAccent:Colors.redAccent)),
              title:Text(_type(t['transaction_type']?.toString()),style:const TextStyle(fontSize:13)),
              subtitle:Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if ((t['description'] ?? '').toString().isNotEmpty)
                    Text((t['description']).toString(), style: const TextStyle(color: Colors.white54, fontSize: 11)),
                  if (_transactionDate(t['created_at']).isNotEmpty)
                    Text(_transactionDate(t['created_at']), style: const TextStyle(color: Colors.white38, fontSize: 10)),
                ],
              ),
              trailing:Text('${delta>0?'+':''}${_number(delta)}',style:TextStyle(color:delta>=0?Colors.lightGreenAccent:Colors.orangeAccent,fontWeight:FontWeight.bold)),
            );
          }),
        ])),
      ])),
  );
}
