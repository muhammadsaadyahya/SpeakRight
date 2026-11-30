import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/app/providers.dart';
import 'package:speakright/core/api/api_client.dart';
import 'package:speakright/core/api/key_headers.dart';
import 'package:speakright/core/db/local_db.dart';
import 'package:speakright/core/db/session_repository.dart';
import 'package:speakright/core/permissions/mic_permission.dart';
import 'package:speakright/core/settings/app_settings.dart';
import 'package:speakright/core/storage/key_store.dart';
import 'package:speakright/features/interview/interview_controller.dart';
import 'package:speakright/features/learn/learn_content.dart';
import 'package:speakright/features/learn/learn_progress.dart';
import 'package:speakright/features/learn/learn_screen.dart';
import 'package:speakright/features/learn/practice_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fakes.dart';

class FakeSettings extends SettingsController {
  @override
  Future<AppSettings> build() async =>
      const AppSettings(backendUrl: 'http://laptop:8000', silenceMs: 1000, privacyAccepted: true);
  @override
  Future<void> save(AppSettings s) async => state = AsyncData(s);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Directory tmp;
  late Database db;
  late FakeMicStream mic;
  late FakeBackend backend;
  late ProviderContainer c;
  var fillers = 6;
  final key = Object();

  setUp(() async {
    fillers = 6;
    tmp = await Directory.systemTemp.createTemp('lr');
    db = await LocalDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    mic = FakeMicStream();
    backend = FakeBackend({
      '/v1/practice/speech': (_) => (200, {
            'transcript': 'um so the index helps',
            'rates': true,
            'feedback': [
              {'key': 'fillers', 'label': 'Fillers', 'value': '${fillers--} a minute',
                'target': '1 a minute or fewer', 'status': fillers > 3 ? 'work' : 'good', 'tip': null},
              {'key': 'pace', 'label': 'Overall pace', 'value': '140 words/min',
                'target': '130–160', 'status': 'good', 'tip': null},
            ],
          }),
    });
    c = ProviderContainer(overrides: [
      settingsProvider.overrideWith(FakeSettings.new),
      databaseProvider.overrideWith((ref) async => db),
      apiClientProvider.overrideWith(
          (ref) async => ApiClient('http://laptop:8000', dio: Dio()..httpClientAdapter = backend)),
      sessionRepositoryProvider.overrideWith((ref) async => SessionRepository(db)),
      keyHeadersProvider.overrideWithValue(
          KeyHeaders(MemoryKeyStore({ProviderKey.stt: 'gsk_test', ProviderKey.llm: 'AIza_test'}))),
      ttsProvider.overrideWithValue(FakeTts()),
      micStreamFactoryProvider.overrideWithValue(() => mic),
      recordingsDirProvider.overrideWithValue(() async => tmp.path),
      micPermissionProvider.overrideWithValue(() async => MicPermissionResult.granted),
    ]);
  });

  tearDown(() async {
    c.dispose();
    await db.close();
    await tmp.delete(recursive: true);
  });

  Future<void> speakOnce() async {
    mic.onResume = () async {
      await mic.emit(0.9, 1500);
      await mic.emit(0.05, 1100);
    };
    final track = voiceTracks.firstWhere((d) => d.id == 'fillers');
    final drill = Practice.level(track, track.levels[3]); // level 4: a Q&A
    await c.read(practiceControllerProvider(key).notifier).attempt(drill, drill.prompts.first);
  }

  test('voice drill: STT key only, two attempts kept for before/after, audio deleted', () async {
    final sub = c.listen(practiceControllerProvider(key), (_, __) {});
    await speakOnce();
    await speakOnce();
    final s = c.read(practiceControllerProvider(key));
    expect(s.phase, PracticePhase.feedback);
    expect(s.attempts.length, 2);
    expect(backend.requests.every((r) => r.path == '/v1/practice/speech'), isTrue);
    final h = backend.requests.first.headers;
    expect(h['X-STT-Key'], 'gsk_test');
    expect(h.containsKey('X-Report-LLM-Key'), isFalse); // no AI judge for voice drills
    final left = Directory('${tmp.path}/recordings/practice');
    expect(left.existsSync() ? left.listSync() : const [], isEmpty); // practice audio isn't kept
    sub.close();
  });

  test('my questions are saved on the phone, newest first, no duplicates', () async {
    final n = c.read(myQuestionsProvider.notifier);
    await c.read(myQuestionsProvider.future);
    await n.add('Why Kafka over RabbitMQ?');
    await n.add('Explain CAP theorem.');
    await n.add('Why Kafka over RabbitMQ?');
    expect(c.read(myQuestionsProvider).value, ['Why Kafka over RabbitMQ?', 'Explain CAP theorem.']);
    await n.remove('Explain CAP theorem.');
    expect(c.read(myQuestionsProvider).value, ['Why Kafka over RabbitMQ?']);
  });

  test('every track has 5 levels with prompts, lesson and tip variants', () {
    for (final t in allTracks) {
      expect(t.levels.map((l) => l.n), [1, 2, 3, 4, 5], reason: t.id);
      expect(t.levels.every((l) => l.prompts.isNotEmpty), isTrue, reason: t.id);
      expect(t.lessons.length, greaterThanOrEqualTo(2), reason: t.id);
      expect(t.tips.length, greaterThanOrEqualTo(2), reason: t.id);
      if (t.kind == PracticeKind.speech) expect(t.focus, isNotEmpty, reason: t.id);
      // different kinds of exercise along the path, not one format five times
      expect(t.levels.map((l) => l.format).toSet().length, greaterThanOrEqualTo(2), reason: t.id);
    }
  });

  test('pass check: speech skills, reading accuracy and answer scores', () {
    final pace = voiceTracks.first;
    final read = Practice.level(pace, pace.levels.first);
    Map<String, dynamic> res(String status, {int? acc}) => {
          'feedback': [{'key': 'pace', 'label': 'Overall pace', 'value': 'x', 'status': status}],
          if (acc != null) 'reading': {'accuracy': acc},
        };
    expect(checkPass(read, res('good', acc: 95)).passed, isTrue);
    expect(checkPass(read, res('good', acc: 70)).passed, isFalse); // skipped words
    expect(checkPass(read, res('work', acc: 95)).passed, isFalse);
    final star = structureTracks.first;
    final l4 = Practice.level(star, star.levels[3]); // needs 60
    expect(checkPass(l4, {'answer_score': 64}).passed, isTrue);
    expect(checkPass(l4, {'answer_score': 52}).passed, isFalse);
  });

  test('passing a level is saved and unlocks the next', () async {
    await c.read(learnProgressProvider.future);
    await c.read(learnProgressProvider.notifier).passed('pace', 1);
    await c.read(learnProgressProvider.notifier).passed('pace', 2);
    await c.read(learnProgressProvider.notifier).passed('pace', 1); // never goes back
    expect(c.read(learnProgressProvider).value, {'pace': 2});
    final rows = await db.query('settings', where: "key = 'learn_progress'");
    expect(rows.single['value'], '{"pace":2}');
  });

  test('each practice screen has its own state (Next level starts clean)', () async {
    final a = Object(), b = Object();
    final subA = c.listen(practiceControllerProvider(a), (_, __) {});
    mic.onResume = () async {
      await mic.emit(0.9, 1500);
      await mic.emit(0.05, 1100);
    };
    final track = voiceTracks.first;
    final l1 = Practice.level(track, track.levels.first);
    await c.read(practiceControllerProvider(a).notifier).attempt(l1, l1.prompts.first);
    expect(c.read(practiceControllerProvider(a)).attempts, hasLength(1));
    final subB = c.listen(practiceControllerProvider(b), (_, __) {}); // the next level's screen
    expect(c.read(practiceControllerProvider(b)).attempts, isEmpty);
    subA.close();
    subB.close();
  });

  test('random question: Try again works and keeps both attempts', () async {
    final k = Object();
    final sub = c.listen(practiceControllerProvider(k), (_, __) {});
    mic.onResume = () async {
      await mic.emit(0.9, 1500);
      await mic.emit(0.05, 1100);
    };
    final rnd = Practice.random(voiceTracks.first, 'Explain caching in your own words.');
    expect(rnd.fromBank, isTrue);
    await c.read(practiceControllerProvider(k).notifier).attempt(rnd, rnd.prompts.first);
    await c.read(practiceControllerProvider(k).notifier).attempt(rnd, rnd.prompts.first); // Try again
    expect(c.read(practiceControllerProvider(k)).attempts, hasLength(2));
    expect(Practice.random(commonTrack, 'My own question', fromBank: false).fromBank, isFalse);
    sub.close();
  });

  test('timed voice levels pass only inside the time window', () {
    expect(timeWindow(60), (min: 50, max: 70));
    expect(timeWindow(30), (min: 25, max: 35));
    final pace = voiceTracks.first;
    final l5 = Practice.level(pace, pace.levels[4]); // 60 s interview question
    Map<String, dynamic> res(int dur) => {
          'metrics': {'duration_s': dur},
          'feedback': [{'key': 'pace', 'label': 'Overall pace', 'value': 'x', 'status': 'good'}],
        };
    expect(checkPass(l5, res(42)).passed, isFalse);
    expect(checkPass(l5, res(42)).why, contains('50–70 s'));
    expect(checkPass(l5, res(58)).passed, isTrue);
    expect(checkPass(l5, res(75)).passed, isFalse);
  });
}
