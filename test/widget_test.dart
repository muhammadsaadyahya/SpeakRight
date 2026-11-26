import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/main.dart';

void main() {
  testWidgets('app starts on the home screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SpeakRightApp()));
    expect(find.text('SpeakRight'), findsOneWidget);
    // Tests run in debug mode, so the dev entry is visible here.
    expect(find.text('Mic Lab (dev)'), findsOneWidget);
  });
}
