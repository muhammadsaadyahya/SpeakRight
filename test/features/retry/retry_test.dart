import 'dart:async';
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
import 'package:speakright/core/stt/device_stt.dart';
import 'package:speakright/features/interview/interview_controller.dart';
import 'package:speakright/features/retry/retry_controller.dart';
import 'package:speakright/features/settings/voice_picker_screen.dart';
import 'package:speakright/providers/tts/tts_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fakes.dart';

class FakeSettings extends SettingsController {
  @override
  Future<AppSettings> build() async => const AppSettings(
      backendUrl: 'http://laptop:8000', silenceMs: 1000, privacyAccepted: true,
      ttsVoice: 'en-gb-x-rjs-network', ttsVoiceLocale: 'en-GB');
  @override
  Future<void> save(AppSettings s) async => state = AsyncData(s);
}

/// On-phone Whisper switched on (the model is "downloaded").
class PhoneSttSettings extends FakeSettings {
  @override
  Future<AppSettings> build() async => (await super.build()).copyWith(sttOnDevice: true);
}

class FakeDeviceStt extends DeviceStt {
  final prompts = <String>[];
  @override
  Future<bool> isDownloaded() async => true;
  @override
  Future<Map<String, dynamic>> transcribe(String wavPath, {required String prompt}) async {
    prompts.add(prompt);
    return {'text': 'I would add an index', 'words': [], 'segments': [], 'duration_s': 1.5};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Directory tmp;
  late Database db;
  late SessionRepository repo;
  late FakeMicStream mic;
  late FakeTts tts;
  late FakeBackend backend;
  late ProviderContainer container;
  var score = 60;

  setUp(() async {
    score = 60;
    tmp = await Directory.systemTemp.createTemp("rt");
    db = await LocalDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    repo = SessionRepository(db);
    mic = FakeMicStream();
    tts = FakeTts();
    backend = FakeBackend({
      '/v1/answers/evaluate': (_) => (200, {
            'answer': {'transcript': 'I would add an index', 'answer_score': score++,
              'delivery': null, 'confidence': {'score': null}, 'enough_speech': false},
            'transcript': {'text': 'I would add an index'},
            'judged_by': ['gemini'],
          }),
    });
    container = ProviderContainer(overrides: [
      settingsProvider.overrideWith(FakeSettings.new),
      apiClientProvider.overrideWith(
          (ref) async => ApiClient('http://laptop:8000', dio: Dio()..httpClientAdapter = backend)),
      sessionRepositoryProvider.overrideWith((ref) async => repo),
      keyHeadersProvider.overrideWithValue(
          KeyHeaders(MemoryKeyStore({ProviderKey.stt: 'gsk_test', ProviderKey.llm: 'AIza_test'}))),
      ttsProvider.overrideWithValue(tts),
      micStreamFactoryProvider.overrideWithValue(() => mic),
      recordingsDirProvider.overrideWithValue(() async => tmp.path),
      micPermissionProvider.overrideWithValue(() async => MicPermissionResult.granted),
    ]);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
    await tmp.delete(recursive: true);
  });

  Future<String> turn() async {
    final sid = await repo.createSession(role: 'backend', level: 'junior', lengthMin: 5, engineState: {});
    await repo.saveTurn(id: 't1', sessionId: sid, idx: 0, kind: 'main',
        questionText: 'How do indexes speed up reads?', transcriptText: 'They help.');
    return sid;
  }

  Future<RetryState> retryOnce(String sid) async {
    final sub = container.listen(retryControllerProvider, (_, __) {});
    mic.onResume = () async {
      await mic.emit(0.9, 1500); // answer
      await mic.emit(0.05, 1100); // pause > 1 s setting -> end of turn
    };
    await container.read(retryControllerProvider.notifier).start(RetryTarget(
        sessionId: sid, turnId: 't1', question: 'How do indexes speed up reads?',
        questionType: 'technical', role: 'backend', level: 'junior'));
    final s = container.read(retryControllerProvider);
    sub.close();
    return s;
  }

  test('retry: question spoken in the chosen voice, answer evaluated with STT + report keys, saved',
      () async {
    final sid = await turn();
    final s = await retryOnce(sid);
    expect(s.phase, RetryPhase.done);
    expect(s.result!['answer_score'], 60);
    expect(tts.spoken, ['How do indexes speed up reads?']);
    expect(mic.closed, isTrue);

    final req = backend.requests.single;
    expect(req.path, '/v1/answers/evaluate');
    expect(req.headers['X-STT-Key'], 'gsk_test');
    expect(req.headers['X-Report-LLM-Key'], 'AIza_test');
    expect(req.headers.containsKey('X-Live-LLM-Key'), isFalse);
    final fields = Map.fromEntries((req.data as FormData).fields);
    expect(fields['question'], 'How do indexes speed up reads?');
    expect(fields['speech_regions'], isNotNull);

    final saved = await repo.retriesOf('t1');
    expect(saved.single['answer_score'], 60);
    // the interview's own scores are untouched (PRD F5 AC4)
    expect((await repo.session(sid))!['overall_score'], isNull);
  });

  test('only the newest 3 retries are kept; dropped recordings are deleted', () async {
    final sid = await turn();
    for (var i = 0; i < 4; i++) {
      container.invalidate(retryControllerProvider);
      await retryOnce(sid);
    }
    final saved = await repo.retriesOf('t1');
    expect(saved.map((r) => r['answer_score']), [63, 62, 61]); // newest first; 60 dropped
    final wavs = Directory('${tmp.path}/recordings/$sid').listSync().whereType<File>().toList();
    expect(wavs.length, 3);
  });

  test('turnIdFor falls back to the question text for older reports', () async {
    final sid = await turn();
    expect(await repo.turnIdFor(sid, {'id': 'x9'}), 'x9');
    expect(await repo.turnIdFor(sid, {'question': 'How do indexes speed up reads?'}), 't1');
  });

  test('voice labels are readable', () {
    final net = describeVoice(const TtsVoice(name: 'en-gb-x-rjs-network', locale: 'en-GB'));
    expect(net.region, 'English (UK)');
    expect(net.title, 'Voice RJS');
    expect(net.detail, contains('needs internet'));
    final local = describeVoice(const TtsVoice(name: 'en-in-x-ene-local', locale: 'en_IN'));
    expect(local.region, 'English (India)');
    expect(local.detail, 'Basic · works offline');
    expect(local.recommended, isFalse);
    expect(describeVoice(const TtsVoice(name: 'en-in-x-ene-network', locale: 'en-IN')).recommended, isTrue);
  });

  test('voice and speed survive a save and load', () {
    const s = AppSettings(ttsVoice: 'en-us-x-iob-network', ttsVoiceLocale: 'en-US', ttsRate: 1.1);
    final back = AppSettings.fromRows(s.toRows());
    expect(back.voice!.name, 'en-us-x-iob-network');
    expect(back.ttsRate, 1.1);
    expect(AppSettings.fromRows({'tts_rate': '3.0'}).ttsRate, 1.2); // clamped to the slider
    expect(const AppSettings().voice, isNull); // phone default
  });

  test('on-phone Whisper: the phone transcript is sent and no Groq key is needed', () async {
    final stt = FakeDeviceStt();
    container.dispose();
    container = ProviderContainer(overrides: [
      settingsProvider.overrideWith(PhoneSttSettings.new),
      deviceSttProvider.overrideWithValue(stt),
      apiClientProvider.overrideWith(
          (ref) async => ApiClient('http://laptop:8000', dio: Dio()..httpClientAdapter = backend)),
      sessionRepositoryProvider.overrideWith((ref) async => repo),
      keyHeadersProvider.overrideWithValue(
          KeyHeaders(MemoryKeyStore({ProviderKey.stt: 'gsk_test', ProviderKey.llm: 'AIza_test'}))),
      ttsProvider.overrideWithValue(tts),
      micStreamFactoryProvider.overrideWithValue(() => mic),
      recordingsDirProvider.overrideWithValue(() async => tmp.path),
      micPermissionProvider.overrideWithValue(() async => MicPermissionResult.granted),
    ]);
    final s = await retryOnce(await turn());
    expect(s.phase, RetryPhase.done);
    final req = backend.requests.single;
    expect(req.headers.containsKey('X-STT-Key'), isFalse); // Groq not needed
    final fields = Map.fromEntries((req.data as FormData).fields);
    expect(fields['transcript'], contains('I would add an index'));
    expect((req.data as FormData).files.single.key, 'audio'); // still sent, for pitch
    expect(stt.prompts.single, startsWith('How do indexes speed up reads?')); // question helps spelling
  });
}
