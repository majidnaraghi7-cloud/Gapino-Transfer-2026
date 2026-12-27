import 'package:flutter_test/flutter_test.dart';
import 'package:gapino/main.dart';

void main() {
  testWidgets(
    'Gapino requires Supabase configuration before showing account features',
    (WidgetTester tester) async {
      await tester.pumpWidget(const GapinoApp());
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(GapinoApp), findsOneWidget);
      expect(
        find.text('پیکربندی اتصال امن گپینو کامل نیست'),
        findsOneWidget,
      );
      expect(
        find.text('نسخه انتشار باید با نشانی پروژه و کلید عمومی Supabase در زمان ساخت پیکربندی شود.'),
        findsOneWidget,
      );
    },
  );
}


void questionBankTests() {
  test('Knowledge question bank contains exactly 500 entries', () {
    expect(QuestionBank.all, hasLength(500));
  });
}
