/// Decides when the user's answer is over (TRD §4.2, PRD US-3.2).
///
/// It's fed one Silero VAD speech probability per audio frame (32 ms for
/// Silero v5) and keeps time by counting frames, not by reading the clock.
/// That makes it fully deterministic, so unit tests can feed it a scripted
/// sequence of probabilities.
///
/// States:
///   waitingForSpeech --(cumulative speech >= armAfter, 1 s)--> armed
///   armed --(silence >= silence setting, 1-6 s, default 3 s)--> ended(silence)
///   any listening state --(done() | maxAnswer, 3 min)--> ended
///   waitingForSpeech --(noAnswerTimeout, 20 s, with NO speech at all)--> ended(noAnswer)
///
/// The 20 s "repeat the question?" timer only runs until the first speech
/// frame. After that, only the silence rule, Done or the 3-min cap end a turn.
library;

enum TurnState { idle, waitingForSpeech, armed, ended }

enum TurnEndReason { silence, done, maxLength, noAnswer }

enum TurnEventType { firstSpeech, armed, nearMaxLength, ended }

class TurnEvent {
  const TurnEvent(this.type, this.atMs, {this.reason});
  final TurnEventType type;
  final int atMs; // ms since start()
  final TurnEndReason? reason;

  @override
  String toString() =>
      '${type.name}${reason != null ? '(${reason!.name})' : ''}@${atMs}ms';
}

/// End-of-turn silence is a USER SETTING (1-6 s), never hardcoded elsewhere.
/// Recommended default 3 s: in the week-1 phone test the owner's natural
/// thinking pauses were 0.6-1.8 s, and a 2 s rule cut a turn short.
const int minSilenceMs = 1000;
const int maxSilenceMs = 6000;
const int defaultSilenceMs = 3000;

class TurnDetectorConfig {
  const TurnDetectorConfig({
    this.positiveThreshold = 0.5,
    this.negativeThreshold = 0.35,
    this.armAfterMs = 1000,
    this.silenceMs = defaultSilenceMs,
    this.noAnswerTimeoutMs = 20000,
    this.maxAnswerMs = 180000,
    this.nearMaxWarningMs = 15000,
    this.shortAnswerMinSpeechMs = 500,
    this.shortAnswerExtraSilenceMs = 2000,
  });

  /// Probability >= this counts as speech (Silero's usual default).
  final double positiveThreshold;

  /// Probability < this counts as silence. In between, the previous state is
  /// kept ("hysteresis"), so a probability hovering around 0.5 doesn't flicker.
  final double negativeThreshold;

  final int armAfterMs;
  final int silenceMs; // user setting minSilenceMs..maxSilenceMs
  final int noAnswerTimeoutMs;
  final int maxAnswerMs;
  final int nearMaxWarningMs; // "15 s left" warning before the cap

  /// Short answers (owner report 2026-11-30: "7.5 degrees" never ended): with at least
  /// this much speech but less than [armAfterMs], the turn still ends after a LONGER
  /// silence (silenceMs + [shortAnswerExtraSilenceMs]). Coughs stay below the minimum.
  final int shortAnswerMinSpeechMs;
  final int shortAnswerExtraSilenceMs;

  TurnDetectorConfig copyWith({int? silenceMs, int? maxAnswerMs}) =>
      TurnDetectorConfig(
        positiveThreshold: positiveThreshold,
        negativeThreshold: negativeThreshold,
        armAfterMs: armAfterMs,
        silenceMs: silenceMs ?? this.silenceMs,
        noAnswerTimeoutMs: noAnswerTimeoutMs,
        maxAnswerMs: maxAnswerMs ?? this.maxAnswerMs,
        nearMaxWarningMs: nearMaxWarningMs,
        shortAnswerMinSpeechMs: shortAnswerMinSpeechMs,
        shortAnswerExtraSilenceMs: shortAnswerExtraSilenceMs,
      );
}

class TurnDetector {
  TurnDetector([this.config = const TurnDetectorConfig()]);

  final TurnDetectorConfig config;

  TurnState _state = TurnState.idle;
  bool _inSpeech = false;
  bool _heardAnySpeech = false;
  bool _warnedNearMax = false;
  int _elapsedMs = 0;
  int _speechMs = 0;
  int _silenceRunMs = 0;
  // "Need time" (owner request 2026-11-30: the interview rushes while I think): while on,
  // silence never ends the turn and the 20 s no-answer prompt waits. Done and the
  // 3-minute cap still work.
  bool _hold = false;
  TurnEndReason? _endReason;
  final List<TurnEvent> events = [];
  final List<(int, int)> _regions = [];
  int? _regionStartMs;

  /// Where Silero heard speech, as [startMs, endMs] from the start of this answer's WAV
  /// (every frame is written to the WAV, so elapsed time = WAV time). The backend uses
  /// these to put Whisper's word timestamps on the real silences (TRD §7.1).
  List<List<int>> get speechRegions => [
        for (final r in _regions) [r.$1, r.$2],
        if (_regionStartMs != null) [_regionStartMs!, _elapsedMs],
      ];

  TurnState get state => _state;
  TurnEndReason? get endReason => _endReason;
  int get elapsedMs => _elapsedMs;
  int get speechMs => _speechMs;
  bool get inSpeech => _inSpeech;
  bool get onHold => _hold;

  /// Turn "Need time" on or off. Turning it off starts the silence count from zero.
  void setHold(bool on) {
    if (!isListening) return;
    _hold = on;
    _silenceRunMs = 0;
    if (!on && _state == TurnState.waitingForSpeech && _speechMs >= config.armAfterMs) {
      _state = TurnState.armed;
    }
  }

  bool get isListening =>
      _state == TurnState.waitingForSpeech || _state == TurnState.armed;

  void start() {
    _state = TurnState.waitingForSpeech;
    _inSpeech = false;
    _heardAnySpeech = false;
    _warnedNearMax = false;
    _elapsedMs = 0;
    _speechMs = 0;
    _silenceRunMs = 0;
    _hold = false;
    _endReason = null;
    events.clear();
    _regions.clear();
    _regionStartMs = null;
  }

  /// Feed one VAD frame. Returns the events this frame caused (often none).
  List<TurnEvent> onFrame(double speechProbability, {required int frameMs}) {
    if (!isListening) return const [];
    final out = <TurnEvent>[];
    _elapsedMs += frameMs;

    final wasInSpeech = _inSpeech;
    if (speechProbability >= config.positiveThreshold) {
      _inSpeech = true;
    } else if (speechProbability < config.negativeThreshold) {
      _inSpeech = false;
    }
    if (_inSpeech && !wasInSpeech) {
      _regionStartMs = _elapsedMs - frameMs; // this frame is speech
    } else if (!_inSpeech && wasInSpeech && _regionStartMs != null) {
      _regions.add((_regionStartMs!, _elapsedMs - frameMs));
      _regionStartMs = null;
    }

    if (_inSpeech && !_heardAnySpeech) {
      _heardAnySpeech = true;
      out.add(_event(TurnEventType.firstSpeech));
    }

    if (_hold) {
      if (_inSpeech) _speechMs += frameMs;
      _silenceRunMs = 0;
    } else if (_state == TurnState.waitingForSpeech) {
      if (_inSpeech) {
        _speechMs += frameMs;
        _silenceRunMs = 0;
        if (_speechMs >= config.armAfterMs) {
          _state = TurnState.armed;
          _silenceRunMs = 0;
          out.add(_event(TurnEventType.armed));
        }
      } else if (!_heardAnySpeech && _elapsedMs >= config.noAnswerTimeoutMs) {
        out.add(_end(TurnEndReason.noAnswer));
        return _record(out);
      } else if (_heardAnySpeech) {
        _silenceRunMs += frameMs;
        if (_speechMs >= config.shortAnswerMinSpeechMs &&
            _silenceRunMs >= config.silenceMs + config.shortAnswerExtraSilenceMs) {
          out.add(_end(TurnEndReason.silence)); // a short answer, e.g. "7.5 degrees"
          return _record(out);
        }
      }
    } else if (_state == TurnState.armed) {
      if (_inSpeech) {
        _speechMs += frameMs;
        _silenceRunMs = 0;
      } else {
        _silenceRunMs += frameMs;
        if (_silenceRunMs >= config.silenceMs) {
          out.add(_end(TurnEndReason.silence));
          return _record(out);
        }
      }
    }

    if (!_warnedNearMax &&
        _elapsedMs >= config.maxAnswerMs - config.nearMaxWarningMs) {
      _warnedNearMax = true;
      out.add(_event(TurnEventType.nearMaxLength));
    }
    if (_elapsedMs >= config.maxAnswerMs) {
      out.add(_end(TurnEndReason.maxLength));
    }
    return _record(out);
  }

  /// The user tapped Done. Ends the turn immediately.
  List<TurnEvent> done() {
    if (!isListening) return const [];
    return _record([_end(TurnEndReason.done)]);
  }

  TurnEvent _event(TurnEventType t) => TurnEvent(t, _elapsedMs);

  TurnEvent _end(TurnEndReason reason) {
    _state = TurnState.ended;
    _endReason = reason;
    return TurnEvent(TurnEventType.ended, _elapsedMs, reason: reason);
  }

  List<TurnEvent> _record(List<TurnEvent> out) {
    events.addAll(out);
    return out;
  }
}
