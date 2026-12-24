import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/main.dart';
import 'package:gapino/api_service.dart';
import 'package:gapino/content_hub.dart';
import 'package:gapino/entertainment_page.dart';
import 'package:gapino/chat_hub.dart';
import 'package:gapino/revenue_hub.dart';
import 'package:gapino/advertising_hub.dart';
import 'package:gapino/gold_hub.dart';
import 'package:gapino/board_games_hub.dart';
import 'package:gapino/presentation/gapino_hub.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Gapino app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const GapinoApp());
    await tester.pumpAndSettle();

    expect(find.byType(GapinoApp), findsOneWidget);
    expect(find.text('GAPINO'), findsWidgets);
    expect(find.text('گفتگو'), findsOneWidget);
    expect(find.text('آگهی‌ها'), findsOneWidget);
    expect(find.text('گفتگوها'), findsOneWidget);
  });

  testWidgets('Discover prioritizes the daily challenge and two approved games', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: DiscoverHubPage())));
    await tester.pumpAndSettle();

    expect(find.text('چالش روزانه'), findsWidgets);
    expect(find.text('بازی‌ها'), findsOneWidget);
    expect(find.text('دانستنی‌ها'), findsOneWidget);
    expect(find.text('کتابخانه'), findsNothing);
    expect(find.text('دنیای فیلم'), findsNothing);
    expect(find.text('دیوان حافظ'), findsNothing);

    await tester.tap(find.text('بازی‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('دنیای بازی‌های گپینو'), findsOneWidget);
    expect(find.text('مسابقه سرعت'), findsOneWidget);
    expect(find.text('پرونده مرموز'), findsOneWidget);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('Daily challenge presents five questions and honest local-score notice', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: DailyChallengePage())));
    await tester.pumpAndSettle();

    expect(find.text('چالش روزانه'), findsWidgets);
    expect(find.text('پرسش 1 از ۵'), findsOneWidget);
    expect(find.textContaining('هر پاسخ درست ۲۰ امتیاز دارد'), findsOneWidget);
  });

  testWidgets('Daily challenge accepts only one answer per question', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: DailyChallengePage()),
    ));
    await tester.pumpAndSettle();

    final options = find.byType(PremiumCard);
    expect(options, findsAtLeastNWidgets(4));
    await tester.tap(options.at(2));
    await tester.pumpAndSettle();
    final scoreAfterFirstAnswer = tester.widget<Text>(
      find.textContaining('امتیاز:'),
    ).data;

    await tester.tap(options.at(3));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.textContaining('امتیاز:')).data,
        scoreAfterFirstAnswer);
    expect(find.text('پرسش 1 از ۵'), findsOneWidget);
  });

  testWidgets('Daily challenge restores a completed same-day result', (WidgetTester tester) async {
    final now = DateTime.now();
    final dayKey = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    SharedPreferences.setMockInitialValues({
      'gapino_challenge_day': dayKey,
      'gapino_challenge_score': 80,
      'gapino_challenge_streak': 3,
    });
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: DailyChallengePage()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('چالش امروز کامل شد'), findsOneWidget);
    expect(find.text('80 از ۱۰۰ امتیاز'), findsOneWidget);
    expect(find.text('روزهای پیاپی شرکت: 3'), findsOneWidget);
  });

  testWidgets('Profile exposes a clear sign-in entry when no account is connected', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: ProfilePage()));
    await tester.pumpAndSettle();

    expect(find.text('حساب کاربری گپینو'), findsOneWidget);
    expect(find.text('ورود'), findsOneWidget);
  });

  testWidgets('Profile rejects insecure avatar URLs before making an API request', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'gapino_token': 'test-token',
      'gapino_user': '{"id":"profile-test","display_name":"کاربر آزمون","phone":"09120000000","bio":"معرفی کوتاه"}',
    });
    await ApiService.instance.logout();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gapino_token', 'test-token');
    await prefs.setString('gapino_user',
        '{"id":"profile-test","display_name":"کاربر آزمون","phone":"09120000000","bio":"معرفی کوتاه"}');

    await tester.pumpWidget(const MaterialApp(home: ProfilePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ویرایش پروفایل'));
    await tester.pumpAndSettle();

    expect(find.text('ویرایش پروفایل'), findsOneWidget);
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(3));
    await tester.enterText(fields.at(2), 'http://example.com/avatar.png');
    await tester.tap(find.text('ذخیره تغییرات'));
    await tester.pumpAndSettle();

    expect(find.text('نام، توضیحات یا نشانی تصویر معتبر نیست.'), findsOneWidget);
    expect(find.text('ویرایش پروفایل'), findsNothing);
    expect(ApiService.instance.currentUser?['display_name'], 'کاربر آزمون');
    await ApiService.instance.logout();
  });

  testWidgets('Gold hub keeps wallet and subscription under one destination', (WidgetTester tester) async {
    // ApiService is a process-wide singleton; reset its in-memory auth state as
    // well as mocked preferences so this test is independent of prior tests.
    await ApiService.instance.logout();
    await tester.pumpWidget(const MaterialApp(home: GoldHubPage()));
    await tester.pumpAndSettle();

    expect(find.text('اشتراک Gold'), findsOneWidget);
    expect(find.text('کیف پول و تراکنش‌ها'), findsOneWidget);
    expect(find.text('ورود به حساب لازم است'), findsOneWidget);
  });

  testWidgets('Advertising drafts reload into the newly active account', (WidgetTester tester) async {
    // Seed account-scoped drafts before the preferences singleton is first
    // accessed. This avoids order-dependent mock initialization across tests.
    SharedPreferences.setMockInitialValues({
      'gapino_ad_drafts_account-a':
          '[{"title":"Draft A","description":"Private A"}]',
      'gapino_ad_drafts_account-b':
          '[{"title":"Draft B","description":"Private B"}]',
    });
    await ApiService.instance.logout();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('gapino_ad_drafts_account-a'), contains('Draft A'));
    ApiService.instance.currentUser = {'id': 'account-a'};
    await tester.pumpWidget(const MaterialApp(
      home: AdvertisingOfflineHub(reason: 'آزمون جداسازی حساب'),
    ));
    // Allow the asynchronous preferences read and its state update to finish
    // before checking the account-scoped draft list.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    // ListView builds children lazily; scroll the saved-drafts section into
    // the viewport before asserting that its account-scoped card exists.
    await tester.scrollUntilVisible(
      find.text('Draft A'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Draft A'), findsOneWidget);
    expect(find.text('Draft B'), findsNothing);

    ApiService.instance.currentUser = {'id': 'account-b'};
    // Rebuild the same route so its account-scope check runs after the switch.
    await tester.pumpWidget(const MaterialApp(
      home: AdvertisingOfflineHub(reason: 'آزمون جداسازی حساب'),
    ));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Draft B'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Draft B'), findsOneWidget);
    expect(find.text('Draft A'), findsNothing);

    ApiService.instance.currentUser = null;
  });

  testWidgets('Ads destination stays focused on ads and services, not duplicate Gold sales', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: RevenueHubPage()));
    await tester.pumpAndSettle();

    expect(find.text('مرکز تبلیغات گپینو'), findsOneWidget);
    expect(find.text('اشتراک Gold'), findsNothing);
    expect(find.text('کیف پول'), findsNothing);
  });

  testWidgets('Chat hub explains that server configuration is required', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: ChatHubPage()));
    await tester.pumpAndSettle();

    expect(find.text('اتصال پیام‌رسان آماده نیست'), findsOneWidget);
    expect(find.textContaining('نشانی امن سرور گپینو'), findsOneWidget);
  });

  testWidgets('Film library renders genre filters and saved filter', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Material(child: FilmsPage())));
    await tester.pumpAndSettle();

    expect(find.text('آثار منتخب با معرفی، ژانر و یادداشت داستانی'), findsOneWidget);
    expect(find.text('علمی‌تخیلی'), findsOneWidget);
    expect(find.text('فقط نشان‌شده‌ها'), findsOneWidget);
  });

  testWidgets('Weekly book library renders offline preview notice', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Material(child: BooksPage())));
    await tester.pumpAndSettle();

    expect(find.text('هر هفته سه پیشنهاد تازه؛ همراه با معرفی و پیش‌نمایش آفلاین'), findsOneWidget);
    expect(find.text('فقط نشان‌شده‌ها'), findsOneWidget);
    expect(find.textContaining('پیش‌نمایش‌های این بخش متن‌های تألیفی گپینو هستند'), findsOneWidget);
  });

  testWidgets('Game hub contains only Speed Race and Mystery Case', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const MaterialApp(home: BoardGamesHubPage()));
    await tester.pumpAndSettle();

    expect(find.text('دنیای بازی‌های گپینو'), findsOneWidget);
    expect(find.text('مسابقه سرعت'), findsOneWidget);
    expect(find.text('پرونده مرموز'), findsOneWidget);
    expect(find.text('منچ سلطنتی'), findsNothing);
    expect(find.text('شطرنج کلاسیک'), findsNothing);
    expect(find.text('حکم چهارنفره'), findsNothing);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('Entertainment hub keeps Hafez as the only fortune feature', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: EntertainmentHubPage()));
    await tester.pumpAndSettle();
    expect(find.text('دیوان حافظ'), findsWidgets);
    expect(find.textContaining('فقط دیوان حافظ باقی مانده است'), findsOneWidget);
    expect(find.text('فال روزانه'), findsNothing);
    expect(find.text('تاروت نمادین'), findsNothing);
  });
  testWidgets('Dashboard stacks discovery cards on narrow screens without overflow', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(300, 760);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: GapinoDashboard(
          onOpenChat: () {},
          onOpenGames: () {},
          onOpenChallenge: () {},
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // The dashboard is a lazy CustomScrollView; bring the discovery cards into
    // the viewport before asserting that their widgets are built.
    await tester.scrollUntilVisible(
      find.text('چالش روزانه'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('چالش روزانه'), findsOneWidget);
    expect(find.text('بازی‌ها'), findsOneWidget);
    expect(tester.takeException(), isNull);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

}
