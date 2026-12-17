import 'package:flutter_test/flutter_test.dart';
import 'package:gapino/main.dart';

void main() {
  testWidgets('Gapino app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const GapinoApp());

    expect(find.byType(GapinoApp), findsOneWidget);
    expect(find.text('GAPINO'), findsWidgets);
  });
}
