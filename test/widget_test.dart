import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/main.dart';

void main() {
  testWidgets('app starts on the home screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SpeakRightApp()));
    expect(find.text('Ready to practise?'), findsOneWidget);
    expect(find.text('Start interview'), findsOneWidget);
    for (final tab in ['Home', 'Learn', 'History', 'Settings']) {
      expect(find.text(tab), findsWidgets); // Material 3 bottom bar
    }
    // Tests run in debug mode, so the dev entry is visible here.
    await tester.scrollUntilVisible(find.text('Mic Lab (dev)'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Mic Lab (dev)'), findsOneWidget);
  });
}
