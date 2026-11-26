# Week-1 spike: microphone, VAD and fillers

| | |
|---|---|
| **Status** | Ready to run on the phone. Results pending |
| **Gate** | If Silero VAD doesn't run on the phone, or can't work alongside recording, **stop and report** before building more (TRD §4.2) |
| **Related** | [TRD.md](TRD.md) §4.2–4.4, §10.3 |

## 1. What we're deciding

1. **Does `vad` (Silero v5, bundled model) run on my phone and give us the audio frames?** Week 1 builds on that.
2. **Which Android mic source?** Preference: `voiceRecognition` (automatic gain control truly off). **Rule:** use `voiceRecognition` if it passes tests 1 *and* 2, otherwise `voiceCommunication`. Also try `unprocessed` if the phone supports it.
3. **Noise suppression on or off for pitch?** Compare test 3 with NS on vs off.
4. **Do we need a pause after TTS before listening?** Test 4: 0 ms vs 300 ms.
5. **Does Whisper keep fillers with the filler prompt?** (≥ 80%)

Whatever the result: **volume scores are always relative to the speaker's own average within the answer** (trailing off, variation), never absolute dB, because phones and mic distance differ.

## 2. Setup (once)

1. Phone: Developer options → USB debugging (or Wireless debugging) on; connect it.
2. From the repo root: `flutter run` (debug build). On the home screen tap **Mic Lab (dev)**.
3. First Start asks for the microphone permission; allow it.
4. For the transcript parts: copy `backend/.env.example` to `backend/.env` and set `DEV_GROQ_API_KEY` (your own key; it never leaves the laptop except to Groq).

## 3. Test protocol

Do each test for **each source** (`voiceRecog`, `voiceComm`, and `unprocessed` if it starts without an error). Keep NS on and EC on unless stated. Quiet room unless stated. Hold the phone as you would in an interview.

| # | Mic Lab test | What to do | Pass |
|---|---|---|---|
| 1 | **Gain A** then **Gain B** | Same sentence: A at normal volume, B clearly quieter, same distance | Quiet take's median speech level ≥ **6 dB** lower (gain control would even them out) |
| 2 | **Noise** | Fan on. ~1-min answer with 2–3 thinking pauses. Don't tap Done | Ends by *silence*, within the silence setting + 0.7 s of your last word; not cut early (you judge); fan never kept it "speaking" |
| 3 | **Pitch** (NS on, then NS off) | Read the passage: questions rising, statements falling | Smooth contour (≤ 0.5 octave-type jumps/s); Whisper word error ≤ 10%; most endings detected right |
| 4 | **Echo tail** (wait 0 ms, then 300 ms) | Stay silent while TTS speaks and for 3 s after | No speech detected in the 3 s after TTS |

The 6 dB, 0.7 s, 0.5 jumps/s and 10% values are **proposed thresholds** for this spike. Change them if the data suggests better ones.

Also note in the results: phone model and Android version, whether each source started at all, `startListening` time.

## 4. Getting the files off the phone

Takes are saved in the app's private folder `app_flutter/mic_lab/` (a `.wav` + `.json` per take). Debug builds allow copying them with `run-as`. In **Git Bash** (not PowerShell, which corrupts binary output), from the repo root:

```bash
adb exec-out run-as io.github.muhammadsaadyahya.speakright tar -cf - app_flutter/mic_lab > mic_lab.tar
mkdir -p spike_data && tar -xf mic_lab.tar -C spike_data && rm mic_lab.tar
```

`spike_data/` is for local analysis only; don't commit recordings of your voice.

## 5. Analysing

```bash
cd backend
.venv/Scripts/python scripts/spike_mic_analyze.py ../spike_data/app_flutter/mic_lab --transcribe --out ../docs/SPIKE-week1-mic-results.md
```

`--transcribe` sends only the pitch takes to Groq. Without it, everything except word error and endings still runs.

**Filler test** (separate): record ~10 short answers *with* fillers (any recorder; Mic Lab "Free take" works), count fillers by ear, write `labels.csv` (`file,fillers`), then:

```bash
.venv/Scripts/python scripts/filler_test.py path/to/clips --out ../docs/SPIKE-week1-fillers.md
```

## 6. Findings so far (from package docs and source, before running)

| Question | Finding |
|---|---|
| Can `vad` give us the audio? | Yes. `onFrameProcessed` emits **every** frame (silence included) as doubles −1..1 with the speech probability; we write the WAV from these. No `record` dependency needed (`RecordConfig` is re-exported by `vad`) |
| Model without CDN? | Yes. A non-URL `baseAssetPath` loads from Flutter assets (`assets/vad/silero_vad_v5.onnx`, bundled, 2.3 MB) |
| Mic off during TTS? | `stopListening()` releases the mic; `pauseListening()` would NOT (it keeps recording). We use `stopListening()` |
| Restart cost between turns? | The model is kept loaded between `startListening` calls with the same settings; to be measured |
| Permission | `vad` only *checks*; we request via `permission_handler` first |
| **Opus on Android** | `record` can encode Opus only when **writing a file** (Android 10+), **not in streaming mode**, and `vad` needs streaming. So public-use Opus needs a separate encoder later (decided: choose after v1) |
| Call mode / speakerphone | Not used (needs `MODIFY_AUDIO_SETTINGS`, not declared). All sources run in normal audio mode, so `voiceCommunication` is tested without call mode |

## 6a. Laptop tests with downloaded audio (no phone)

To test Whisper and the analysis before the phone spike, we use **PodcastFillers**: hand-labelled "uh"/"um" timestamps (Zenodo `PodcastFillers.csv`, CC-NC licence, research only) matched to CC-BY 3.0 podcast clips from Hugging Face `ylacombe/podcast_fillers_processed`. The HF transcripts are Whisper-made, so they are *not* used as truth. Everything lives in git-ignored `spike_data/podcastfillers/`, with `ATTRIBUTION.md`.

```bash
cd backend
.venv/Scripts/python scripts/podcastfillers_prepare.py --csv ../spike_data/podcastfillers/PodcastFillers.csv --out ../spike_data/podcastfillers/clips --n 10
.venv/Scripts/python scripts/filler_test.py ../spike_data/podcastfillers/clips --out ../docs/SPIKE-week1-fillers-podcast.md
.venv/Scripts/python scripts/analyze_file.py ../spike_data/podcastfillers/clips/clip01.wav
```

- **Prepared:** 10 clips, 10 podcasts, 20–30 s each (the HF version caps clips at 30 s), **36 labelled fillers**.
- **Filler test:** count recall + **time-matched recall** (a detected filler within ±0.4 s of a labelled one). Labels may miss a few fillers (annotators labelled candidate events), so "extra" detections are listed for listening, not counted as errors. *Pending: needs `DEV_GROQ_API_KEY`.*
- **Pitch speed (measured):** pyin ≈ 22 s per 90 s of audio on this laptop, which fails the ≤ 5 s target; yin ≈ 0.5 s with matching values. See TRD §7.2; decision in week 3.
- **Limits:** podcast audio is studio/USB-mic speech, not a phone in a room, so these results say nothing about mic sources, gain control or VAD.

## 7. Results

Measured tables: [SPIKE-week1-mic-results.md](SPIKE-week1-mic-results.md) (run 1, 2026-11-26).

- **Phone:** Samsung Galaxy A15 (SM-A155F), Android 14 (API 34), arm64; wireless debugging.
- **VAD runs on device:** ✅ yes (gate passed). `startListening` 98–238 ms (median 121 ms).
- **Sources that start:** ✅ voiceRecognition ✅ voiceCommunication ✅ unprocessed (but far too quiet).
- **Test 1 (gain, loud-part p95 level):** voiceRecognition **6.3 dB drop ✅** (no hidden AGC). voiceCommunication: not measured (Gain A taken twice by mistake). unprocessed: −53 dBFS loud parts, VAD barely detects normal speech ❌. *Script fix:* the first metric (median of VAD speech frames) was biased in near-whispered takes; it now uses each take's 95th-percentile frame level.
- **Test 2 (noise, fan):** voiceRecognition ended after a real **2.0 s** pause (owner's other pauses 0.6–1.8 s), so the setting was too short, not the VAD. voiceCommunication **cut the turn while the owner was speaking**, twice (~16 s) ❌.
- **Test 3 (pitch):** smooth with NS on and off (σ 2.75 vs 2.58 st, range 8.3 vs 8.7 st). Whisper word error and endings pending (needs dev key).
- **Test 4 (echo tail):** clean at 0 ms and 300 ms ✅ (max speech probability 0.04).
- **New finding:** TTS end → first mic frame ≈ **0.65 s**, so first words could be lost if the mic starts after TTS.
- **Filler retention with prompt (PodcastFillers, 10 clips, 36 labelled fillers):** **83% ✅** (target ≥ 80%). **Without the prompt: 8%**, so the filler prompt is essential. Time-matched within 0.4 s: 61%; within 1 s: 30 of 35 detections. Most of the rest sit at clip boundaries (labels crossing the clip edge were excluded) or look like real unlabelled "uh"s. Full table: [SPIKE-week1-fillers-podcast.md](SPIKE-week1-fillers-podcast.md).
- **Whisper on the pitch passage (phone):** word error **0%** (NS off) / **8%** (NS on; "not ready" for "not really"). One take each, so not enough to judge NS.
- **Sentence endings:** Whisper returned the whole passage as **one segment**, so endings need punctuation alignment. With that, questions ↗ **5/6**, statements ↘ **0/6**. The method needs work in week 3 (see TRD §7.2).
- **Groq free-tier rate limit** was hit after ~20 calls in a row: test scripts space calls out and wait on HTTP 429.

**Week 1 status: ✅ complete.** Gate passed; mic, VAD, Whisper-filler decisions made. Known week-3 work: faster pitch (yin + voicing rule), sentence-ending method, sentence boundaries from punctuation.

**Decisions (owner, 2026-11-26):** source = **voiceRecognition (locked)** · NS = **on** · EC = **on** · TTS wait = **0 ms** · end-of-turn silence = **setting 1–6 s, default 3 s** · **mic open for the whole session**, frames discarded while TTS speaks (fallback: start mic ~0.7 s before TTS ends) · "speak now" = pulsing mic + haptic (default on), no beep · `record: ^6.1.2` declared only for `AudioInterruptionMode.none`.

### Run 2: 15-minute session test (mic always open) ✅ PASS
Mic Lab → **Session: mic always open**, voiceRecognition, NS on, EC on, silence 5.5 s (owner's choice for this run), haptic on. Laptop ran `scripts/phone_session_monitor.py` over Wi-Fi; phone not charging.

| Check | Result |
|---|---|
| Ran full length | 15.2 min, **33 turns**, no errors, no freezes |
| TTS end → first mic frame | **median 71 ms**, p95 103 ms, max 110 ms (was ≈ 650 ms when the mic started after TTS) |
| Resume after pause | 0–1 ms |
| First speech detected | as early as 64–256 ms after listening began, so immediate answers are caught |
| Turn endings | 32 by silence, 1 "no answer" (20 s without speaking) |
| Battery | 80% → 78% over ~15.5 min (**≈ 2 points**) |
| Temperature | 32.7 °C → 33.8 °C (**+1.1 °C**); owner: "slightly warm" |
| TTS volume | Normal by ear; **SpeakRight never held audio focus** (0 of all samples), so it can't duck the TTS |

**Conclusion:** the always-open mic design works on the A15. The fallback (start mic ~0.7 s before TTS ends) is **not needed**.
