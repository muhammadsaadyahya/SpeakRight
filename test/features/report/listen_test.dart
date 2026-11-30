import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/core/audio/wav_writer.dart';
import 'package:speakright/core/db/local_db.dart';
import 'package:speakright/core/db/session_repository.dart';
import 'package:speakright/features/report/listen_to_answer.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('reads the PCM back out of a WAV our recorder wrote', () async {
    final dir = await Directory.systemTemp.createTemp('wav');
    final w = await WavWriter.open('${dir.path}/a.wav');
    await w.addSamples(List.filled(1600, 0.5)); // 0.1 s at 16 kHz
    final f = await w.close();
    final pcm = wavToPcm(await f.readAsBytes());
    expect(pcm, isNotNull);
    expect(pcm!.rate, 16000);
    expect(pcm.pcm.length, 1600 * 2); // 16-bit samples
    expect(wavToPcm(await File('${dir.path}/a.wav').readAsBytes().then((b) => b.sublist(4))), isNull);
    await dir.delete(recursive: true);
  });

  test('recording lookup: saved, auto-deleted, or none; all interview ids', () async {
    final db = await LocalDb.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    final repo = SessionRepository(db);
    final sid = await repo.createSession(role: 'backend', level: 'junior', lengthMin: 5, engineState: {});
    await repo.saveTurn(id: 't1', sessionId: sid, idx: 0, kind: 'main', questionText: 'Q?',
        audioPath: 'recordings/$sid/t1.wav');
    await repo.saveTurn(id: 't2', sessionId: sid, idx: 1, kind: 'main', questionText: 'Q2?');
    expect((await repo.recordingOf('t1')).path, 'recordings/$sid/t1.wav');
    expect((await repo.recordingOf('t2')).path, isNull);
    await db.update('turns', {'audio_deleted_at': 1}, where: "id = 't1'");
    final gone = await repo.recordingOf('t1');
    expect(gone.path, isNull);
    expect(gone.deleted, isTrue); // the report says "Recording deleted"
    expect(await repo.allSessionIds(), [sid]);
    await db.close();
  });
}
