import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/core/db/local_db.dart';
import 'package:speakright/core/db/session_repository.dart';
import 'package:speakright/core/settings/app_settings.dart';
import 'package:speakright/core/storage/recording_cleaner.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const day = Duration.millisecondsPerDay;

void main() {
  sqfliteFfiInit();

  late Directory docs;
  late Database db;
  late SessionRepository repo;
  var now = 100 * day;

  setUp(() async {
    now = 100 * day;
    docs = await Directory.systemTemp.createTemp('rc');
    db = await LocalDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    repo = SessionRepository(db, now: () => now);
  });

  tearDown(() async {
    await db.close();
    await docs.delete(recursive: true);
  });

  /// A session with one answer recorded [ageDays] days ago, plus one retry of it.
  Future<String> session(int ageDays) async {
    final t = now - ageDays * day;
    final sid = await repo.createSession(role: 'backend', level: 'junior', lengthMin: 5, engineState: {});
    final rel = 'recordings/$sid/a$ageDays.wav';
    File('${docs.path}/$rel')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    await db.insert('turns', {'id': 't$ageDays', 'session_id': sid, 'created_at': t, 'updated_at': t,
      'idx': 0, 'kind': 'main', 'question_text': 'Q?', 'audio_path': rel, 'transcript_text': 'my answer'});
    final rrel = 'recordings/$sid/a${ageDays}_retry.wav';
    File('${docs.path}/$rrel').writeAsBytesSync([4]);
    await db.insert('retries', {'id': 'r$ageDays', 'turn_id': 't$ageDays', 'created_at': t,
      'updated_at': t, 'audio_path': rrel, 'transcript_text': 'again'});
    await repo.saveReport(sid, {'scores': {'overall': 70}, 'answers': []});
    return sid;
  }

  test('old recordings are deleted; reports and transcripts stay', () async {
    final old = await session(10);
    await session(2);
    final cleaner = RecordingCleaner(db, docs.path, now: () => now);
    final n = await cleaner.deleteOlderThan(7);
    expect(n, 2); // the 10-day-old answer and its retry
    expect(File('${docs.path}/recordings/$old/a10.wav').existsSync(), isFalse);
    final t10 = (await db.query('turns', where: "id = 't10'")).single;
    expect(t10['audio_deleted_at'], isNotNull);
    expect(t10['transcript_text'], 'my answer'); // transcript kept
    expect((await repo.session(old))!['overall_score'], 70); // report kept
    final t2 = (await db.query('turns', where: "id = 't2'")).single;
    expect(t2['audio_deleted_at'], isNull); // the recent one is untouched
  });

  test('"Never" deletes nothing; "Delete all" deletes everything', () async {
    await session(400);
    await session(1);
    final cleaner = RecordingCleaner(db, docs.path, now: () => now);
    expect(await cleaner.deleteOlderThan(0), 0);
    expect(await cleaner.deleteAll(), 4);
    expect(await cleaner.deleteAll(), 0); // already gone
  });

  test('the app-start job runs at most once a day', () async {
    await session(10);
    final cleaner = RecordingCleaner(db, docs.path, now: () => now);
    expect(await cleaner.runDaily(7), 2);
    await session(20);
    expect(await cleaner.runDaily(7), 0); // same day: skipped
    now += day;
    expect(await cleaner.runDaily(7), 2); // next day: runs again
  });

  test('deleting a session removes its rows and its recording folder', () async {
    final sid = await session(1);
    final keep = await session(3);
    await RecordingCleaner(db, docs.path, now: () => now).deleteSessionFiles(sid);
    await repo.deleteSession(sid);
    expect(await repo.session(sid), isNull);
    expect(await db.query('turns', where: 'session_id = ?', whereArgs: [sid]), isEmpty);
    expect(await db.query('retries', where: "turn_id = 't1'"), isEmpty); // cascade
    expect(Directory('${docs.path}/recordings/$sid').existsSync(), isFalse);
    expect(await repo.session(keep), isNotNull); // others untouched
  });

  test('auto-delete setting: default 7 days, saved and loaded, bad values ignored', () {
    expect(const AppSettings().autoDeleteDays, 7);
    expect(AppSettings.fromRows(const AppSettings(autoDeleteDays: 0).toRows()).autoDeleteDays, 0);
    expect(AppSettings.fromRows({'auto_delete_days': '5'}).autoDeleteDays, 7);
  });
}
