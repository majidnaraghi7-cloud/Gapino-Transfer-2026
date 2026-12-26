import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/main.dart';

void main() {
  testWidgets('Gapino app loads its six main navigation sections', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const GapinoApp(requireAuthentication: false));
    await tester.pumpAndSettle();

    final navigation = find.byType(NavigationBar);
    expect(find.byType(GapinoApp), findsOneWidget);
    expect(navigation, findsOneWidget);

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
