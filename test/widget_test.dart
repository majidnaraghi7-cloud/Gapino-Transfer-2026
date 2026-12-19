import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/main.dart';
import 'package:gapino/content_hub.dart';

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
}
