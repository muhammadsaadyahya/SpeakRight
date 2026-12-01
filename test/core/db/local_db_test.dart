import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/core/db/local_db.dart';
import 'package:speakright/core/db/session_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit(); // runs SQLite on the laptop, no phone needed (TRD O9)

  late Database db;
  setUp(() async {
    db = await LocalDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
  });
  tearDown(() async => db.close());

  test('a fresh install creates all v1 + v2 tables', () async {
    final rows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'");
    expect(rows.map((r) => r['name']).toSet(),
        {'sessions', 'turns', 'retries', 'settings', 'topic_attempts'});
  });

  test('sync columns exist and default to local / not synced', () async {
    await db.insert('sessions', {
      'id': 's1', 'created_at': 1, 'updated_at': 1, 'role': 'backend',
      'level': 'junior', 'length_min': 5, 'status': 'in_progress',
    });
    final s = (await db.query('sessions')).single;
    expect(s['user_id'], isNull);
    expect(s['synced'], 0);
  });

  test('deleting a session cascades to its turns and retries', () async {
    await db.insert('sessions', {
      'id': 's1', 'created_at': 1, 'updated_at': 1, 'role': 'backend',
      'level': 'junior', 'length_min': 5, 'status': 'completed',
    });
    await db.insert('turns', {
      'id': 't1', 'session_id': 's1', 'created_at': 1, 'updated_at': 1,
      'idx': 0, 'kind': 'main', 'question_text': 'Q?',
    });
    await db.insert('retries',
        {'id': 'r1', 'turn_id': 't1', 'created_at': 1, 'updated_at': 1});
    await db.delete('sessions', where: 'id = ?', whereArgs: ['s1']);
    expect(await db.query('turns'), isEmpty);
    expect(await db.query('retries'), isEmpty);
  });

  test('recentForRole returns past topics and main questions for that role only', () async {
    final repo = SessionRepository(db);
    final a = await repo.createSession(role: 'backend', level: 'junior', lengthMin: 5,
        engineState: {'topics_used': ['caching', 'auth'], 'prompt_version': 'v'});
    await repo.saveTurn(id: 't1', sessionId: a, idx: 0, kind: 'main', questionText: 'Where would you cache?');
    await repo.saveTurn(id: 't2', sessionId: a, idx: 1, kind: 'follow_up', questionText: 'Why there?');
    final b = await repo.createSession(role: 'frontend', level: 'junior', lengthMin: 5,
        engineState: {'topics_used': ['hooks'], 'prompt_version': 'v'});
    await repo.saveTurn(id: 't3', sessionId: b, idx: 0, kind: 'main', questionText: 'What is a hook?');

    final r = await repo.recentForRole('backend');
    expect(r.topics, ['caching', 'auth']);
    expect(r.questions, ['Where would you cache?']); // follow-ups and other roles excluded
  });

  test('foreign keys are enforced', () async {
    expect(
      () => db.insert('turns', {
        'id': 't9', 'session_id': 'missing', 'created_at': 1, 'updated_at': 1,
        'idx': 0, 'kind': 'main', 'question_text': 'Q?',
      }),
      throwsA(isA<DatabaseException>()),
    );
  });
}
