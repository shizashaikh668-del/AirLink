import 'package:flutter_test/flutter_test.dart';
import 'package:airlink/main.dart';

void main() {
  testWidgets('AirLink app boots cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(const AirLinkApp());
    expect(find.byType(AirLinkApp), findsOneWidget);
  });
}