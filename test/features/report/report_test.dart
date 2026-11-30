import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/app/providers.dart';
import 'package:speakright/core/api/api_client.dart';
import 'package:speakright/core/api/key_headers.dart';
import 'package:speakright/core/db/local_db.dart';
import 'package:speakright/core/db/session_repository.dart';
import 'package:speakright/core/storage/key_store.dart';
import 'package:speakright/features/report/analysis_queue.dart';
import 'package:speakright/features/report/report_controller.dart';
import 'package:speakright/features/report/report_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fakes.dart';

const report = {
  'prompt_version': 'report_v1',
  'judged_by': 'gemini',
  'scores': {'overall': 71.4, 'answer': 70, 'delivery': 75, 'confidence': 68},
  'fix_first': {'key': 'fillers', 'text': 'Cut the fillers: you said "um" 9 times.'},
  'answers': [],
};

void main() {
  sqfliteFfiInit();

  late Database db;
  late SessionRepository repo;
  late FakeBackend backend;
  late ProviderContainer container;
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('rp');
    db = await LocalDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    repo = SessionRepository(db);
    backend = FakeBackend({
      '/v1/analysis/acoustic': (_) => (200, {'pitch': {'sd_st': 2.1}, 'statements': 3, 'trailing': 1}),
      '/v1/report': (_) => (200, report),
    });
    container = ProviderContainer(overrides: [
      apiClientProvider.overrideWith(
          (ref) async => ApiClient('http://laptop:8000', dio: Dio()..httpClientAdapter = backend)),
      sessionRepositoryProvider.overrideWith((ref) async => repo),
      keyHeadersProvider.overrideWithValue(
          KeyHeaders(MemoryKeyStore({ProviderKey.stt: 'gsk_test', ProviderKey.llm: 'AIza_test'}))),
    ]);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
    await tmp.delete(recursive: true);
  });

  // Keep the auto-dispose provider alive while it builds, like the open screen does.
  Future<Map<String, dynamic>> read(String id) {
    container.listen(reportControllerProvider(id), (_, __) {});
    return container.read(reportControllerProvider(id).future);
  }

  Future<String> sessionWithOneAnswer() async {
    final id = await repo.createSession(role: 'backend', level: 'junior', lengthMin: 5, engineState: {
      'mode': 'general',
      'history': [
        {'speaker': 'interviewer', 'text': 'Q?'},
        {'speaker': 'user', 'text': 'answer', 'unclear_term': 'Kafka'},
      ],
    });
    await repo.saveTurn(id: 't1', sessionId: id, idx: 0, kind: 'main',
        questionText: 'What is Kafka for?', questionType: 'technical', durationMs: 12000,
        transcriptText: 'Um, it is a log for events.', words: [], segments: []);
    return id;
  }

  test('queue stores acoustic results, then the report sends them with only report keys', () async {
    final id = await sessionWithOneAnswer();
    final wav = File('${tmp.path}/a.wav')..writeAsBytesSync(List.filled(64, 0));
    container.read(analysisQueueProvider).add(
        sessionId: id, turnId: 't1', wavPath: wav.path, transcript: {'text': 'x'});

    final r = await read(id);
    expect(r['scores']['overall'], 71.4);

    // The acoustic job finished before the report was requested and its result went along.
    final req = backend.requests.firstWhere((o) => o.path == '/v1/report');
    final answer = ((req.data as Map)['answers'] as List).single as Map;
    expect(answer['acoustic'], {'pitch': {'sd_st': 2.1}, 'statements': 3, 'trailing': 1});
    expect(answer['unclear_term'], 'Kafka');
    expect(answer['transcript']['duration_s'], 12.0);
    expect(req.headers['X-Report-LLM-Key'], 'AIza_test');
    expect(req.headers['X-Report-LLM-Fallback-Key'], 'gsk_test');
    expect(req.headers.containsKey('X-STT-Key'), isFalse);

    // Saved on the phone with the scores.
    final s = await repo.session(id);
    expect(s!['overall_score'], 71.4);
    expect(jsonDecode(s['report_json'] as String)['judged_by'], 'gemini');
  });

  test('a saved report opens without calling the backend (offline)', () async {
    final id = await sessionWithOneAnswer();
    await repo.saveReport(id, report);
    final r = await read(id);
    expect(r['fix_first']['key'], 'fillers');
    expect(backend.requests, isEmpty);
  });

  test('a failed acoustic job does not block the report', () async {
    final id = await sessionWithOneAnswer();
    container.read(analysisQueueProvider).add(
        sessionId: id, turnId: 't1', wavPath: '${tmp.path}/missing.wav', transcript: {});
    final r = await read(id);
    expect(r['scores'], isNotNull);
    final answer = ((backend.requests.last.data as Map)['answers'] as List).single as Map;
    expect(answer['acoustic'], isNull);
  });

  testWidgets('transcript highlights fillers (bold) and hedges (underlined)', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: HighlightedTranscript(text: 'Um, I think it is a queue. Uh yes.'))));
    final rich = tester.widget<RichText>(find.byType(RichText).first);
    final spans = (rich.text as TextSpan).children!.first as TextSpan;
    final styled = <String, TextStyle?>{
      for (final s in spans.children!.cast<TextSpan>()) s.text!: s.style,
    };
    expect(styled['Um']!.fontWeight, FontWeight.bold);
    expect(styled['Uh']!.fontWeight, FontWeight.bold);
    expect(styled['I think']!.decoration, TextDecoration.underline);
  });

  testWidgets('speech item shows target, mark and tip only when it needs work', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Column(children: [
      SpeechItem(item: {'key': 'pace', 'label': 'Pace', 'value': '150 words/min',
        'target': '130–160 words/min', 'status': 'good', 'tip': null}),
      SpeechItem(item: {'key': 'fillers', 'label': 'Fillers', 'value': '9 (4.5 a minute)',
        'target': '1 a minute or fewer', 'status': 'work', 'tip': 'Pause silently instead.'}),
    ]))));
    expect(find.text('Pace'), findsOneWidget);
    expect(find.text('150 words/min'), findsOneWidget);
    expect(find.text('Aim for 130–160 words/min'), findsOneWidget);
    expect(find.text('9 (4.5 a minute)'), findsOneWidget);
    expect(find.text('Pause silently instead.'), findsOneWidget); // tip only when it needs work
    expect(find.textContaining('Aim for'), findsNWidgets(2));
  });

  testWidgets('long speech values never overflow on a narrow phone', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: SizedBox(
      width: 300,
      child: SpeechItem(item: {'key': 'pace', 'label': 'Overall pace (includes pauses)',
        'value': '30 words in 13 s (136 words/min)', 'target': '130–160 words/min',
        'status': 'good', 'tip': null}),
    )))));
    expect(tester.takeException(), isNull); // a RenderFlex overflow would be reported here
    expect(find.text('Overall pace (includes pauses)'), findsOneWidget);
  });
}
