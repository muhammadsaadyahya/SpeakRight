import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Deletes answer recordings from the phone (PRD F7 AC4/AC5, TRD §9 auto-delete).
///
/// Only the AUDIO goes: reports, transcripts and scores stay (PRD US-4.4 AC2), and the
/// row is marked with `audio_deleted_at` so the app knows the file is gone. Covers both
/// interview answers (`turns`) and retries (`retries`).
class RecordingCleaner {
  RecordingCleaner(this._db, this._docsDir, {int Function()? now})
      : _now = now ?? (() => DateTime.now().millisecondsSinceEpoch);

  final Database _db;
  final String _docsDir;
  final int Function() _now;

  static const _tables = ['turns', 'retries'];
  static const _lastRunKey = 'last_recording_cleanup';
  static const _day = Duration.millisecondsPerDay;

  /// Recordings older than [days] days. `days <= 0` means "never". Returns files deleted.
  Future<int> deleteOlderThan(int days) async {
    if (days <= 0) return 0;
    return _delete('created_at < ?', [_now() - days * _day]);
  }

  /// "Delete all recordings now".
  Future<int> deleteAll() => _delete(null, null);

  /// The app-start job: runs at most once every 24 hours (TRD §9).
  Future<int> runDaily(int days) async {
    final rows = await _db.query('settings', where: 'key = ?', whereArgs: [_lastRunKey]);
    final last = rows.isEmpty ? 0 : int.tryParse(rows.first['value'] as String) ?? 0;
    if (_now() - last < _day) return 0;
    final n = await deleteOlderThan(days);
    await _db.insert('settings', {'key': _lastRunKey, 'value': '${_now()}'},
        conflictAlgorithm: ConflictAlgorithm.replace);
    return n;
  }

  /// Deletes every recording file of one session (before its rows are deleted).
  Future<void> deleteSessionFiles(String sessionId) async {
    final turns = await _db.query('turns', columns: ['id', 'audio_path'],
        where: 'session_id = ?', whereArgs: [sessionId]);
    for (final t in turns) {
      await _deleteFile(t['audio_path'] as String?);
      final retries = await _db.query('retries', columns: ['audio_path'],
          where: 'turn_id = ?', whereArgs: [t['id']]);
      for (final r in retries) {
        await _deleteFile(r['audio_path'] as String?);
      }
    }
    final dir = Directory(p.join(_docsDir, 'recordings', sessionId));
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<int> _delete(String? olderThan, List<Object?>? args) async {
    var n = 0;
    for (final table in _tables) {
      final where = [
        'audio_path IS NOT NULL',
        'audio_deleted_at IS NULL',
        if (olderThan != null) olderThan,
      ].join(' AND ');
      final rows = await _db.query(table, columns: ['id', 'audio_path'], where: where, whereArgs: args);
      for (final r in rows) {
        if (await _deleteFile(r['audio_path'] as String?)) n++;
        await _db.update(table, {'audio_deleted_at': _now(), 'updated_at': _now()},
            where: 'id = ?', whereArgs: [r['id']]);
      }
    }
    return n;
  }

  Future<bool> _deleteFile(String? relPath) async {
    if (relPath == null || relPath.isEmpty) return false;
    final f = File(p.join(_docsDir, relPath));
    if (!await f.exists()) return false;
    await f.delete();
    return true;
  }
}
