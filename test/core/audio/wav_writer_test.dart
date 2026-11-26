import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/core/audio/audio_math.dart';
import 'package:speakright/core/audio/wav_writer.dart';

void main() {
  late Directory tmp;
  setUp(() async => tmp = await Directory.systemTemp.createTemp('wav_test'));
  tearDown(() async => tmp.delete(recursive: true));

  test('writes a valid 16 kHz mono 16-bit header with patched sizes', () async {
    final w = await WavWriter.open('${tmp.path}/a.wav');
    w.addSamples(List.filled(512, 0.5));
    w.addSamples(List.filled(512, -0.5));
    final file = await w.close();

    final bytes = await file.readAsBytes();
    final b = ByteData.sublistView(bytes);
    String ascii(int o) => String.fromCharCodes(bytes.sublist(o, o + 4));

    expect(bytes.length, 44 + 1024 * 2);
    expect(ascii(0), 'RIFF');
    expect(b.getUint32(4, Endian.little), 36 + 2048);
    expect(ascii(8), 'WAVE');
    expect(b.getUint16(20, Endian.little), 1); // PCM
    expect(b.getUint16(22, Endian.little), 1); // mono
    expect(b.getUint32(24, Endian.little), 16000);
    expect(b.getUint16(34, Endian.little), 16);
    expect(ascii(36), 'data');
    expect(b.getUint32(40, Endian.little), 2048);
    expect(b.getInt16(44, Endian.little), (0.5 * 32767).round());
    expect(b.getInt16(44 + 512 * 2, Endian.little), (-0.5 * 32767).round());
    expect(w.duration.inMilliseconds, 64);
  });

  test('clips out-of-range samples', () {
    final pcm = ByteData.sublistView(WavWriter.floatsToPcm16([2.0, -3.0, 0.0]));
    expect(pcm.getInt16(0, Endian.little), 32767);
    expect(pcm.getInt16(2, Endian.little), -32767);
    expect(pcm.getInt16(4, Endian.little), 0);
  });

  test('rmsDbfs: full-scale square wave is 0 dB, half is about -6 dB', () {
    expect(rmsDbfs(List.filled(100, 1.0)), closeTo(0, 0.01));
    expect(rmsDbfs(List.filled(100, 0.5)), closeTo(-6.02, 0.01));
    expect(rmsDbfs(List.filled(100, 0.0)), -120);
  });
}
