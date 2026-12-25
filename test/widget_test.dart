import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gapino/main.dart';

void main() {
  testWidgets('Gapino app loads its six main navigation sections', (WidgetTester tester) async {
    await tester.pumpWidget(const GapinoApp());
    await tester.pumpAndSettle();
    expect(find.byType(GapinoApp), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('خانه'), findsOneWidget);
    expect(find.text('بازی‌ها'), findsOneWidget);
    expect(find.text('گلد و جوایز'), findsOneWidget);
    expect(find.text('پروفایل'), findsOneWidget);
    expect(find.text('تنظیمات'), findsOneWidget);
    expect(find.text('تم‌ها'), findsOneWidget);
  });
}
