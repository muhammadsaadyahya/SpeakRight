import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/core/api/api_client.dart';
import 'package:speakright/core/api/voice_stream.dart';
import 'package:speakright/providers/tts/line_speaker.dart';

import '../fakes.dart';

VoiceStream _voice(List<int> bytes, {String? error, String? fallback}) => VoiceStream(
    24000,
    bytes.isEmpty ? const Stream.empty() : Stream.value(Uint8List.fromList(bytes)),
    Future.value(error),
    Future.value(fallback));

void main() {
  test('Gemini voice picked: the line plays in it, the phone voice stays quiet', () async {
    final tts = FakeTts(), player = FakeVoicePlayer();
    final asked = <String>[];
    final s = LineSpeaker(tts: tts, player: player, serverVoice: 'en-in-advisor-6',
        fallbackVoice: 'indic-female', fetch: (_, v, fb) async {
      asked.add('$v>$fb');
      return _voice([1, 2, 3, 4]);
    });
    await s.speak('What is a hash map?');
    expect(player.played, [4]);
    expect(tts.spoken, isEmpty);
    expect(asked, ['en-in-advisor-6>indic-female']); // Gemini asks with the Indian backup
    expect(s.note, isNull);
  });

  test('no server voice picked: the phone voice reads it', () async {
    final tts = FakeTts();
    final s = LineSpeaker(tts: tts, player: FakeVoicePlayer());
    await s.speak('What is a hash map?');
    expect(tts.spoken, ['What is a hash map?']);
  });

  test('Gemini fails, the server switches to the Indian voice, and later lines ask for it directly',
      () async {
    final player = FakeVoicePlayer();
    final asked = <String>[];
    final s = LineSpeaker(tts: FakeTts(), player: player, serverVoice: 'en-in-advisor-6',
        fallbackVoice: 'indic-female', fetch: (_, v, fb) async {
      asked.add('$v>$fb');
      return v == 'en-in-advisor-6' ? _voice([1, 2], fallback: 'indic-female') : _voice([3, 4]);
    });
    await s.speak('Q1');
    await s.speak('Q2');
    expect(asked, ['en-in-advisor-6>indic-female', 'indic-female>']); // no backup for the backup
    expect(player.played, [2, 2]);
    expect(s.note, contains('free Indian voice'));
  });

  test('Indian voice picked: asked for directly, no fallback', () async {
    final asked = <String>[];
    final s = LineSpeaker(tts: FakeTts(), player: FakeVoicePlayer(), serverVoice: 'indic-male',
        fallbackVoice: 'indic-male', fetch: (_, v, fb) async {
      asked.add('$v>$fb');
      return _voice([1, 2]);
    });
    await s.speak('Q1');
    expect(asked, ['indic-male>']);
  });

  test('no server voice can speak: phone voice takes over, with a note, and the server is not tried again',
      () async {
    final tts = FakeTts();
    var calls = 0;
    final s = LineSpeaker(tts: tts, player: FakeVoicePlayer(), serverVoice: 'en-in-advisor-6',
        fetch: (_, v, fb) async {
      calls++;
      return _voice([], error: 'TTS_RATE_LIMITED');
    });
    await s.speak('Q1');
    await s.speak('Q2');
    expect(tts.spoken, ['Q1', 'Q2']);
    expect(calls, 1);
    expect(s.note, contains('limit reached'));
  });

  test('backend error (e.g. key missing): phone voice takes over', () async {
    final tts = FakeTts();
    final s = LineSpeaker(tts: tts, player: FakeVoicePlayer(), serverVoice: 'en-in-advisor-6',
        fetch: (_, v, fb) async => throw ApiException('TTS_KEY_MISSING', 'No key'));
    await s.speak('Q1');
    expect(tts.spoken, ['Q1']);
    expect(s.note, contains("isn't available"));
  });
}
