import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/main.dart';
import 'package:gapino/content_hub.dart';
import 'package:gapino/entertainment_page.dart';
import 'package:gapino/chat_hub.dart';
import 'package:gapino/revenue_hub.dart';
import 'package:gapino/gold_hub.dart';
import 'package:gapino/board_games_hub.dart';
import 'package:gapino/game_stages_page.dart';
import 'package:gapino/game_branding.dart';
import 'package:gapino/presentation/gapino_hub.dart';
import 'package:gapino/advertising_hub.dart';
import 'package:gapino/api_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });


  test('GameScore tracks the best individual game, not cumulative points', () async {
    await GameScore.initialize(null);
    GameScore.total = 0;
    GameScore.best = 0;
    GameScore.played = 0;
    GameScore.add(40);
    GameScore.add(15);
    expect(GameScore.total, 55);
    expect(GameScore.best, 40);
    expect(GameScore.played, 2);
    addTearDown(() {
      GameScore.total = 0;
      GameScore.best = 0;
      GameScore.played = 0;
    });
  });

  test('daily challenge storage keys are isolated by account', () {
    final accountA = dailyChallengeProgressPrefix('account-a');
    final accountB = dailyChallengeProgressPrefix('account-b');
    final guest = dailyChallengeProgressPrefix(null);

    expect(accountA, isNot(accountB));
    expect(accountA, isNot(guest));
    expect(accountB, isNot(guest));
  });

  test('previous challenge day uses calendar arithmetic across month boundaries', () {
    expect(previousCalendarDay(DateTime(2026, 1, 1)), DateTime(2025, 12, 31));
    expect(previousCalendarDay(DateTime(2026, 3, 1)), DateTime(2026, 2, 28));
  });

  testWidgets('Gapino app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const GapinoApp());
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.byType(GapinoApp), findsOneWidget);
    expect(find.text('GAPINO'), findsWidgets);
    expect(find.text('گفتگو'), findsOneWidget);
    expect(find.text('آگهی‌ها'), findsOneWidget);
    expect(find.text('گفتگوها'), findsOneWidget);
    expect(find.text('در لحظه زندگی کن'), findsWidgets);
    expect(find.text('LIVE IN THE MOMENT'), findsWidgets);
  });

  testWidgets('Navigation drawer opens on RTL edge and routes to existing destinations', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const GapinoApp());
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    // Complete the RTL edge swipe so the drawer reaches its final open position.
    await tester.dragFrom(const Offset(429, 420), const Offset(-420, 0));
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.text('دسترسی سریع'), findsOneWidget);
    expect(find.text('حساب من'), findsWidgets);

    // Verify the drawer while it is still open; after selecting a route
    // the drawer animates off-screen and its closed position is not a valid
    // measure of the RTL opening edge.
    final drawerFinder = find.byType(Drawer);
    final drawerRect = tester.getRect(drawerFinder);
    // Use the Scaffold that actually owns this Drawer; the first Scaffold in
    // the widget tree can belong to a nested destination and have a different
    // width from the root navigation shell.
    final ownerScaffold = find.ancestor(
      of: drawerFinder,
      matching: find.byType(Scaffold),
    ).first;
    final scaffoldRect = tester.getRect(ownerScaffold);
    expect(drawerRect.right, closeTo(scaffoldRect.right, 1));
    expect(drawerRect.left, greaterThanOrEqualTo(scaffoldRect.left));

    await tester.tap(find.descendant(of: find.byType(Drawer), matching: find.text('کشف')));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('دنیای کشف گپینو'), findsOneWidget);
    expect(tester.takeException(), isNull);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('Main navigation remains usable on compact and standard phone widths', (WidgetTester tester) async {
    for (final width in [300.0, 360.0, 430.0]) {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const GapinoApp());
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.byIcon(Icons.grid_view_rounded), findsWidgets);
      expect(find.byIcon(Icons.forum_rounded), findsWidgets);
      expect(find.byIcon(Icons.explore_rounded), findsWidgets);
      expect(find.byIcon(Icons.campaign_rounded), findsWidgets);
      expect(find.byIcon(Icons.person_rounded), findsWidgets);
      expect(tester.takeException(), isNull);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('Discover prioritizes the daily challenge and two approved games', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: DiscoverHubPage(initialIndex: 1)),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.text('چالش روزانه'), findsWidgets);
    expect(find.text('بازی‌ها'), findsOneWidget);
    expect(find.text('دانستنی‌ها'), findsOneWidget);
    expect(find.text('کتابخانه'), findsNothing);
    expect(find.text('دنیای فیلم'), findsNothing);
    expect(find.text('دیوان حافظ'), findsNothing);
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
    SharedPreferences.setMockInitialValues({});
    await ApiService.instance.restore();
    final guestPrefix = dailyChallengeProgressPrefix(null);
    SharedPreferences.setMockInitialValues({
      '${guestPrefix}_day': dayKey,
      '${guestPrefix}_score': 80,
      '${guestPrefix}_streak': 3,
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
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.text('حساب کاربری گپینو'), findsOneWidget);
    expect(find.text('ورود'), findsOneWidget);
  });

  testWidgets('Gold hub keeps wallet and subscription under one destination', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: GoldHubPage()));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.text('اشتراک Gold'), findsOneWidget);
    expect(find.text('کیف پول و تراکنش‌ها'), findsOneWidget);
    expect(find.text('ورود به حساب لازم است'), findsNothing);
  });

  testWidgets('Ads destination stays focused on ads and services, not duplicate Gold sales', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: RevenueHubPage()));
    await tester.pump(const Duration(milliseconds: 600));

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
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.text('دنیای بازی‌های گپینو'), findsOneWidget);
    expect(find.text('مسابقه سرعت'), findsOneWidget);
    expect(find.text('پرونده مرموز'), findsOneWidget);
    expect(find.text('گپینو گلد • بسته‌ها و کیف پول'), findsOneWidget);
    expect(find.text('منچ سلطنتی'), findsNothing);
    expect(find.text('شطرنج کلاسیک'), findsNothing);
    expect(find.text('حکم چهارنفره'), findsNothing);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });


  testWidgets('Guest can open the free first stage without signing in', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await ApiService.instance.restore();
    int? openedStage;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                openedStage = await Navigator.of(context).push<int>(
                  MaterialPageRoute(
                    builder: (_) => const GameStagesPage(
                      gameCode: 'speed_race',
                      gameTitle: 'مسابقه سرعت',
                    ),
                  ),
                );
              },
              child: const Text('آزمایش بازی'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('آزمایش بازی'));
    await tester.pumpAndSettle();
    expect(find.text('مسیر آغازین رایگان'), findsOneWidget);
    expect(find.text('رایگان • حالت مهمان'), findsOneWidget);
    expect(find.text('Majid Naraghizadeh'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pumpAndSettle();
    expect(openedStage, 1);
  });

  testWidgets('Game creator credit renders as a reusable branded footer', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: GameBrandFooter()),
    ));
    expect(find.text('Majid Naraghizadeh'), findsOneWidget);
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
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    final dashboardScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('چالش روزانه'),
      260,
      scrollable: dashboardScroll,
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('چالش روزانه'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('بازی‌ها'),
      180,
      scrollable: dashboardScroll,
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('بازی‌ها'), findsOneWidget);
    expect(tester.takeException(), isNull);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  // Regression: the ad draft must remain bound to the account that opened it, even after an account switch.
  testWidgets('Ad draft remains owned by the account that opened the draft form', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({
      'gapino_token': 'account-a-token',
      'gapino_user': '{"id":"account-a","display_name":"Account A"}',
    });
    await ApiService.instance.restore();

    await tester.pumpWidget(const MaterialApp(
      home: AdvertisingOfflineHub(reason: 'آزمون جداسازی حساب'),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    final newAdButton = find.text('ثبت آگهی جدید');
    await tester.ensureVisible(newAdButton);
    await tester.pump();
    await tester.tap(newAdButton);
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(find.byType(TextField).at(0), 'آگهی حساب الف');
    await tester.enterText(find.byType(TextField).at(1), 'شرح پیش‌نویس حساب الف');

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gapino_token', 'account-b-token');
    await prefs.setString(
      'gapino_user',
      '{"id":"account-b","display_name":"Account B"}',
    );
    await ApiService.instance.restore();

    // The scroll-controlled modal owns a nested scrollable. Scroll that
    // modal until its submit action is actually inside the viewport.
    final saveDraftButton = find.text('ذخیره پیش‌نویس');
    // ensureVisible walks the actual ancestor scrollables of the modal
    // action. Selecting the last Scrollable globally can target an unrelated
    // route and leave the bottom-sheet button outside the test viewport.
    await tester.ensureVisible(saveDraftButton);
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.getRect(saveDraftButton).overlaps(Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio), isTrue);
    await tester.tap(saveDraftButton);
    // GapinoAtmosphere includes a repeating visual animation, so
    // pumpAndSettle() can wait forever even after the modal has closed.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();

    final accountADrafts = jsonDecode(prefs.getString('gapino_ad_drafts_account-a')!) as List;
    expect(accountADrafts, hasLength(1));
    expect(accountADrafts.single['title'], 'آگهی حساب الف');
    expect(prefs.getString('gapino_ad_drafts_account-b'), isNull);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}
