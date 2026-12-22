import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/main.dart';
import 'package:gapino/content_hub.dart';
import 'package:gapino/games/mystery_case.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Gapino app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const GapinoApp());
    await tester.pumpAndSettle();

    expect(find.byType(GapinoApp), findsOneWidget);
    expect(find.text('GAPINO'), findsWidgets);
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
  testWidgets('Redesigned game hub shows all six playable game entries', (WidgetTester tester) async {
    await tester.view.setPhysicalSize(const Size(430, 900));
    await tester.view.setDevicePixelRatio(1);
    await tester.pumpWidget(const GapinoApp());
    await tester.pumpAndSettle();

    await tester.tap(find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('بازی‌ها'),
    ));
    await tester.pumpAndSettle();

    expect(find.text('میدان رقابت'), findsOneWidget);
    expect(find.text('مسابقه سرعت'), findsOneWidget);
    expect(find.text('پرونده مرموز'), findsOneWidget);
    expect(find.text('تعقیب بی‌پایان'), findsNothing);
    expect(find.text('سقوط آزاد'), findsNothing);
    expect(find.text('پنالتی و ضربه آزاد'), findsNothing);
    expect(find.text('نبرد پهپادی'), findsNothing);
    expect(find.text('موتورسوار تعقیبی'), findsNothing);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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
