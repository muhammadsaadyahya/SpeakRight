import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/features/interview/turn_detector.dart';

const f = 32; // Silero v5 frame = 32 ms

/// Feed [ms] worth of frames at probability [p]; return all events.
List<TurnEvent> feed(TurnDetector d, double p, int ms) {
  final out = <TurnEvent>[];
  for (var t = 0; t < ms; t += f) {
    out.addAll(d.onFrame(p, frameMs: f));
    if (d.state == TurnState.ended) break;
  }
  return out;
}

void main() {
  test('thinking pause before speaking does not end the turn', () {
    final d = TurnDetector()..start();
    feed(d, 0.05, 5000); // 5 s of silence before the first word
    expect(d.state, TurnState.waitingForSpeech);
  });

  test('default silence is 3 s, adjustable 1-6 s', () {
    expect(const TurnDetectorConfig().silenceMs, 3000);
    expect(minSilenceMs, 1000);
    expect(maxSilenceMs, 6000);
  });

  test('arms after 1 s of speech, then 3 s (default) of silence ends the turn', () {
    final d = TurnDetector()..start();
    feed(d, 0.9, 1000);
    expect(d.state, TurnState.armed);
    feed(d, 0.05, 2900);
    expect(d.state, TurnState.armed); // not yet: a 2.9 s thinking pause survives
    feed(d, 0.05, 200);
    expect(d.state, TurnState.ended);
    expect(d.endReason, TurnEndReason.silence);
  });

  test("owner's measured pauses (up to 2.0 s) don't end a turn at the default", () {
    final d = TurnDetector()..start();
    feed(d, 0.9, 1500);
    for (final pause in [600, 1800, 1400, 2000, 1200]) {
      feed(d, 0.05, pause);
      feed(d, 0.9, 800);
    }
    expect(d.state, TurnState.armed);
  });

  test('6 s setting waits 6 s', () {
    final d = TurnDetector(const TurnDetectorConfig(silenceMs: 6000))..start();
    feed(d, 0.9, 1100);
    feed(d, 0.05, 5900);
    expect(d.state, TurnState.armed);
    feed(d, 0.05, 200);
    expect(d.endReason, TurnEndReason.silence);
  });

  test('short pause mid-answer resets the silence timer', () {
    final d = TurnDetector()..start();
    feed(d, 0.9, 1500);
    feed(d, 0.05, 1500); // 1.5 s pause
    feed(d, 0.9, 500); // speaking again
    feed(d, 0.05, 1500);
    expect(d.state, TurnState.armed);
  });

  test('silence setting is respected (1 s)', () {
    final d = TurnDetector(const TurnDetectorConfig(silenceMs: 1000))..start();
    feed(d, 0.9, 1100);
    feed(d, 0.05, 1050);
    expect(d.endReason, TurnEndReason.silence);
  });

  test('hysteresis: probability between thresholds keeps the previous state', () {
    final d = TurnDetector()..start();
    feed(d, 0.9, 1000);
    feed(d, 0.4, 4000); // between 0.35 and 0.5: still "speech"
    expect(d.state, TurnState.armed);
    feed(d, 0.2, 3100);
    expect(d.endReason, TurnEndReason.silence);
  });

  test('Done ends the turn immediately, even before arming', () {
    final d = TurnDetector()..start();
    feed(d, 0.9, 300);
    final evs = d.done();
    expect(evs.single.reason, TurnEndReason.done);
    expect(d.state, TurnState.ended);
  });

  test('20 s with no speech at all -> noAnswer', () {
    final d = TurnDetector()..start();
    final evs = feed(d, 0.0, 21000);
    expect(d.endReason, TurnEndReason.noAnswer);
    expect(evs.last.atMs, greaterThanOrEqualTo(20000));
  });

  test('20 s timer is cancelled by any speech, even a short sound under 1 s', () {
    final d = TurnDetector()..start();
    feed(d, 0.9, 300); // a cough / "umm": not enough to arm
    feed(d, 0.0, 30000);
    expect(d.state, TurnState.waitingForSpeech); // only Done or the cap end it now
    expect(d.endReason, isNull);
  });

  test('3-minute cap with a 15 s warning', () {
    final d = TurnDetector()..start();
    final evs = feed(d, 0.9, 181000);
    expect(evs.map((e) => e.type), contains(TurnEventType.nearMaxLength));
    final warn = evs.firstWhere((e) => e.type == TurnEventType.nearMaxLength);
    expect(warn.atMs, greaterThanOrEqualTo(165000));
    expect(d.endReason, TurnEndReason.maxLength);
  });

  test('frames after the end are ignored', () {
    final d = TurnDetector()..start();
    d.done();
    expect(d.onFrame(0.9, frameMs: f), isEmpty);
    expect(d.done(), isEmpty);
  });

  test('records speech regions in WAV time, with hysteresis', () {
    final d = TurnDetector()..start();
    feed(d, 0.05, 320); // 10 frames silence
    feed(d, 0.9, 1280); // 40 frames speech -> arms
    feed(d, 0.4, 64); // between thresholds: still speech
    feed(d, 0.05, 640); // pause
    feed(d, 0.9, 320); // speech, still open
    expect(d.speechRegions, [
      [320, 1664],
      [2304, 2624],
    ]);
  });

  test('a short answer (under 1 s of speech) still ends after a longer silence', () {
    final d = TurnDetector()..start(); // default 3 s silence
    feed(d, 0.9, 640); // "seven point five" ~0.6 s: not armed
    expect(d.state, TurnState.waitingForSpeech);
    feed(d, 0.05, 4500); // 4.5 s: still waiting (needs 3 + 2 s)
    expect(d.state, TurnState.waitingForSpeech);
    feed(d, 0.05, 640);
    expect(d.state, TurnState.ended);
    expect(d.endReason, TurnEndReason.silence);
  });

  test('a cough (under 0.5 s) never ends the turn on its own', () {
    final d = TurnDetector()..start();
    feed(d, 0.9, 320); // a 0.3 s cough
    feed(d, 0.05, 8000);
    expect(d.state, TurnState.waitingForSpeech);
  });

  test('Need time: silence and the 20 s prompt wait until it is turned off', () {
    final d = TurnDetector()..start();
    d.setHold(true);
    feed(d, 0.05, 25000); // 25 s of thinking: no "no answer"
    expect(d.state, TurnState.waitingForSpeech);
    feed(d, 0.9, 1500); // answer
    feed(d, 0.05, 6000); // long pause while holding
    expect(d.state, TurnState.waitingForSpeech);
    d.setHold(false); // back to normal: armed after the 1.5 s of speech
    expect(d.state, TurnState.armed);
    feed(d, 0.05, 3100);
    expect(d.state, TurnState.ended);
    expect(d.endReason, TurnEndReason.silence);
  });

  test('Done still works while Need time is on', () {
    final d = TurnDetector()..start();
    d.setHold(true);
    feed(d, 0.9, 500);
    d.done();
    expect(d.state, TurnState.ended);
  });
}
