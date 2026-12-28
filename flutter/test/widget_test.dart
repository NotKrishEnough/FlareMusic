import 'package:flutter_test/flutter_test.dart';
import 'package:flare_flutter/main.dart';

void main() {
  testWidgets('premium home screen renders', (tester) async {
    await tester.pumpWidget(const FlareApp());
    expect(find.text('Listen now.'), findsOneWidget);
    expect(find.text('Your Library'), findsNothing);
  });
}
