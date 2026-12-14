import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/main.dart';

void main() {
  testWidgets('StyleKart app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const StyleKartApp());

    expect(find.text('STYLEKART'), findsOneWidget);
  });
}