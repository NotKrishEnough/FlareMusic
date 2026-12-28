import 'package:flutter_test/flutter_test.dart';
import 'package:flare_flutter/main.dart';

void main() {
  testWidgets('Flare home screen renders current library UI', (tester) async {
    await tester.pumpWidget(const FlareApp());
    await tester.pump();
    expect(find.text('FLARE MUSIC'), findsOneWidget);
    expect(find.text('Your sound.'), findsOneWidget);
    expect(find.text('Search music'), findsOneWidget);
    expect(find.text('Your library'), findsOneWidget);
  });
}
