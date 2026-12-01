import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../app/providers.dart';

/// How well you know one question or topic (computed from the latest attempts).
enum Mastery { notTried, weak, good, strong }

Mastery masteryOf(String? rating) => switch (rating) {
      'strong' => Mastery.strong,
      'good' => Mastery.good,
      'weak' => Mastery.weak,
      _ => Mastery.notTried,
    };

/// Latest result of one question.
class QuestionResult {
  const QuestionResult({required this.questionId, required this.depth, required this.score,
      required this.rating, required this.at});
  final String questionId, depth, rating;
  final double score;
  final DateTime at;
}

/// A topic's status: answered questions and the average of their latest scores.
class TopicMastery {
  const TopicMastery({required this.answered, required this.avgScore, required this.weakCount});
  final int answered, weakCount;
  final double avgScore;

  /// Same thresholds as the backend's per-answer rating (0.8 strong, 0.5 good).
  Mastery get level => answered == 0
      ? Mastery.notTried
      : avgScore >= 0.8
          ? Mastery.strong
          : avgScore >= 0.5
              ? Mastery.good
              : Mastery.weak;
}

/// Technical prep attempts (table topic_attempts, schema v2). Every spoken answer is one
/// row; "how well do I know this" always uses each question's LATEST attempt, so
/// practising again can move a topic from weak to strong.
class TechRepository {
  TechRepository(this._db);
  final Database _db;
  static const _uuid = Uuid();

  Future<void> saveAttempt({
    required String areaId,
    required String topicId,
    required String questionId,
    required String depth,
    required Map<String, dynamic> result,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.insert('topic_attempts', {
      'id': _uuid.v4(),
      'created_at': now,
      'updated_at': now,
      'area_id': areaId,
      'topic_id': topicId,
      'question_id': questionId,
      'depth': depth,
      'score': (result['score'] as num?)?.toDouble() ?? 0,
      'rating': result['rating'] as String? ?? 'weak',
      'transcript_text': result['transcript'] as String?,
      'result_json': jsonEncode(result),
    });
  }

  /// Latest attempt per question of one topic, keyed by question id.
  Future<Map<String, QuestionResult>> latestForTopic(String areaId, String topicId) async {
    final rows = await _db.rawQuery('''
SELECT question_id, depth, score, rating, MAX(created_at) AS at
FROM topic_attempts WHERE area_id = ? AND topic_id = ?
GROUP BY question_id''', [areaId, topicId]);
    return {for (final r in rows) r['question_id'] as String: _result(r)};
  }

  /// The saved result of a question's latest attempt (to show it again).
  Future<Map<String, dynamic>?> lastResult(String areaId, String topicId, String questionId) async {
    final rows = await _db.query('topic_attempts',
        columns: ['result_json'],
        where: 'area_id = ? AND topic_id = ? AND question_id = ?',
        whereArgs: [areaId, topicId, questionId],
        orderBy: 'created_at DESC',
        limit: 1);
    final j = rows.isEmpty ? null : rows.first['result_json'] as String?;
    return j == null ? null : Map<String, dynamic>.from(jsonDecode(j) as Map);
  }

  /// Status of every practised topic in an area, keyed by topic id.
  Future<Map<String, TopicMastery>> areaMastery(String areaId) async {
    // SQLite: with MAX(), the other columns come from the row that has the max (latest).
    final rows = await _db.rawQuery('''
SELECT topic_id, COUNT(*) AS answered, AVG(score) AS avg_score,
       SUM(CASE WHEN rating = 'weak' THEN 1 ELSE 0 END) AS weak
FROM (SELECT topic_id, question_id, score, rating, MAX(created_at)
      FROM topic_attempts WHERE area_id = ? GROUP BY topic_id, question_id)
GROUP BY topic_id''', [areaId]);
    return {
      for (final r in rows)
        r['topic_id'] as String: TopicMastery(
          answered: (r['answered'] as num).toInt(),
          avgScore: (r['avg_score'] as num).toDouble(),
          weakCount: (r['weak'] as num).toInt(),
        ),
    };
  }

  /// Questions whose latest attempt was weak, across an area: (topicId, questionId).
  Future<List<({String topicId, String questionId})>> weakQuestions(String areaId) async {
    final rows = await _db.rawQuery('''
SELECT topic_id, question_id, rating, MAX(created_at) AS at
FROM topic_attempts WHERE area_id = ? GROUP BY topic_id, question_id''', [areaId]);
    return [
      for (final r in rows)
        if (r['rating'] == 'weak') (topicId: r['topic_id'] as String, questionId: r['question_id'] as String),
    ];
  }

  QuestionResult _result(Map<String, Object?> r) => QuestionResult(
        questionId: r['question_id'] as String,
        depth: r['depth'] as String,
        score: (r['score'] as num).toDouble(),
        rating: r['rating'] as String,
        at: DateTime.fromMillisecondsSinceEpoch((r['at'] as num).toInt()),
      );
}

final techRepositoryProvider = FutureProvider<TechRepository>(
    (ref) async => TechRepository(await ref.watch(databaseProvider.future)));
