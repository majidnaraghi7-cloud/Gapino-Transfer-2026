import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/main.dart';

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

  testWidgets('Film library opens and exposes genre filters', (WidgetTester tester) async {
    await tester.pumpWidget(const GapinoApp());
    await tester.pumpAndSettle();

    final filmEntry = find.text('کتابخانه فیلم').first;
    await tester.ensureVisible(filmEntry);
    await tester.tap(filmEntry);
    await tester.pumpAndSettle();

    expect(find.text('آثار منتخب با معرفی، ژانر و یادداشت داستانی'), findsOneWidget);
    expect(find.text('علمی‌تخیلی'), findsOneWidget);
    expect(find.text('فقط نشان‌شده‌ها'), findsOneWidget);
  });

  testWidgets('Weekly book library opens with offline preview notice', (WidgetTester tester) async {
    await tester.pumpWidget(const GapinoApp());
    await tester.pumpAndSettle();

    final bookEntry = find.text('کتابخانه هفتگی');
    await tester.ensureVisible(bookEntry);
    await tester.tap(bookEntry);
    await tester.pumpAndSettle();

    expect(find.text('هر هفته سه پیشنهاد تازه؛ همراه با معرفی و پیش‌نمایش آفلاین'), findsOneWidget);
    expect(find.text('فقط نشان‌شده‌ها'), findsOneWidget);
  });
}
