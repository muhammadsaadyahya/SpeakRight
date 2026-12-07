import 'package:flutter_test/flutter_test.dart';
import 'package:speakright/core/stt/device_stt.dart';

Duration ms(int v) => Duration(milliseconds: v);

void main() {
  test('Whisper tokens become words with times; special tokens and annotations are dropped', () {
    final t = transcriptJson([
      SttSegment(' Um, I would', ms(0), ms(1500), [
        SttToken('[_BEG_]', ms(0), ms(0)),
        SttToken(' Um', ms(0), ms(250)),
        SttToken(',', ms(250), ms(300)),
        SttToken(' I', ms(500), ms(600)),
        SttToken(' would', ms(600), ms(900)),
        SttToken(' [', ms(900), ms(950)),
        SttToken('BLANK_AUDIO', ms(950), ms(1000)),
        SttToken(']', ms(1000), ms(1100)),
        SttToken('[_TT_75]', ms(1500), ms(1500)),
      ]),
      SttSegment(' index it.', ms(2000), ms(3000), [
        SttToken(' index', ms(2000), ms(2400)),
        SttToken(' it', ms(2400), ms(2600)),
        SttToken('.', ms(2600), ms(2700)),
      ]),
    ], 3.2);
    expect(t['text'], 'Um, I would index it.');
    final words = t['words'] as List;
    expect(words.map((w) => w['text']), ['Um,', 'I', 'would', 'index', 'it.']);
    expect(words.first['start'], 0.0);
    expect(words.first['end'], 0.3); // the comma token extends the word
    expect((t['segments'] as List).length, 2); // phrase segments, NOT one per word
    expect(t['duration_s'], 3.2);
  });

  test('a silent recording gives an empty transcript', () {
    final t = transcriptJson([
      SttSegment(' [BLANK_AUDIO]', ms(0), ms(1000), [
        SttToken(' [', ms(0), ms(100)),
        SttToken('BLANK_AUDIO', ms(100), ms(800)),
        SttToken(']', ms(800), ms(900)),
      ]),
    ], 1.0);
    expect(t['text'], '');
    expect(t['words'], isEmpty);
  });
}
