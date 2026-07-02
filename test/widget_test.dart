import 'package:flutter_test/flutter_test.dart';
import 'package:wardrobe_app/main.dart';

void main() {
  testWidgets('App should build without error', (WidgetTester tester) async {
    await tester.pumpWidget(const WardrobeApp());
    expect(find.text('AI 衣柜管家'), findsOneWidget);
  });
}
