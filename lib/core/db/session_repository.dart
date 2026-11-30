import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

/// Saves interviews on the phone (TRD §9). Keys never go here.
class SessionRepository {
  SessionRepository(this._db, {int Function()? now})
      : _now = now ?? (() => DateTime.now().millisecondsSinceEpoch);

  final Database _db;
  final int Function() _now;
  static const _uuid = Uuid();

  Future<String> createSession({
    required String role,
    required String level,
    required int lengthMin,
    required Map<String, dynamic> engineState,
  }) async {
    final id = _uuid.v4();
    final t = _now();
    await _db.insert('sessions', {
      'id': id,
      'created_at': t,
      'updated_at': t,
      'role': role,
      'level': level,
      'length_min': lengthMin,
      'status': 'in_progress',
      'engine_state': jsonEncode(engineState),
      'prompt_version': engineState['prompt_version'],
    });
    return id;
  }

  String newId() => _uuid.v4();

  Future<void> saveTurn({
    required String id,
    required String sessionId,
    required int idx,
    required String kind,
    required String questionText,
    String? questionType,
    String? audioPath, // relative to the app documents folder
    int? durationMs,
    String? transcriptText,
    List<dynamic>? words,
    List<dynamic>? segments,
    Map<String, dynamic>? timings,
  }) async {
    final t = _now();
    await _db.insert('turns', {
      'id': id,
      'session_id': sessionId,
      'created_at': t,
      'updated_at': t,
      'idx': idx,
      'kind': kind,
      'question_text': questionText,
      'question_type': questionType,
      'audio_path': audioPath,
      'duration_ms': durationMs,
      'transcript_text': transcriptText,
      'words_json': words == null ? null : jsonEncode(words),
      'segments_json': segments == null ? null : jsonEncode(segments),
      'timings_json': timings == null ? null : jsonEncode(timings),
    });
  }

  /// Turn latency = end of the user's answer → interviewer starts speaking.
  Future<void> setTurnLatency(String turnId, int latencyMs) => _db.update(
        'turns',
        {'latency_ms': latencyMs, 'updated_at': _now()},
        where: 'id = ?',
        whereArgs: [turnId],
      );

  Future<void> updateSession(
    String id, {
    String? status,
    Map<String, dynamic>? engineState,
    bool ended = false,
  }) async {
    final t = _now();
    await _db.update(
      'sessions',
      {
        'updated_at': t,
        if (status != null) 'status': status,
        if (engineState != null) 'engine_state': jsonEncode(engineState),
        if (ended) 'ended_at': t,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// What the candidate was asked recently for this role (last [sessions] interviews),
  /// so the next interview avoids it: topic ids from the saved engine state, and the
  /// main questions (not follow-ups). Newest first.
  Future<({List<String> topics, List<String> questions})> recentForRole(String role,
      {int sessions = 3, int maxQuestions = 20}) async {
    final rows = await _db.query('sessions',
        columns: ['id', 'engine_state'],
        where: 'role = ?',
        whereArgs: [role],
        orderBy: 'created_at DESC',
        limit: sessions);
    final topics = <String>[];
    final questions = <String>[];
    for (final r in rows) {
      final raw = r['engine_state'] as String?;
      if (raw != null) {
        final used = (jsonDecode(raw) as Map)['topics_used'];
        if (used is List) topics.addAll(used.whereType<String>());
      }
      final qs = await _db.query('turns',
          columns: ['question_text'],
          where: "session_id = ? AND kind = 'main'",
          whereArgs: [r['id']],
          orderBy: 'idx');
      for (final q in qs) {
        final text = q['question_text'] as String;
        if (questions.length < maxQuestions) questions.add(text.length > 300 ? text.substring(0, 300) : text);
      }
    }
    return (topics: topics.toSet().toList(), questions: questions);
  }

  /// Background pitch/volume analysis result for one turn (TRD §9 acoustic_json).
  Future<void> setTurnAcoustic(String turnId, String acousticJson) => _db.update(
        'turns',
        {'acoustic_json': acousticJson, 'updated_at': _now()},
        where: 'id = ?',
        whereArgs: [turnId],
      );

  Future<Map<String, Object?>?> session(String id) async {
    final rows = await _db.query('sessions', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : rows.first;
  }

  /// Save the report on the phone so it opens offline later (PRD US-4.4).
  Future<void> saveReport(String sessionId, Map<String, dynamic> report) async {
    final s = (report['scores'] as Map?) ?? {};
    double? n(Object? v) => v == null ? null : (v as num).toDouble();
    await _db.update(
      'sessions',
      {
        'report_json': jsonEncode(report),
        'overall_score': n(s['overall']),
        'answer_score': n(s['answer']),
        'delivery_score': n(s['delivery']),
        'confidence_score': n(s['confidence']),
        'prompt_version': report['prompt_version'],
        'updated_at': _now(),
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  /// Retries kept per answer (PRD F5 AC5): the newest replaces the oldest.
  static const maxRetries = 3;

  /// Saves a retry under its original answer and returns the audio paths of retries that
  /// were dropped (the caller deletes those files).
  Future<List<String>> saveRetry({
    required String turnId,
    required String? audioPath,
    required String transcriptText,
    required Map<String, dynamic> result,
  }) async {
    final t = _now();
    await _db.insert('retries', {
      'id': _uuid.v4(),
      'turn_id': turnId,
      'created_at': t,
      'updated_at': t,
      'audio_path': audioPath,
      'transcript_text': transcriptText,
      'result_json': jsonEncode(result),
    });
    final rows = await _db.query('retries',
        where: 'turn_id = ?', whereArgs: [turnId], orderBy: 'created_at DESC');
    final dropped = rows.skip(maxRetries).toList();
    for (final r in dropped) {
      await _db.delete('retries', where: 'id = ?', whereArgs: [r['id']]);
    }
    return [for (final r in dropped) if (r['audio_path'] != null) r['audio_path'] as String];
  }

  /// Retries of one answer, newest first: the per-answer result object for each.
  Future<List<Map<String, dynamic>>> retriesOf(String turnId) async {
    final rows = await _db.query('retries',
        where: 'turn_id = ?', whereArgs: [turnId], orderBy: 'created_at DESC');
    return [
      for (final r in rows)
        {
          ...Map<String, dynamic>.from(jsonDecode(r['result_json'] as String) as Map),
          'retry_id': r['id'],
          'created_at': r['created_at'],
        },
    ];
  }

  /// The turn behind a report answer. Reports saved before answers carried their turn id
  /// are matched on the question text.
  Future<String?> turnIdFor(String sessionId, Map<String, dynamic> answer) async {
    final id = answer['id'] as String?;
    if (id != null) return id;
    final rows = await _db.query('turns', columns: ['id'],
        where: 'session_id = ? AND question_text = ?', whereArgs: [sessionId, answer['question']],
        orderBy: 'idx DESC', limit: 1);
    return rows.isEmpty ? null : rows.first['id'] as String;
  }

  /// Past interviews for History and Home, newest first (PRD F6 AC1). Interviews with no
  /// answers at all are left out. `focus` = the report's "Fix this first" text, if any.
  Future<List<SessionSummary>> history({int limit = 100}) async {
    final rows = await _db.rawQuery("""
      SELECT s.id, s.created_at, s.role, s.level, s.length_min, s.status, s.overall_score,
             s.report_json,
             (SELECT COUNT(*) FROM turns t WHERE t.session_id = s.id
                AND t.transcript_text IS NOT NULL AND TRIM(t.transcript_text) <> '') AS answers
      FROM sessions s ORDER BY s.created_at DESC LIMIT ?""", [limit]);
    return [
      for (final r in rows)
        if ((r['answers'] as int) > 0)
          SessionSummary(
            id: r['id'] as String,
            createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
            role: r['role'] as String,
            level: r['level'] as String,
            lengthMin: r['length_min'] as int,
            completed: r['status'] == 'completed',
            overall: (r['overall_score'] as num?)?.round(),
            answers: r['answers'] as int,
            focus: _focus(r['report_json'] as String?),
          ),
    ];
  }

  static String? _focus(String? reportJson) {
    if (reportJson == null) return null;
    try {
      final f = (jsonDecode(reportJson) as Map)['fix_first'];
      return f is Map ? f['text'] as String? : null;
    } catch (_) {
      return null;
    }
  }

  /// The answer's recording (relative path), or null if it was never saved or has been
  /// auto-deleted. For "Listen to your answer" in the report.
  Future<({String? path, bool deleted})> recordingOf(String turnId) async {
    final rows = await _db.query('turns', columns: ['audio_path', 'audio_deleted_at'],
        where: 'id = ?', whereArgs: [turnId]);
    if (rows.isEmpty || rows.first['audio_path'] == null) return (path: null, deleted: false);
    final deleted = rows.first['audio_deleted_at'] != null;
    return (path: deleted ? null : rows.first['audio_path'] as String, deleted: deleted);
  }

  /// Every interview id (for "Delete all history").
  Future<List<String>> allSessionIds() async =>
      [for (final r in await _db.query('sessions', columns: ['id'])) r['id'] as String];

  /// Deletes an interview: its turns and retries go with it (ON DELETE CASCADE). The
  /// recording files must be deleted first (RecordingCleaner.deleteSessionFiles).
  Future<void> deleteSession(String id) =>
      _db.delete('sessions', where: 'id = ?', whereArgs: [id]);

  Future<List<Map<String, Object?>>> turnsOf(String sessionId) =>
      _db.query('turns', where: 'session_id = ?', whereArgs: [sessionId], orderBy: 'idx');
}

class SessionSummary {
  const SessionSummary({
    required this.id,
    required this.createdAt,
    required this.role,
    required this.level,
    required this.lengthMin,
    required this.completed,
    required this.overall,
    required this.answers,
    this.focus,
  });
  final String id;
  final DateTime createdAt;
  final String role, level;
  final int lengthMin, answers;
  final bool completed;
  final int? overall; // null until the report is built
  final String? focus;
}
