import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:gapino/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Gapino launches on Android without exposing account data', (tester) async {
    await tester.pumpWidget(const GapinoApp());
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('پیکربندی اتصال امن گپینو کامل نیست'), findsOneWidget);
    expect(find.text('Majid Naraghizadeh'), findsNothing);
  });
}
