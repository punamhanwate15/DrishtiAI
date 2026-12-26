
import 'package:flutter_test/flutter_test.dart';
import 'package:coinsense_ai/main.dart';

void main() {
  testWidgets('Drishti AI app loads successfully',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DrishtiAI());

    expect(find.text('DRISHTI AI'), findsOneWidget);
    expect(find.text('Explore Features'), findsOneWidget);
  });
}
