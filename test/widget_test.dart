import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/main.dart';
import 'package:gapino/content_hub.dart';
import 'package:gapino/entertainment_page.dart';
import 'package:gapino/games/mystery_case.dart';
import 'package:gapino/games/speed_race.dart';
import 'package:gapino/chat_hub.dart';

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
  testWidgets('Board game hall exposes the three requested tables', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const GapinoApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('کشف').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('بازی‌ها').first);
    await tester.pumpAndSettle();

    expect(find.text('باشگاه بازی‌های رومیزی'), findsOneWidget);
    expect(find.text('منچ سلطنتی'), findsOneWidget);
    expect(find.text('شطرنج کلاسیک'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -520));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('حکم چهارنفره'));
    expect(find.text('حکم چهارنفره'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('مسابقه سرعت'), findsOneWidget);
    expect(find.text('پرونده مرموز'), findsOneWidget);

    final chessCard = find.ancestor(
      of: find.text('شطرنج کلاسیک').first,
      matching: find.byType(InkWell),
    ).first;
    await tester.ensureVisible(chessCard);
    await tester.tap(chessCard);
    await tester.pumpAndSettle();
    expect(find.text('صفحه تمرینی دونفره؛ مهره و خانه مقصد را لمس کن.'), findsOneWidget);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('Speed race starts and exposes driving controls', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: HighwayRacingPage(onScore: (_) {})));
    await tester.pumpAndSettle();

    expect(find.text('مسابقه سرعت'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('startRaceButton')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('startRaceButton')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('نیترو'), findsWidgets);
    expect(find.text('دریفت'), findsOneWidget);
  });

  testWidgets('Entertainment hub keeps Hafez as the only fortune feature', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: EntertainmentHubPage()));
    await tester.pumpAndSettle();
    expect(find.text('دیوان حافظ'), findsWidgets);
    expect(find.textContaining('فقط دیوان حافظ باقی مانده است'), findsOneWidget);
    expect(find.text('فال روزانه'), findsNothing);
    expect(find.text('تاروت نمادین'), findsNothing);
  });

  testWidgets('Mystery case awards one game completion per round', (WidgetTester tester) async {
    var scoreCallbacks = 0;
    await tester.pumpWidget(MaterialApp(home: MysteryCasePage(onScore: (_) => scoreCallbacks++)));
    await tester.pumpAndSettle();

    for (var i = 0; i < 5; i++) {
      if (i > 0) {
        await tester.drag(find.byType(ListView), const Offset(0, 1200));
        await tester.pumpAndSettle();
      }
      if (find.text('نمایش سرنخ').evaluate().isNotEmpty) {
        await tester.ensureVisible(find.text('نمایش سرنخ'));
        await tester.tap(find.text('نمایش سرنخ'));
        await tester.pumpAndSettle();
      }
      await tester.drag(find.byType(ListView), const Offset(0, -1000));
      await tester.pumpAndSettle();
      final suspectIcon = find.byIcon(Icons.person_search).first;
      final suspectTap = find.ancestor(of: suspectIcon, matching: find.byType(InkWell)).first;
      await tester.tap(suspectTap);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();

      final nextLabel = i < 4 ? find.text('پرونده بعدی') : find.text('مشاهده نتیجه');
      await tester.ensureVisible(nextLabel);
      await tester.tap(nextLabel);
      await tester.pumpAndSettle();
    }
    expect(scoreCallbacks, 1);
  });

  testWidgets('Mystery case opens with a playable investigation round', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: MysteryCasePage(onScore: (_) {})));
    await tester.pumpAndSettle();

    expect(find.text('پرونده 1 از 5'), findsOneWidget);
    expect(find.text('نمایش سرنخ'), findsOneWidget);
    await tester.tap(find.text('نمایش سرنخ'));
    await tester.pumpAndSettle();
    expect(find.text('به نظر تو مظنون اصلی کیست؟'), findsOneWidget);
  });

}
