import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/core/api/api_client.dart';
import 'package:speakright/core/api/key_headers.dart';
import 'package:speakright/core/storage/key_store.dart';

import '../../fakes.dart';

ApiClient client(FakeBackend b) {
  final dio = Dio()..httpClientAdapter = b;
  return ApiClient('http://laptop:8000/', dio: dio);
}

void main() {
  test('KeyHeaders sends only the capabilities asked for, Groq/Gemini mapped per job', () async {
    final h = KeyHeaders(MemoryKeyStore({ProviderKey.stt: 'gsk_x', ProviderKey.llm: 'AIza_y'}));
    final turn = await h.forCaps([Capability.stt, Capability.liveLlm, Capability.liveLlmFallback]);
    expect(turn, {
      'X-STT-Provider': 'groq', 'X-STT-Key': 'gsk_x',
      'X-Live-LLM-Provider': 'groq', 'X-Live-LLM-Key': 'gsk_x',
      'X-Live-LLM-Fallback-Provider': 'gemini', 'X-Live-LLM-Fallback-Key': 'AIza_y',
    });
    expect((await h.forCaps([Capability.reportLlm])).keys,
        ['X-Report-LLM-Provider', 'X-Report-LLM-Key']);
  });

  test('Deep Gemini: Gemini key runs the interviewer, Groq key is the backup', () async {
    final h = KeyHeaders(MemoryKeyStore({ProviderKey.stt: 'gsk_x', ProviderKey.llm: 'AIza_y'}));
    final turn = await h.forCaps([Capability.stt, Capability.liveLlm, Capability.liveLlmFallback],
        liveSpeed: 'deep_gemini');
    expect(turn['X-STT-Provider'], 'groq');
    expect(turn['X-Live-LLM-Provider'], 'gemini');
    expect(turn['X-Live-LLM-Key'], 'AIza_y');
    expect(turn['X-Live-LLM-Fallback-Provider'], 'groq');
    expect(turn['X-Live-LLM-Fallback-Key'], 'gsk_x');
  });

  test('missing key is simply left out (backend answers KEY_MISSING)', () async {
    final h = KeyHeaders(MemoryKeyStore({ProviderKey.stt: 'gsk_x'}));
    expect((await h.forCaps([Capability.liveLlmFallback])), isEmpty);
  });

  test('verifyKeys parses per-capability results', () async {
    final b = FakeBackend({
      '/v1/keys/verify': (_) => (200, {
            'stt': {'ok': true, 'provider': 'groq'},
            'report_llm': {'ok': false, 'provider': 'gemini', 'code': 'REPORT_LLM_KEY_INVALID',
              'message': 'Gemini rejected the report key.'},
          }),
    });
    final r = await client(b).verifyKeys(KeyHeaders.fromRaw(groq: 'g', gemini: 'm'));
    expect(r['stt']!.ok, isTrue);
    expect(r['report_llm']!.code, 'REPORT_LLM_KEY_INVALID');
    expect(b.requests.single.headers['X-STT-Key'], 'g');
    expect(b.requests.single.uri.toString(), isNot(contains('g&')));
  });

  test('backend errors become ApiException with code and capability', () async {
    final b = FakeBackend({
      '/v1/interview/start': (_) => (429, {
            'error': {'code': 'LIVE_LLM_RATE_LIMITED', 'message': 'Groq rate limit', 'capability': 'live_llm'}
          }),
    });
    await expectLater(
      client(b).startInterview(role: 'backend', level: 'junior', lengthMin: 5, headers: {}),
      throwsA(isA<ApiException>()
          .having((e) => e.code, 'code', 'LIVE_LLM_RATE_LIMITED')
          .having((e) => e.capability, 'capability', 'live_llm')
          .having((e) => e.isNetwork, 'isNetwork', false)),
    );
  });

  test('ApiException.toString never contains headers', () {
    expect(ApiException('X', 'y').toString(), 'ApiException(X)');
  });
}
