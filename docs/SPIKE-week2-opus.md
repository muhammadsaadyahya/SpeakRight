# Week-2 check: WAV vs Opus on the same answers

9 real interview answers (Samsung A15, voiceRecognition). Opus encoded on the laptop with libsndfile; Whisper = Groq whisper-large-v3-turbo with the filler prompt.

| Answer | Length s | WAV KB | Opus KB (kbps) | Word diff | Fillers WAV/Opus | Timestamp diff ms | Pitch σ st WAV/Opus | Range st WAV/Opus |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 05e2a239 | 47 | 1483 | 168 (29) | 2.2% | 3 / 5 | 0 | 1.90 / 1.88 | 4.3 / 4.3 |
| 1cddc335 | 9 | 284 | 33 (29) | 0.0% | 0 / 0 | 10 | 1.39 / 3.18 | 4.7 / 4.6 |
| 5acd8dfa | 12 | 368 | 39 (27) | 5.6% | 1 / 2 | 10 | 1.10 / 1.10 | 2.8 / 2.8 |
| 694ed80d | 41 | 1278 | 140 (28) | 17.9% | 7 / 5 | 250 | 2.81 / 2.99 | 6.6 / 8.6 |
| 96068652 | 70 | 2184 | 233 (27) | 5.2% | 3 / 4 | 0 | 2.89 / 3.69 | 5.7 / 6.5 |
| b61a8c06 | 22 | 694 | 76 (28) | 0.0% | 1 / 1 | 0 | 2.82 / 3.71 | 4.4 / 5.0 |
| d45ba43a | 14 | 427 | 48 (29) | 3.1% | 0 / 0 | 0 | 3.77 / 3.76 | 6.1 / 6.3 |
| e69dd2d2 | 9 | 293 | 32 (28) | 16.7% | 0 / 0 | 0 | 5.98 / 5.96 | 18.8 / 18.8 |
| f59c24c8 | 7 | 204 | 21 (27) | 40.0% | 2 / 0 | 20 | 3.61 / 3.18 | 3.8 / 13.9 |

- **Size:** 7215 KB WAV → 789 KB Opus (**89% smaller**).
- ❌ Word difference between transcripts: mean **10.1%** (target < 2%).
- ❌ Filler counts within ±1 on every answer.
- ✅ Word timestamps: median shift 0 ms (target ≤ 50 ms).
- ❌ Pitch variation (σ) within 0.3 st on every answer.
- ❌ Pitch range within 0.9 st on every answer.

Sentence-ending direction is not compared here: that method is being reworked (TRD §7.2).

## Control: is the word difference Whisper's own randomness?
Same WAV transcribed twice: **8 of 9 identical**, mean 2.2% (all from one answer, `694ed80d`, which also varied WAV vs WAV). WAV vs Opus differed on **7 of 9**. So most of the difference is caused by **Opus at ~28 kbps**, not Whisper noise.

## Pitch vs Opus bitrate (offline, pyin, same 9 answers)

| libsndfile level | Median kbps | Size vs WAV | Worst σ change (st) | Worst range change (st) | Answers with σ within 0.3 st |
|---:|---:|---:|---:|---:|---:|
| 0.90 | 28 | −89% | 3.42 | 13.47 | 5/9 |
| 0.85 | 38 | −85% | 0.47 | 0.59 | 8/9 |
| 0.80 | 58 | −77% | 1.29 | 3.61 | 8/9 |
| 0.75 | 70 | −73% | 0.21 | 2.09 | 9/9 |
| 0.70 | 83 | −68% | 0.12 | 0.18 | 9/9 |

## Conclusion
- **Opus at the planned 24–32 kbps FAILS** (words, fillers and pitch all change). Timestamps were fine.
- Pitch survives only at **≈ 80 kbps**, which is still **≈ 68% smaller than WAV**. Whisper wasn't re-tested at that rate.
- **v1 is unaffected** (it uploads WAV). When choosing the phone's encoder after v1 (TRD O20), compare: Opus ≈ 80 kbps (re-test Whisper), lossless FLAC (≈ 50% smaller, no quality loss), or computing pitch on the phone so only Whisper needs the upload.
