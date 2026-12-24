import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _ink = Color(0xFF100D1B);
const _panel = Color(0xFF211A32);
const _gold = Color(0xFFFFC857);
const _purple = Color(0xFF8B45FF);

class _CatalogItem {
  final String id, title, subtitle, description, preview;
  const _CatalogItem(this.id, this.title, this.subtitle, this.description, this.preview);
}

const _weeklyBooks = <_CatalogItem>[
  _CatalogItem(
    'meaning', 'انسان در جست‌وجوی معنا', 'ویکتور فرانکل • روان‌شناسی و معنا',
    'روایتی تأمل‌برانگیز درباره معناجویی، انتخاب نگرش و تاب‌آوری در شرایط دشوار.',
    'گاهی پرسش اصلی این نیست که زندگی از ما چه می‌خواهد؛ بلکه این است که ما در برابر موقعیتی که در آن قرار گرفته‌ایم چه پاسخی انتخاب می‌کنیم.\n\nاین پیش‌نمایش، متنی تألیفی برای آشنایی با ایده محوری کتاب است و جایگزین متن ناشر نیست.'
  ),
  _CatalogItem(
    'thinking', 'تفکر، سریع و کند', 'دنیل کانمن • روان‌شناسی شناختی',
    'آشنایی با دو شیوه متفاوت پردازش اطلاعات و خطاهایی که در قضاوت‌های روزمره رخ می‌دهند.',
    'ذهن همیشه برای رسیدن به پاسخ، همه اطلاعات را با دقت یکسان بررسی نمی‌کند. گاهی پاسخ سریع و شهودی مفید است و گاهی همان سرعت می‌تواند ما را به نتیجه‌ای نادرست برساند.\n\nاین متن، معرفی تألیفی موضوع کتاب است؛ نه بازنشر صفحات آن.'
  ),
  _CatalogItem(
    'money', 'روان‌شناسی پول', 'مورگان هاوزل • رفتار مالی',
    'بررسی نقش تجربه، هیجان، شانس و رفتار انسانی در تصمیم‌های مالی.',
    'تصمیم مالی فقط یک محاسبه ریاضی نیست. تجربه‌های شخصی، احساس امنیت، عادت‌ها و برداشت ما از ریسک نیز بر انتخاب‌ها اثر می‌گذارند.\n\nاین پیش‌نمایش کوتاه به‌صورت اختصاصی برای کتابخانه گپینو نوشته شده است.'
  ),
  _CatalogItem('habits', 'عادت‌های اتمی', 'جیمز کلیر • توسعه فردی', 'چگونه تغییرهای کوچک و پیوسته می‌توانند در بلندمدت به رفتارهای پایدار تبدیل شوند.', 'تغییر پایدار معمولاً با تصمیم‌های بسیار بزرگ آغاز نمی‌شود؛ محیط، نشانه‌ها و تکرار رفتارهای کوچک می‌توانند مسیر عادت را شکل دهند. این معرفی، متن تألیفی گپینو است.'),
  _CatalogItem('habitchange', 'قدرت عادت', 'چارلز داهیگ • روان‌شناسی رفتار', 'نگاهی به چرخه نشانه، رفتار و پاداش و نقش آن در شکل‌گیری عادت‌ها.', 'برای شناخت یک عادت می‌توان به نشانه‌ای که آن را فعال می‌کند، رفتار تکرارشونده و پیامدی که آن را تقویت می‌کند توجه کرد. این معرفی، متن تألیفی گپینو است.'),
  _CatalogItem('emotional', 'هوش هیجانی', 'دانیل گلمن • روان‌شناسی', 'آشنایی با نقش شناخت هیجان‌ها، خودتنظیمی و مهارت‌های ارتباطی.', 'شناخت هیجان نخستین گام برای پاسخ سنجیده‌تر است؛ نام‌گذاری احساس و توجه به زمینه آن می‌تواند به انتخاب رفتاری آگاهانه‌تر کمک کند.'),
  _CatalogItem('mindset', 'طرز فکر', 'کارول دوک • روان‌شناسی تربیتی', 'بررسی باورهای مربوط به توانایی، یادگیری و رشد مهارت‌ها.', 'باور ما درباره امکان یادگیری می‌تواند بر تلاش و واکنش به بازخورد اثر بگذارد. رشد مهارت به تمرین، راهبرد مناسب و بازخورد نیاز دارد.'),
  _CatalogItem('influence', 'روان‌شناسی نفوذ', 'رابرت چالدینی • روان‌شناسی اجتماعی', 'مروری بر اصول اثرگذاری اجتماعی و تصمیم‌گیری در تعاملات روزمره.', 'شناخت سازوکارهای نفوذ اجتماعی به ما کمک می‌کند پیام‌ها را نقادانه‌تر ارزیابی کنیم و در برابر فشارهای تصمیم‌گیری مکث آگاهانه داشته باشیم.'),
  _CatalogItem('deepwork', 'کار عمیق', 'کال نیوپورت • تمرکز و بهره‌وری', 'راهکارهایی برای محافظت از تمرکز و انجام کارهای دشوار در محیط پر از حواس‌پرتی.', 'تمرکز عمیق مهارتی قابل تمرین است. کم‌کردن وقفه‌ها، تعیین بازه‌های مشخص و روشن‌کردن هدف هر نشست می‌تواند کیفیت کار فکری را بالا ببرد. این پیش‌نمایش، متن تألیفی گپینو است.'),
  _CatalogItem('clearthinking', 'هنر شفاف اندیشیدن', 'رولف دوبلی • تفکر نقادانه', 'مروری بر خطاهای شناختی رایج و دام‌هایی که تصمیم‌گیری روزمره را منحرف می‌کنند.', 'ذهن انسان گاهی برای قضاوت سریع از میان‌برها استفاده می‌کند. شناخت خطاهایی مانند تأییدطلبی و اعتمادبه‌نفس بیش از حد، نخستین قدم برای تصمیم سنجیده‌تر است. این متن معرفی اختصاصی گپینو است.'),
  _CatalogItem('alchemist', 'کیمیاگر', 'پائولو کوئیلو • رمان و معنا', 'رمانی درباره سفر، انتخاب، امید و جست‌وجوی معنای شخصی.', 'این اثر از مسیر سفر بیرونی برای طرح پرسش‌هایی درباره خواسته‌ها، ترس‌ها و معنای تجربه‌های زندگی استفاده می‌کند. این یادداشت، برداشت معرفی‌محور گپینو است.'),
  _CatalogItem('fouragreements', 'چهار میثاق', 'دون میگوئل روئیز • خودشناسی', 'چهار اصل پیشنهادی نویسنده برای ارتباط، مسئولیت‌پذیری و نگاه به تجربه‌های روزمره.', 'این کتاب مجموعه‌ای از توصیه‌های تأملی درباره دقیق‌گویی، شخصی‌نکردن رفتار دیگران و پرهیز از فرض‌های بی‌پایه ارائه می‌کند؛ نه جایگزین دانش تخصصی روان‌شناسی.'),
  _CatalogItem('sapiens', 'انسان خردمند', 'یووال نوح هراری • تاریخ و جامعه', 'روایتی کلان از تاریخ انسان، همکاری اجتماعی و شکل‌گیری نهادها و روایت‌های مشترک.', 'این کتاب با نگاهی گسترده به تاریخ بشر، پرسش‌هایی درباره همکاری، فرهنگ و ساختارهای اجتماعی مطرح می‌کند. دیدگاه‌های آن را می‌توان موضوع گفت‌وگوی انتقادی دانست.'),
];

const _films = <_CatalogItem>[
  _CatalogItem('limitless', 'Limitless', '2011 • علمی‌تخیلی / هیجانی',
    'مردی با تجربه‌ای تازه از توانایی‌های شناختی خود روبه‌رو می‌شود؛ فیلمی درباره جاه‌طلبی، تصمیم و پیامدهای قدرت.',
    'محور جذاب فیلم، فقط افزایش توانایی نیست؛ بلکه پرسش از بهای انتخاب‌ها و پیامدهای استفاده از ظرفیت‌های تازه انسان است.'),
  _CatalogItem('lucy', 'Lucy', '2014 • اکشن / علمی‌تخیلی',
    'داستانی پرشتاب درباره دگرگونی توانایی‌های انسانی؛ با رویکردی اغراق‌آمیز و علمی‌تخیلی.',
    'فیلم را بهتر است یک فرض داستانی سرگرم‌کننده بدانیم، نه تصویری علمی از عملکرد واقعی مغز.'),
  _CatalogItem('upgrade', 'Upgrade', '2018 • علمی‌تخیلی / اکشن',
    'پیوند انسان و فناوری در روایتی پرتعلیق درباره اختیار، کنترل و هویت.',
    'پرسش مرکزی اثر این است که وقتی فناوری در تصمیم‌گیری انسان دخالت می‌کند، مرز اختیار کجاست؟'),
  _CatalogItem('hanna', 'Hanna', '2011 • اکشن / درام',
    'داستان دختری با آموزش‌های غیرمعمول که وارد جهانی پیچیده‌تر از محیط رشد خود می‌شود.',
    'فیلم بر تربیت، هویت، استقلال و فاصله میان مهارت آموخته‌شده و تجربه واقعی زندگی تمرکز دارد.'),
  _CatalogItem('predestination', 'Predestination', '2014 • معمایی / علمی‌تخیلی',
    'روایتی معمایی درباره هویت، انتخاب و ساختار زمان.',
    'تماشاگر به‌تدریج با پرسش‌هایی درباره رابطه علت و معلول و برداشت انسان از هویت روبه‌رو می‌شود.'),
  _CatalogItem('moon', 'Moon', '2009 • علمی‌تخیلی / درام',
    'داستانی شخصیت‌محور درباره تنهایی، حافظه و هویت در یک مأموریت فضایی.',
    'اثر با فضایی مینیمال، پرسش‌های اخلاقی و روان‌شناختی مهمی را درباره خودشناسی مطرح می‌کند.'),
  _CatalogItem('inception', 'Inception', '2010 • علمی‌تخیلی / معمایی',
    'روایتی چندلایه درباره رؤیا، حافظه، ادراک و مرز واقعیت.',
    'تماشاگر باید سرنخ‌ها را کنار هم بگذارد و درباره اعتماد به ادراک شخصیت‌ها فکر کند؛ انتخابی مناسب برای علاقه‌مندان معماهای ذهنی.'),
  _CatalogItem('arrival', 'Arrival', '2016 • علمی‌تخیلی / درام',
    'تماس با موجودات ناشناخته در داستانی آرام و اندیشه‌برانگیز درباره زبان و زمان.',
    'فیلم نشان می‌دهد زبان چگونه می‌تواند بر برداشت ما از جهان اثر بگذارد و در کنار تعلیق، موضوع ارتباط و همدلی را پیش می‌کشد.'),
  _CatalogItem('interstellar', 'Interstellar', '2014 • علمی‌تخیلی / ماجراجویی',
    'سفری فضایی با محوریت بقا، خانواده و آینده بشر.',
    'در کنار جلوه‌های علمی‌تخیلی، رابطه‌های انسانی و تصمیم‌های دشوار در شرایط بحرانی هسته احساسی داستان را می‌سازند.'),
  _CatalogItem('prestige', 'The Prestige', '2006 • معمایی / درام',
    'رقابت دو شعبده‌باز که به وسواس، فریب و بهای جاه‌طلبی گره می‌خورد.',
    'جزئیات ظاهراً کوچک در روایت اهمیت پیدا می‌کنند؛ فیلم برای تماشای دوباره و کشف سرنخ‌ها ساخته شده است.'),
  _CatalogItem('truman', 'The Truman Show', '1998 • درام / کمدی',
    'مردی کم‌کم به واقعی‌بودن جهانی که در آن زندگی می‌کند شک می‌کند.',
    'اثر پرسش‌هایی درباره حریم خصوصی، رسانه، اختیار و حق انتخاب مطرح می‌کند و همچنان برای گفت‌وگو درباره زندگی نمایشی جذاب است.'),
];

class BooksPage extends StatefulWidget {
  const BooksPage({super.key});
  @override
  State<BooksPage> createState() => _BooksPageState();
}

class _BooksPageState extends State<BooksPage> {
  Set<String> saved = {};
  final searchController = TextEditingController();
  String searchText = '';
  bool savedOnly = false;
  @override
  void initState() {
    super.initState();
    _loadSaved();
  }
  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => saved = (prefs.getStringList('gapino_saved_books') ?? []).toSet());
  }
  Future<void> _toggle(String id) async {
    final wasSaved = saved.contains(id);
    setState(() {
      if (wasSaved) {
        saved.remove(id);
      } else {
        saved.add(id);
      }
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final persisted = await prefs.setStringList(
        'gapino_saved_books',
        saved.toList()..sort(),
      );
      if (!persisted) throw StateError('ذخیره نشان‌شده‌ها انجام نشد.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (wasSaved) {
          saved.add(id);
        } else {
          saved.remove(id);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ذخیره کتاب انجام نشد؛ دوباره تلاش کن.')),
      );
    }
  }
  @override
  void dispose() { searchController.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final weekNumber = DateTime.now().difference(DateTime(2026, 1, 1)).inDays ~/ 7;
    final start = ((weekNumber % ((_weeklyBooks.length + 2) ~/ 3)) * 3) % _weeklyBooks.length;
    final weeklySelection = List.generate(3, (index) => _weeklyBooks[(start + index) % _weeklyBooks.length]);
    final bookSource = savedOnly
        ? _weeklyBooks.where((book) => saved.contains(book.id))
        : searchText.trim().isNotEmpty ? _weeklyBooks : weeklySelection;
    final visibleBooks = bookSource.where((book) => '${book.title} ${book.subtitle}'.toLowerCase().contains(searchText.toLowerCase())).toList();
    return ListView(
    padding: const EdgeInsets.only(bottom: 20),
    children: [
      const _HubHeader(title: 'کتابخانه گپینو', subtitle: 'هر هفته سه پیشنهاد تازه؛ همراه با معرفی و پیش‌نمایش آفلاین'),
      const _FeatureBanner(title: 'چند دقیقه برای ذهن خودت', subtitle: 'کتاب‌های منتخب، ایده‌های ماندگار و پیش‌نمایش‌های اختصاصی گپینو', icon: Icons.auto_stories_rounded, tag: 'کتاب‌های منتخب'),
      const _HubNotice(text: 'پیش‌نمایش‌های این بخش متن‌های تألیفی گپینو هستند. انتشار متن واقعی کتاب‌ها فقط با مجوز ناشر یا صاحب حق نشر انجام می‌شود.'),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: TextField(controller: searchController, onChanged: (value) => setState(() => searchText = value), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'جست‌وجوی کتاب'))),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: FilterChip(label: const Text('فقط نشان‌شده‌ها'), selected: savedOnly, onSelected: (value) => setState(() => savedOnly = value))),
      if (visibleBooks.isEmpty) const _HubNotice(text: 'کتابی با این جست‌وجو پیدا نشد.'),
      ...visibleBooks.map((book) => _CatalogCard(
        item: book,
        saved: saved.contains(book.id),
        onSave: () => _toggle(book.id),
        actionLabel: 'مطالعه پیش‌نمایش',
      )),
    ],
  );
  }
}

class FilmsPage extends StatefulWidget {
  const FilmsPage({super.key});
  @override
  State<FilmsPage> createState() => _FilmsPageState();
}

class _FilmsPageState extends State<FilmsPage> {
  Set<String> saved = {};
  final searchController = TextEditingController();
  String searchText = '';
  bool savedOnly = false;
  String selectedGenre = 'همه';
  static const genres = ['همه', 'علمی‌تخیلی', 'اکشن', 'درام', 'معمایی'];
  @override
  void initState() {
    super.initState();
    _loadSaved();
  }
  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => saved = (prefs.getStringList('gapino_saved_films') ?? []).toSet());
  }
  Future<void> _toggle(String id) async {
    final wasSaved = saved.contains(id);
    setState(() {
      if (wasSaved) {
        saved.remove(id);
      } else {
        saved.add(id);
      }
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final persisted = await prefs.setStringList(
        'gapino_saved_films',
        saved.toList()..sort(),
      );
      if (!persisted) throw StateError('ذخیره نشان‌شده‌ها انجام نشد.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (wasSaved) {
          saved.add(id);
        } else {
          saved.remove(id);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ذخیره فیلم انجام نشد؛ دوباره تلاش کن.')),
      );
    }
  }
  @override
  void dispose() { searchController.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final visibleFilms = _films.where((film) => (selectedGenre == 'همه' || film.subtitle.contains(selectedGenre)) && (!savedOnly || saved.contains(film.id)) && ('${film.title} ${film.subtitle}'.toLowerCase().contains(searchText.toLowerCase()))).toList();
    return ListView(
    padding: const EdgeInsets.only(bottom: 20),
    children: [
      const _HubHeader(title: 'کتابخانه فیلم', subtitle: 'آثار منتخب با معرفی، ژانر و یادداشت داستانی'),
      const _FeatureBanner(title: 'امشب چی ببینیم؟', subtitle: 'فیلم‌ها را بر اساس حال‌وهوا و ژانر کشف کن؛ بدون ادعای پخش غیرمجاز', icon: Icons.local_movies_rounded, tag: 'پیشنهاد تماشا'),
      const _HubNotice(text: 'این بخش کاتالوگ معرفی فیلم است و فایل ویدئویی ارائه نمی‌کند. افزودن یا پخش فیلم کامل نیازمند مجوز توزیع و نمایش است.'),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Wrap(spacing: 8, runSpacing: 8, children: genres.map((genre) => ChoiceChip(label: Text(genre), selected: selectedGenre == genre, selectedColor: _purple, onSelected: (_) => setState(() => selectedGenre = genre))).toList())),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: TextField(controller: searchController, onChanged: (value) => setState(() => searchText = value), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'جست‌وجوی فیلم'))),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: FilterChip(label: const Text('فقط نشان‌شده‌ها'), selected: savedOnly, onSelected: (value) => setState(() => savedOnly = value))),
      if (visibleFilms.isEmpty) const _HubNotice(text: 'فیلمی با این فیلتر پیدا نشد.'),
      ...visibleFilms.map((film) => _CatalogCard(
        item: film,
        saved: saved.contains(film.id),
        onSave: () => _toggle(film.id),
        actionLabel: 'مشاهده معرفی',
        isFilm: true,
      )),
    ],
  );
  }
}

class _HubHeader extends StatelessWidget {
  final String title, subtitle;
  const _HubHeader({required this.title, required this.subtitle});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 4, height: 25, decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_gold, _purple]),
        )),
        const SizedBox(width: 10),
        Expanded(child: Text(title, style: const TextStyle(color: _gold, fontSize: 25, fontWeight: FontWeight.w900, height: 1.35, letterSpacing: -.25))),
      ]),
      const SizedBox(height: 8),
      Padding(padding: const EdgeInsetsDirectional.only(start: 14),
        child: Text(subtitle, style: const TextStyle(color: Colors.white70, height: 1.85, fontSize: 13))),
    ]),
  );
}

class _FeatureBanner extends StatelessWidget {
  final String title, subtitle, tag;
  final IconData icon;
  const _FeatureBanner({required this.title, required this.subtitle, required this.icon, required this.tag});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(
        begin: Alignment.topRight, end: Alignment.bottomLeft,
        colors: [Color(0xFF6840A4), Color(0xFF241B38), Color(0xFF171222)],
      ),
      border: Border.all(color: _gold.withValues(alpha: .45)),
      boxShadow: [BoxShadow(color: _purple.withValues(alpha: .18), blurRadius: 18, offset: const Offset(0, 7))],
    ),
    child: Row(children: [
      SizedBox(width: 66, height: 66, child: Stack(
        alignment: Alignment.center,
        children: [
          Container(width: 60, height: 60, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _gold.withValues(alpha: .32), width: 1.2))),
          Transform.rotate(angle: -.22, child: Container(width: 48, height: 56, decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [_gold.withValues(alpha: .3), _gold.withValues(alpha: .06)]),
            border: Border.all(color: _gold.withValues(alpha: .45)),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 12, offset: const Offset(3, 5))],
          ))),
          Icon(icon, color: const Color(0xFFFFE4A3), size: 30),
          Positioned(right: 1, top: 3, child: Icon(Icons.auto_awesome_rounded, color: _gold.withValues(alpha: .8), size: 14)),
        ],
      )),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tag, style: const TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.bold)),
        const SizedBox(height: 5),
        Text(title, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 5),
        Text(subtitle, style: const TextStyle(color: Colors.white70, height: 1.5, fontSize: 12)),
      ])),
    ]),
  );
}

class _HubNotice extends StatelessWidget {
  final String text;
  const _HubNotice({required this.text});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: _purple.withValues(alpha: .45))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.info_outline, color: _gold),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: const TextStyle(color: Colors.white70, height: 1.6, fontSize: 12))),
    ]),
  );
}

class _CatalogArtwork extends StatelessWidget {
  final _CatalogItem item;
  final bool isFilm;
  const _CatalogArtwork({required this.item, required this.isFilm});

  @override
  Widget build(BuildContext context) {
    final colors = isFilm
        ? const [Color(0xFF5B3A88), Color(0xFF171A35), Color(0xFF10101D)]
        : const [Color(0xFFB98745), Color(0xFF65402D), Color(0xFF2A1B25)];
    final icon = isFilm ? Icons.local_movies_rounded : Icons.auto_stories_rounded;
    return SizedBox(
      width: isFilm ? 108 : 76,
      height: isFilm ? 76 : 104,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: 7, top: 5, bottom: 1, left: 1,
            child: Transform.rotate(
              angle: isFilm ? .035 : .075,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: colors.last,
                  boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 12, offset: Offset(3, 6))],
                ),
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: colors),
              border: Border.all(color: _gold.withValues(alpha: .7), width: 1.1),
              boxShadow: [BoxShadow(color: colors.first.withValues(alpha: .28), blurRadius: 13, offset: const Offset(0, 5))],
            ),
            child: Stack(
              children: [
                Positioned(right: -13, top: -17, child: Container(width: 62, height: 62, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _gold.withValues(alpha: .18), width: 8)))),
                Positioned(left: 8, bottom: 8, child: Icon(icon, color: _gold.withValues(alpha: .17), size: isFilm ? 46 : 38)),
                Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, color: const Color(0xFFFFE4A3), size: isFilm ? 29 : 27),
                  const SizedBox(height: 5),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: isFilm ? 9 : 8, fontWeight: FontWeight.w800, height: 1.2)),
                  ),
                ])),
                Positioned(right: 0, top: 0, bottom: 0, child: Container(width: 3, decoration: BoxDecoration(color: _gold.withValues(alpha: .45), borderRadius: const BorderRadiusDirectional.only(topStart: Radius.circular(10), bottomStart: Radius.circular(10))))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogCard extends StatelessWidget {
  final _CatalogItem item;
  final bool saved;
  final VoidCallback onSave;
  final String actionLabel;
  final bool isFilm;
  const _CatalogCard({required this.item, required this.saved, required this.onSave, required this.actionLabel, this.isFilm = false});
  void _showDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _ink,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .76,
        minChildSize: .5,
        maxChildSize: .94,
        builder: (context, scrollController) => SafeArea(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(9)))),
              const SizedBox(height: 18),
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                _CatalogArtwork(item: item, isFilm: isFilm),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(isFilm ? 'پرونده سینمایی' : 'پرونده کتاب', style: const TextStyle(color: _gold, fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 7),
                  Text(item.title, style: const TextStyle(color: _gold, fontSize: 21, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text(item.subtitle, style: const TextStyle(color: Colors.white60, height: 1.5)),
                ])),
              ]),
              const SizedBox(height: 20),
              Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: _gold.withValues(alpha: .2))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('درباره اثر', style: TextStyle(color: _gold, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(item.description, style: const TextStyle(height: 1.9)),
                ]),
              ),
              const SizedBox(height: 14),
              Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF332746), Color(0xFF211A32)]), borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Icon(isFilm ? Icons.movie_filter_rounded : Icons.auto_stories_rounded, color: _gold, size: 19), const SizedBox(width: 8), const Text('یادداشت اختصاصی گپینو', style: TextStyle(color: _gold, fontWeight: FontWeight.bold))]),
                  const SizedBox(height: 10),
                  Text(item.preview, style: const TextStyle(height: 2)),
                ]),
              ),
              const SizedBox(height: 18),
              SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('بازگشت به کتابخانه'))),
            ],
          ),
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFF302344), Color(0xFF191323)], begin: Alignment.topRight, end: Alignment.bottomLeft),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _gold.withValues(alpha: .28)),
      boxShadow: [
        BoxShadow(color: Colors.black.withValues(alpha: .24), blurRadius: 20, offset: const Offset(0, 9)),
        BoxShadow(color: _purple.withValues(alpha: .07), blurRadius: 18, offset: const Offset(0, 0)),
      ],
    ),
    child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _CatalogArtwork(item: item, isFilm: isFilm),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, height: 1.4, color: _gold)),
          const SizedBox(height: 5),
          Text(item.subtitle, style: const TextStyle(color: Colors.white60, fontSize: 12)),
        ])),
      ]),
      const SizedBox(height: 11),
      Text(item.description, style: const TextStyle(height: 1.9, fontSize: 13, color: Color(0xFFE4DEEC))),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: OutlinedButton.icon(onPressed: () => _showDetails(context), icon: const Icon(Icons.menu_book), label: Text(actionLabel))),
        IconButton(onPressed: onSave, tooltip: saved ? 'حذف از نشان‌شده‌ها' : 'ذخیره آفلاین', icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: _gold)),
      ]),
    ])),
  );
}
