# Week-1 mic spike: measured results

Takes analysed: 14

## Timing
- `startListening` time: median 121 ms, max 236 ms (14 takes)
- TTS end → first mic frame: median 656 ms

## 1. Gain test (pass: quiet ≥ 6 dB lower)

| Config | Normal (p95 dB) | Quiet (p95 dB) | Drop dB | Result |
|---|---:|---:|---:|---|
| unprocessed · NS on · EC on | -53.2 | -58.3 | 5.1 | FAIL ❌ (gain control likely) |
| voiceCommunication · NS on · EC on | - | - | - | needs both takes |
| voiceRecognition · NS on · EC on | -37.0 | -43.3 | 6.3 | PASS ✅ |

## 2. Noise test (pass: ended by silence ≤ setting + 700 ms after last speech)

| Config | Length s | End reason | Extra ms | Speech frames | Auto check | Early cut? |
|---|---:|---|---:|---:|---|---|
| voiceRecognition · NS on · EC on | 46.6 | silence | 48 | 43% | PASS ✅ | _you: ended early? y/n_ |
| voiceCommunication · NS on · EC on | 16.5 | silence | 16 | 44% | PASS ✅ | _you: ended early? y/n_ |
| voiceCommunication · NS on · EC on | 16.4 | silence | 28 | 40% | PASS ✅ | _you: ended early? y/n_ |

## 3. Pitch / transcript

| Config | Voiced | Median Hz | σ semitones | Range st (p5–p95) | Jumps/s (smooth) | Word error | Endings right |
|---|---:|---:|---:|---:|---|---:|---:|
| voiceRecognition · NS on · EC on | 56% | 197 | 2.75 | 8.3 | 0.33 PASS ✅ | 8% | 0/1 |
| voiceRecognition · NS off · EC on | 50% | 194 | 2.58 | 8.7 | 0.00 PASS ✅ | 0% | 0/1 |

## 4. Echo tail after TTS

| Config | Wait ms | Max speech prob (1st s) | First 300 ms vs floor dB | Result |
|---|---:|---:|---:|---|
| voiceRecognition · NS on · EC on | 0 | 0.04 | +5.4 | PASS ✅ |
| voiceRecognition · NS on · EC on | 300 | 0.04 | -2.8 | PASS ✅ |
