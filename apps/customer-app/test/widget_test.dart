import 'package:flutter_test/flutter_test.dart';
import 'package:goochop_customer_app/main.dart';

void main() {
  testWidgets('app starts on the onboarding screen', (tester) async {
    await tester.pumpWidget(const GooChopCustomerApp());

    expect(find.text('Onboarding (placeholder)'), findsOneWidget);
  });
}
