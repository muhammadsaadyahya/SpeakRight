import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/api/api_client.dart';
import '../../core/db/session_repository.dart';

/// Background acoustic analysis (TRD §4.1, week-3 decision "pyin in the background").
///
/// Right after each turn, the answer's WAV goes to /v1/analysis/acoustic (pitch, volume,
/// trailing off, experimental endings; ~22 s per 90 s answer on the dev laptop) while the
/// user is already answering the next question. Jobs run ONE AT A TIME so the laptop's
/// CPU isn't flooded, and the queue outlives the interview screen so the report can wait
/// for the last one.
class AnalysisQueue {
  AnalysisQueue(this._api, this._repo);

  final Future<ApiClient> Function() _api;
  final Future<SessionRepository> Function() _repo;
  final Map<String, Future<void>> _tail = {}; // session id -> last job in its chain

  void add({
    required String sessionId,
    required String turnId,
    required String wavPath,
    required Map<String, dynamic> transcript,
  }) {
    final prev = _tail[sessionId] ?? Future<void>.value();
    _tail[sessionId] = prev.then((_) async {
      try {
        final api = await _api();
        final result = await api.analyseAcoustic(wavPath: wavPath, transcript: transcript);
        await (await _repo()).setTurnAcoustic(turnId, jsonEncode(result));
      } catch (e) {
        // Not fatal: the report still works without pitch/volume for this answer.
        debugPrint('acoustic analysis failed for a turn: ${e.runtimeType}');
      }
    });
  }

  /// Completes when every analysis queued for [sessionId] has finished.
  Future<void> done(String sessionId) => _tail[sessionId] ?? Future<void>.value();

  /// Completes when every queued analysis (all sessions) has finished.
  Future<void> idle() => Future.wait(_tail.values);
}

final analysisQueueProvider = Provider<AnalysisQueue>((ref) => AnalysisQueue(
      () => ref.read(apiClientProvider.future),
      () => ref.read(sessionRepositoryProvider.future),
    ));
