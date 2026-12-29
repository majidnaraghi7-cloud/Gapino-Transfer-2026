import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gapino/main.dart';

void main() {
  testWidgets('Gapino app loads its six main navigation sections', (WidgetTester tester) async {
    await tester.pumpWidget(const GapinoApp());
    // Gapino contains intentionally looping ambient light animations.
    // Pump a finite frame so the test does not wait for perpetual tickers.
    await tester.pump(const Duration(milliseconds: 500));

    final navigation = find.byType(NavigationBar);
    expect(find.byType(GapinoApp), findsOneWidget);
    expect(navigation, findsOneWidget);

    final homeTheme = Theme.of(tester.element(find.byType(HomePage)));
    expect(homeTheme.inputDecorationTheme.filled, isTrue);
    expect(homeTheme.cardTheme.shape, isNotNull);
    // Page accents are supplied by the active destination theme.

    for (final label in const [
      'خانه',
      'بازی‌ها',
      'گلد و جوایز',
      'پروفایل',
      'تنظیمات',
      'تم‌ها',
    ]) {
      expect(
        find.descendant(of: navigation, matching: find.text(label)),
        findsOneWidget,
        reason: 'Expected the navigation bar to contain "$label".',
      );
    }
  });
}
