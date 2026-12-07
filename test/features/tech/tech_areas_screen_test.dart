import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/app/theme.dart';
import 'package:speakright/features/tech/tech_repository.dart';
import 'package:speakright/features/tech/tech_screens.dart';

class _NoAttempts implements TechRepository {
  @override
  Future<Map<String, TopicMastery>> areaMastery(String areaId) async => {};
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _area(String id, String title) => {
      'id': id,
      'title': title,
      'description': 'About $title',
      'modules': [
        {'id': 'm1', 'title': 'Module 1', 'ai_specific': false, 'topics': <Map<String, dynamic>>[]},
      ],
    };

Future<void> _open(WidgetTester tester, List<Map<String, dynamic>> areas) async {
  tester.view.physicalSize = const Size(1080, 4000);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      techAreasProvider.overrideWith((ref) async => areas),
      techRepositoryProvider.overrideWith((ref) async => _NoAttempts()),
    ],
    child: MaterialApp(theme: buildTheme(Brightness.light), home: const TechAreasScreen()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('every area the backend has is shown, none is "Coming soon"', (tester) async {
    await _open(tester, [for (final (id, title, _) in techAreaPlan) _area(id, title)]);
    expect(tester.takeException(), isNull);
    for (final (_, title, _) in techAreaPlan) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('Coming soon'), findsNothing);
  });

  testWidgets('areas missing on the backend, or unknown to the app, do not crash the screen', (tester) async {
    await _open(tester, [_area('db', 'Databases'), _area('something_else', 'Something else')]);
    expect(tester.takeException(), isNull);
    expect(find.text('Databases'), findsOneWidget);
    expect(find.text('Coming soon'), findsNWidgets(techAreaPlan.length - 1));
  });
}
