import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/core/db/local_db.dart';
import 'package:speakright/core/db/schema.dart';
import 'package:speakright/features/tech/tech_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  Map<String, dynamic> res(double score, String rating) => {'score': score, 'rating': rating, 'transcript': 't'};

  test('mastery uses the LATEST attempt per question', () async {
    final db = await LocalDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    final repo = TechRepository(db);
    Future<void> save(String t, String q, double s, String r) async {
      await repo.saveAttempt(areaId: 'sd', topicId: t, questionId: q, depth: 'fundamentals', result: res(s, r));
      await Future<void>.delayed(const Duration(milliseconds: 3)); // distinct created_at
    }

    await save('cache', 'q1', 0.2, 'weak');
    await save('cache', 'q2', 0.9, 'strong');
    await save('cache', 'q1', 1.0, 'strong'); // practised again: no longer weak
    await save('cdn', 'q1', 0.3, 'weak');

    final latest = await repo.latestForTopic('sd', 'cache');
    expect(latest['q1']!.rating, 'strong');
    expect(latest.length, 2);

    final area = await repo.areaMastery('sd');
    expect(area['cache']!.answered, 2);
    expect(area['cache']!.level, Mastery.strong); // avg 0.95
    expect(area['cache']!.weakCount, 0);
    expect(area['cdn']!.level, Mastery.weak);

    final weak = await repo.weakQuestions('sd');
    expect(weak, [(topicId: 'cdn', questionId: 'q1')]);
    expect((await repo.lastResult('sd', 'cache', 'q1'))!['score'], 1.0);
    expect(await repo.lastResult('sd', 'cache', 'q9'), isNull);
    await db.close();
  });

  test('upgrading a version-1 database keeps its data and adds topic_attempts', () async {
    final dir = await Directory.systemTemp.createTemp('db');
    final path = '${dir.path}/old.db';
    final v1 = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(version: 1, onCreate: (db, _) async {
      for (final sql in schemaV1) {
        await db.execute(sql);
      }
    }));
    await v1.insert('settings', {'key': 'k', 'value': 'kept'});
    await v1.close();

    final db = await LocalDb.open(factory: databaseFactoryFfi, path: path);
    expect(await db.getVersion(), schemaVersion);
    expect((await db.query('settings')).single['value'], 'kept');
    await TechRepository(db).saveAttempt(
        areaId: 'sd', topicId: 't', questionId: 'q1', depth: 'advanced', result: res(0.6, 'good'));
    expect((await db.query('topic_attempts')).length, 1);
    await db.close();
    await dir.delete(recursive: true);
  });
}
