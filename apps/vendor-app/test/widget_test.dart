import 'package:flutter_test/flutter_test.dart';
import 'package:goochop_vendor_app/main.dart';

void main() {
  testWidgets('app starts on the login screen', (tester) async {
    await tester.pumpWidget(const GooChopVendorApp());

    expect(find.text('Login (placeholder)'), findsOneWidget);
  });
}
