import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/features/interview/mic/answer_recorder.dart';
import 'package:speakright/features/interview/turn_detector.dart';

import '../../fakes.dart';

void main() {
  late Directory tmp;
  setUp(() async => tmp = await Directory.systemTemp.createTemp('rec'));
  tearDown(() async => tmp.delete(recursive: true));

  test('resumes the open mic, ends on silence, pauses again, writes WAV', () async {
    final mic = FakeMicStream();
    final rec = AnswerRecorder(mic);
    mic.onResume = () async {
      await mic.emit(0.9, 1500);
      await mic.emit(0.05, 1100);
    };
    final r = await rec.listen(
        wavPath: '${tmp.path}/a.wav', config: const TurnDetectorConfig(silenceMs: 1000));
    expect(r.reason, TurnEndReason.silence);
    expect(r.heardSpeech, isTrue);
    expect(r.cancelled, isFalse);
    expect(mic.paused, isTrue); // frames dropped again for TTS
    expect(File(r.path).lengthSync(), greaterThan(44));
  });

  test('cancel while the recorder is still starting is not lost', () async {
    final mic = FakeMicStream();
    final rec = AnswerRecorder(mic);
    final f = rec.listen(wavPath: '${tmp.path}/early.wav', config: const TurnDetectorConfig());
    rec.cancel(); // before the WAV file has even opened
    final r = await f.timeout(const Duration(seconds: 2));
    expect(r.cancelled, isTrue);
    expect(mic.resumes, 0); // never started listening
    expect(File(r.path).existsSync(), isFalse);
  });

  test('Done ends immediately; cancel deletes the take', () async {
    final mic = FakeMicStream();
    final rec = AnswerRecorder(mic);
    mic.onResume = () async {
      await mic.emit(0.9, 200);
      rec.done();
    };
    final r = await rec.listen(wavPath: '${tmp.path}/b.wav', config: const TurnDetectorConfig());
    expect(r.reason, TurnEndReason.done);

    final mic2 = FakeMicStream();
    final rec2 = AnswerRecorder(mic2);
    mic2.onResume = () async => rec2.cancel();
    final c = await rec2.listen(wavPath: '${tmp.path}/c.wav', config: const TurnDetectorConfig());
    expect(c.cancelled, isTrue);
    expect(File(c.path).existsSync(), isFalse);
  });
}
