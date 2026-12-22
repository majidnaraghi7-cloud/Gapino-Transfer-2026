import 'package:flutter/material.dart';
const _gold=Color(0xFFFFC857);
const _purple=Color(0xFF8B45FF);
const _panel=Color(0xFF211A32);

class EntertainmentHubPage extends StatelessWidget {
 const EntertainmentHubPage({super.key});
 @override Widget build(BuildContext context)=>Scaffold(
  backgroundColor:const Color(0xFF100D1B),
  appBar:AppBar(title:const Text('دیوان حافظ'),backgroundColor:_panel),
  body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
   InkWell(
    borderRadius:BorderRadius.circular(28),
    onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const HafezReadingPage())),
    child:Container(height:260,padding:const EdgeInsets.all(22),decoration:BoxDecoration(
     borderRadius:BorderRadius.circular(28),
     gradient:const LinearGradient(begin:Alignment.topRight,end:Alignment.bottomLeft,colors:[Color(0xFF633C83),Color(0xFF211A32),Color(0xFF100D1B)]),
     border:Border.all(color:_gold.withValues(alpha:.5)),
     boxShadow:[BoxShadow(color:_purple.withValues(alpha:.25),blurRadius:28,offset:const Offset(0,12))],
    ),child:Stack(children:[
     const Positioned(left:0,bottom:-18,child:Icon(Icons.auto_stories_rounded,size:150,color:Color(0x22FFFFFF))),
     const Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[
      Text('CLASSIC PERSIAN POETRY',style:TextStyle(color:_gold,fontSize:10,letterSpacing:1.8,fontWeight:FontWeight.w900)),
      SizedBox(height:16),Text('دیوان حافظ',style:TextStyle(fontSize:30,fontWeight:FontWeight.w900,color:Colors.white)),
      SizedBox(height:8),Text('غزل، شرح واژگان و خوانش تأملی',style:TextStyle(color:Colors.white70,height:1.8)),
      SizedBox(height:18),Text('ورود به دیوان  ←',style:TextStyle(color:_gold,fontWeight:FontWeight.w900)),
     ]),
    ])),
   ),
   const SizedBox(height:16),
   const Text('در این بخش فقط دیوان حافظ باقی مانده است. فال‌های دیگر و سرگرمی‌های متفرقه حذف شده‌اند.',style:TextStyle(color:Colors.white54,height:1.8,fontSize:12)),
  ])),
 );
}

class HafezReadingPage extends StatefulWidget {
  const HafezReadingPage({super.key});
  @override
  State<HafezReadingPage> createState() => _HafezReadingPageState();
}

class _HafezReadingPageState extends State<HafezReadingPage> {
  final PageController _controller = PageController();
  int _page = 0;
  static const _count = 5;
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  void _move(int delta) => _controller.animateToPage((_page + delta).clamp(0, _count - 1), duration: const Duration(milliseconds: 420), curve: Curves.easeInOutCubic);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: const Color(0xFF100D1B),
      appBar: AppBar(
        title: const Text('دیوان حافظ'),
        backgroundColor: const Color(0xFF211A32),
        actions: [Center(child: Padding(padding: const EdgeInsetsDirectional.only(end: 18), child: Text('${_page + 1} / $_count', style: const TextStyle(color: Color(0xFFFFD98A), fontWeight: FontWeight.bold))))],
      ),
      body: Column(children: [
        Expanded(child: PageView(
          controller: _controller,
          onPageChanged: (v) => setState(() => _page = v),
          children: [
            _pageSheet(null, Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                width: 138,
                height: 138,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(colors: [Color(0xFFFFE6A8), Color(0xFF9C622C)]),
                  boxShadow: const [BoxShadow(color: Color(0x665A351D), blurRadius: 24, offset: Offset(0, 10))],
                ),
                child: ClipOval(
                  child: Image.network(
                    'https://commons.wikimedia.org/wiki/Special:FilePath/Divan_hafiz.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => const ColoredBox(
                      color: Color(0xFFE8D2A9),
                      child: Icon(Icons.menu_book_rounded, size: 82, color: Color(0xFF44291F)),
                    ),
                    loadingBuilder: (context, child, progress) => progress == null
                        ? child
                        : const ColoredBox(color: Color(0xFFE8D2A9), child: Center(child: CircularProgressIndicator(color: Color(0xFF9C622C)))),
                  ),
                ),
              ),
              const SizedBox(height: 25),
              const Text('دیوان حافظ', style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 38, fontWeight: FontWeight.w900, color: Color(0xFF5A321E))),
              const SizedBox(height: 12),
              const Text('برگزیده‌ای از غزل‌های خواجه شمس‌الدین محمد حافظ شیرازی', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 2, color: Color(0xFF72523A))),
              const SizedBox(height: 8),
              const Text('نگاره تاریخی حافظ • منبع: Wikimedia Commons', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: Color(0xFF8A7764))),
              const SizedBox(height: 26),
              Container(width: 90, height: 2, color: const Color(0xFFB88B4A)),
              const SizedBox(height: 16),
              const Text('شعر • معنا • تأمل', style: TextStyle(color: Color(0xFF8A633D), fontWeight: FontWeight.bold)),
              const SizedBox(height: 28),
              const Text('برای ورق‌زدن، صفحه را بکشید یا دکمه صفحه بعد را بزنید', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF8A7764), fontSize: 12)),
            ])),
            _pageSheet('غزل نخست • آغاز راه', const Text('الا یا ایها الساقی\n\nالا یا ایها الساقی ادر کأسا و ناولها\nکه عشق آسان نمود اول ولی افتاد مشکل‌ها\n\nبه بوی نافه‌ای کآخر صبا زان طره بگشاید\nز تاب جعد مشکینش چه خون افتاد در دل‌ها\n\nمرا در منزل جانان چه امن عیش چون هر دم\nجرس فریاد می‌دارد که بربندید محمل‌ها', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'NotoNastaliqUrdu', color: Color(0xFF43291F), fontSize: 21, height: 2.15, fontWeight: FontWeight.w400))),
            _pageSheet('غزل نخست • ادامه', const Text('شب تاریک و بیم موج\n\nبه می سجاده رنگین کن گرت پیر مغان گوید\nکه سالک بی‌خبر نبود ز راه و رسم منزل‌ها\n\nشب تاریک و بیم موج و گردابی چنین هایل\nکجا دانند حال ما سبکباران ساحل‌ها\n\nحافظ شیرازی', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'NotoNastaliqUrdu', color: Color(0xFF43291F), fontSize: 21, height: 2.15, fontWeight: FontWeight.w400))),
            _pageSheet('شرح واژگان', const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              _BookTerm(term: 'ساقی', meaning: 'باده‌دهنده؛ در خوانش عرفانی نمادی از بخشنده شور و معرفت.'),
              _BookTerm(term: 'نافه', meaning: 'کیسه خوش‌بوی مشک؛ نماد عطر و لطافت.'),
              _BookTerm(term: 'طره', meaning: 'زلف و موی پیچیده و تاب‌دار.'),
              _BookTerm(term: 'محمل', meaning: 'کجاوه یا وسیله سفر؛ نشانه حرکت و کوچ.'),
              SizedBox(height: 18),
              Text('شب، موج و گرداب در این غزل می‌توانند نماد دشواری، تردید و گذر از مسیرهای ناشناخته باشند.', style: TextStyle(color: Color(0xFF654A36), height: 2, fontSize: 15)),
            ])),
            _pageSheet('تفسیر و برداشت', const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('راهی که آسان نمی‌ماند', style: TextStyle(color: Color(0xFF8D5129), fontSize: 22, fontWeight: FontWeight.w900)),
              SizedBox(height: 14),
              Text('حافظ از دشواری راه عشق و جست‌وجوی حقیقت سخن می‌گوید. آغاز یک مسیر ممکن است دل‌انگیز و ساده به نظر برسد، اما ادامه آن به صبر، آگاهی و پذیرش دشواری‌ها نیاز دارد. تصویر شب تاریک و موج و گرداب، تجربه روزهای مبهم و پراضطراب را به یاد می‌آورد؛ تجربه‌ای که تماشاگر ساحل‌نشین لزوماً آن را درک نمی‌کند.', style: TextStyle(color: Color(0xFF654A36), height: 2, fontSize: 15)),
              SizedBox(height: 18),
              Text('برداشت برای امروز', style: TextStyle(color: Color(0xFF9A5B2C), fontSize: 18, fontWeight: FontWeight.w900)),
              SizedBox(height: 8),
              Text('اگر در مسیر هدفی با دشواری روبه‌رو شده‌ای، پیش از ناامیدی مکث کن و مسیر را دوباره بسنج. سختی همیشه نشانه بی‌ارزش‌بودن راه نیست؛ اما امید نیز جای بررسی واقعیت‌ها را نمی‌گیرد.', style: TextStyle(color: Color(0xFF654A36), height: 2, fontSize: 15)),
              SizedBox(height: 14),
              Text('این برداشت ادبی و نمادین است؛ فال حافظ پیش‌بینی قطعی آینده یا مبنای تصمیم‌های مهم نیست.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF8A7764), height: 1.8, fontSize: 12)),
            ])),
          ],
        )),
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 18), child: Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _page == 0 ? null : () => _move(-1), icon: const Icon(Icons.arrow_forward), label: const Text('صفحه قبل'), style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFFFD98A)))),
          const SizedBox(width: 12),
          Expanded(child: FilledButton.icon(onPressed: _page == _count - 1 ? null : () => _move(1), icon: const Icon(Icons.auto_stories), label: Text(_page == 0 ? 'گشودن کتاب' : 'صفحه بعد'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B45FF)))),
        ])),
      ]),
    ),
  );

  Widget _pageSheet(String? heading, Widget content) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFFFFF4D9), Color(0xFFE8D2A9), Color(0xFFFFF0D0)]),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFB88B4A), width: 2),
        boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 22, offset: Offset(0, 10))],
      ),
      child: Stack(children: [
        Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _BookBorderPainter()))),
        Column(children: [
          if (heading != null) ...[Text(heading, style: const TextStyle(color: Color(0xFF9A5B2C), fontSize: 13, fontWeight: FontWeight.bold)), const SizedBox(height: 10), Container(height: 1, color: const Color(0x66B88B4A)), const SizedBox(height: 8)],
          Expanded(child: Center(child: SingleChildScrollView(child: content))),
          const SizedBox(height: 8),
          const Text('✦  دیوان حافظ  ✦', style: TextStyle(color: Color(0xFF9A5B2C), fontSize: 11, letterSpacing: 1)),
        ]),
      ]),
    ),
  );
}

class _BookTerm extends StatelessWidget {
  const _BookTerm({required this.term, required this.meaning});
  final String term;
  final String meaning;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: RichText(text: TextSpan(style: const TextStyle(color: Color(0xFF654A36), fontSize: 14, height: 1.8), children: [
      TextSpan(text: '$term: ', style: const TextStyle(color: Color(0xFF9A5B2C), fontWeight: FontWeight.w900)),
      TextSpan(text: meaning),
    ])),
  );
}

class _BookBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0x229A5B2C)..style = PaintingStyle.stroke..strokeWidth = 1;
    const m = 9.0;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(m, m, size.width - 2*m, size.height - 2*m), const Radius.circular(5)), p);
    for (final x in [m, size.width-m]) { for (final y in [m, size.height-m]) { canvas.drawCircle(Offset(x, y), 5, p); } }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
