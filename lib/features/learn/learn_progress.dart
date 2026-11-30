import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../app/providers.dart';
import 'learn_content.dart';

/// Highest level passed per track (Learn path). Saved on the phone in the settings table
/// (key "learn_progress"), so no database schema change.
class LearnProgress extends AsyncNotifier<Map<String, int>> {
  static const _key = 'learn_progress';

  @override
  Future<Map<String, int>> build() async {
    final db = await ref.watch(databaseProvider.future);
    final rows = await db.query('settings', where: 'key = ?', whereArgs: [_key]);
    if (rows.isEmpty) return {};
    return Map<String, int>.from(jsonDecode(rows.first['value'] as String) as Map);
  }

  Future<void> passed(String trackId, int level) async {
    final cur = Map<String, int>.from(state.value ?? await future);
    if ((cur[trackId] ?? 0) >= level) return;
    cur[trackId] = level;
    final db = await ref.read(databaseProvider.future);
    await db.insert('settings', {'key': _key, 'value': jsonEncode(cur)},
        conflictAlgorithm: ConflictAlgorithm.replace);
    state = AsyncData(cur);
  }
}

final learnProgressProvider =
    AsyncNotifierProvider<LearnProgress, Map<String, int>>(LearnProgress.new);

/// Did this attempt pass the level? Speech levels: none of the track's skills is "needs
/// work" (and reading accuracy >= 85% when reading). Answer levels: the level's score.
({bool passed, String why}) checkPass(Practice p, Map<String, dynamic> result) {
  if (p.kind == PracticeKind.answer) {
    final need = p.passScore ?? 55;
    final score = (result['answer_score'] as num?)?.round() ?? 0;
    return score >= need
        ? (passed: true, why: 'Answer score $score (needed $need).')
        : (passed: false, why: 'Answer score $score; you need $need to pass.');
  }
  // Timed voice levels must land inside the time window (owner: 60 s -> 50-70 s,
  // 30 s -> 25-35 s), measured from the first to the last word.
  if (p.kind == PracticeKind.speech && p.level > 0 && p.seconds != null &&
      p.format == ExerciseFormat.answer) {
    final w = timeWindow(p.seconds!);
    final dur = ((result['metrics'] as Map?)?['duration_s'] as num?)?.round();
    if (dur != null && (dur < w.min || dur > w.max)) {
      return (passed: false, why: 'Your answer was $dur s; this level needs ${w.min}–${w.max} s.');
    }
  }
  final items = [for (final i in (result['feedback'] as List? ?? const [])) i as Map];
  final focus = items.where((i) => p.track.focus.contains(i['key'])).toList();
  final reading = result['reading'] as Map?;
  final acc = (reading?['accuracy'] as num?)?.round();
  if (acc != null && acc < 85) {
    return (passed: false, why: 'Reading accuracy $acc%; read every word to pass (85%+).');
  }
  if (focus.isEmpty) {
    return acc != null
        ? (passed: true, why: 'Read accurately ($acc%).')
        : (passed: false, why: 'Not enough speech to judge this skill. Speak a little longer.');
  }
  final bad = focus.where((i) => i['status'] == 'work').toList();
  return bad.isEmpty
      ? (passed: true, why: '${p.track.title} on target.')
      : (passed: false, why: '${bad.first['label']} needs work: ${bad.first['value']}.');
}

/// The accepted answer length for a timed level: target ± one sixth
/// (60 s -> 50-70 s, 30 s -> 25-35 s, 45 s -> 38-52 s).
({int min, int max}) timeWindow(int seconds) {
  final tol = (seconds / 6).round();
  return (min: seconds - tol, max: seconds + tol);
}
