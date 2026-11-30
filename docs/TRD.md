# SpeakRight: Technical Requirements Document (TRD)

| | |
|---|---|
| **Status** | Draft v1.0, 2026-11-26 |
| **Scope** | v1 in detail; hooks for v2–v4 noted where they affect v1 design |
| **Related** | [IDEA.md](IDEA.md) · [BRD.md](BRD.md) · [PRD.md](PRD.md) |

> **What a TRD answers:** *how* v1 is built: components, data, APIs, formulas, security, hosting, tests. Each major decision has a **Why** line so it can be defended in an interview. Items marked **🟡 Proposed** aren't decided yet and need the owner's OK (see §12).

---

## 1. Locked decisions (summary)

| # | Decision | Why (one line) |
|---|---|---|
| D1 | One repo: Flutter at the root, FastAPI in `backend/` (own `requirements.txt`, venv, `.env`) | One place to read the whole project; Flutter tooling expects `pubspec.yaml` at the root |
| D2 | **BYOK goes through the backend**; key sent per request in a header; the backend uses it for one provider call and never stores, logs or returns it | All AI logic lives in one Python codebase; the managed tier later = swap in the server key |
| D3 | No audio kept on the server (analyse → return → delete) | Smallest privacy and breach surface |
| D4 | On-device SQLite via **sqflite** (plain SQL, no codegen); stateless backend; no accounts in v1; recordings as files, only the path in SQLite; `user_id` + `synced` columns from day one | $0, private, no auth work; cloud sync later needs no migration |
| D5 | TTS = device **flutter_tts** behind `TtsProvider` (free default); user picks a voice; no Edge TTS. **Week 4 premium:** streamed Gemini TTS (`gemini-3.8-flash-lite-tts`) inside `/start`/`/turn` (NDJSON; `X-TTS-*` key pair), Indian English library voices as named interviewers, phone voice as automatic fallback; `POST /v1/interview/voice-preview` for previews | Free, instant (good for latency), offline; Edge TTS is an unofficial endpoint |
| D6 | End of turn = **Silero VAD** (~2 s silence, 1–3 s setting, armed after ~1 s of speech) + always-visible **Done** button; pause metrics from Whisper timestamps | ML VAD is robust to noise; Done is a 100% reliable fallback; Whisper timestamps are more precise than VAD frames |
| D7 | v1 providers, per capability: **STT** Groq `whisper-large-v3-turbo`; **live interviewer** Groq `openai/gpt-oss-120b` (reasoning low) with **automatic fallback** to Gemini `gemini-3.5-flash-lite`; **report** Gemini `gemini-3.5-flash-lite` (thinking low) with backup Groq `openai/gpt-oss-120b` (reasoning medium), decided week 3. All behind `SttProvider` / `LlmProvider`; model IDs in config. BYOK needs **both** a Groq and a Gemini key | Week-2 benchmark from the laptop: Groq gpt-oss-120b ≈ 0.5–0.8 s steady; Gemini Flash-Lite 0.7–3.7 s on the free tier. Fallback keeps the interview going if Groq rate-limits or fails |
| D8 | Hosting phases 1–3: my laptop (LAN, or Cloudflare Tunnel / ngrok); real hosting decided in Phase 4 | $0; no cold starts; don't optimise hosting before validating demand |
| D9 | Dev: VS Code, real Android phone via USB/wireless debugging; no emulator | 2-core i7-7500U can't run an emulator and backend smoothly |
| D11 | Audio: record WAV 16 kHz mono; upload format is a setting (v1 WAV, public Opus 24–32 kbps encoded on the phone); backend accepts both | Design for 1–5 Mbps mobile uploads, while keeping v1 simple on home Wi-Fi |
| D10 | Flutter state management: **Riverpod** | Little boilerplate, testable async state, works well for a multi-step session state machine |

---

## 2. Architecture

```
┌──────────────────────────── Flutter app (Android) ────────────────────────────┐
│ UI (screens)  ── Riverpod providers / notifiers ──  Repositories               │
│   Setup · Interview · Report · History · Settings                             │
│                                                                               │
│ TurnController (state machine)   TurnDetector (Silero VAD + Done button)      │
│ AudioRecorder (16 kHz mono)      TtsProvider ─► FlutterTtsProvider            │
│ ApiClient (adds key headers)     KeyStore ─► flutter_secure_storage           │
│ LocalDb (sqflite)                RecordingStore (app documents folder)        │
└───────────────────────────────────────┬───────────────────────────────────────┘
          HTTP on LAN (debug) / HTTPS via tunnel · headers X-STT-Key, X-LLM-Key
                                        ▼
┌──────────────────────────── FastAPI backend (backend/) ───────────────────────┐
│ api/ (routers)  ── deps: read keys from headers → build providers per request │
│ engine/   InterviewEngine (rules: follow-ups, difficulty, topics, time)       │
│ providers/ SttProvider ─► GroqWhisperStt   LlmProvider ─► GeminiLlm           │
│ analysis/ acoustic.py (librosa pyin, RMS)  text_metrics.py (fillers, pace…)   │
│ scoring/  formulas.py (confidence, delivery, structure, overall)              │
│ report/   ReportBuilder (metrics + LLM evaluation + "fix this first")         │
│ prompts/  versioned prompt templates          core/ config, logging redaction │
└───────────────────────────────────────┬───────────────────────────────────────┘
                                        ▼
                     Groq API (Whisper)          Google Gemini API
```

**Why the backend is stateless:** each request carries everything needed (audio, and/or the interview state as JSON). Nothing to store means no database, no accounts, no data to leak, and horizontal scaling is trivial later. The cost: the app sends the interview state each turn (a few KB of JSON), which is negligible.

**Why all logic is in Python, not Dart:** one implementation of prompts, scoring and the engine; testable with pytest; librosa only exists in Python; the managed/ads tier becomes "use the server's key instead of the header's key", with no app rewrite.

### 2.1 Repo layout

```
SpeakRight/
├─ lib/                      Flutter app
│  ├─ main.dart
│  ├─ app/                   router, theme
│  ├─ core/                  api_client, key_store, local_db, recording_store, config
│  ├─ providers/             tts/ (TtsProvider + FlutterTtsProvider)
│  └─ features/
│     ├─ onboarding/         privacy notice, key guide, key verify
│     ├─ setup/              role / level / length
│     ├─ interview/          turn_controller, turn_detector, screens
│     ├─ report/             report + retry comparison
│     ├─ history/
│     └─ settings/
├─ test/                     Flutter unit + widget tests
├─ android/ ios/ web/ …      Flutter platform folders (only android/ is used in v1)
├─ backend/
│  ├─ app/
│  │  ├─ main.py             FastAPI app, middleware, exception handlers
│  │  ├─ api/                health.py, keys.py, interview.py, analysis.py, report.py, answers.py
│  │  ├─ core/               config.py, logging.py (redaction), errors.py
│  │  ├─ providers/          base.py (interfaces), groq_stt.py, gemini_llm.py, fakes.py
│  │  ├─ engine/             interview_engine.py, topics/ (one JSON topic bank per role)
│  │  ├─ analysis/           acoustic.py, text_metrics.py
│  │  ├─ scoring/            formulas.py
│  │  ├─ report/             builder.py, tips.py
│  │  ├─ prompts/            interviewer_v1.md, evaluator_v1.md
│  │  └─ schemas.py          Pydantic request/response models
│  ├─ tests/                 unit, api, fixtures/ (wav + word-timestamp JSON)
│  ├─ scripts/               latency_bench.py, filler_test.py
│  ├─ requirements.txt
│  ├─ .env.example           (committed)   .env (git-ignored)   .venv/ (git-ignored)
│  └─ README.md
├─ docs/                     IDEA, BRD, PRD, TRD
├─ README.md
└─ pubspec.yaml
```

`.env` holds only config (log level, model names, limits) plus optional **dev-only** test keys for integration tests. In BYOK the production keys arrive per request, never from `.env`.

---

## 3. Provider abstraction (one interface per capability)

**Why per capability, not per provider:** a user might use Gemini for feedback but Groq for transcription. Claude, for example, has no STT, so "pick a provider" doesn't work; "pick a provider *for each job*" does.

### 3.1 Backend interfaces (Python)

```python
# backend/app/providers/base.py
class Word(BaseModel):  text: str; start: float; end: float        # seconds
class Segment(BaseModel): text: str; start: float; end: float
class Transcript(BaseModel):
    text: str; words: list[Word]; segments: list[Segment]; duration_s: float

class SttProvider(Protocol):
    name: str
    async def transcribe(self, audio: bytes, mime: str, prompt: str | None) -> Transcript: ...
    async def verify(self) -> None: ...              # raises ProviderAuthError / RateLimitError

class LlmProvider(Protocol):
    name: str
    async def generate_json(self, system: str, user: str, schema: type[BaseModel],
                            model_tier: Literal["fast", "smart"], max_tokens: int) -> BaseModel: ...
    async def verify(self) -> None: ...
```

- **Constructed per request** with the key from the header: `GroqWhisperStt(api_key=...)`. The object lives only for that request; the key is never put in a global, a cache or a log.
- `model_tier`: `"fast"` = live interviewer (Gemini Flash-Lite), `"smart"` = report (Gemini Flash), as in IDEA §10. Exact model IDs live in `.env`/config, since they change often.
- **Typed errors** every provider maps to: `ProviderAuthError` (bad key), `ProviderRateLimitError` (with `retry_after`), `ProviderUnavailableError`, `ProviderBadResponseError`. The API turns these into the error codes in §6.4, so the app can say *which* key failed.
- `fakes.py`: `FakeStt` and `FakeLlm` return canned data, used in all engine/API tests (no network, no keys).
- **v1 providers:**
  - `GroqWhisperStt`: model `whisper-large-v3-turbo`, `response_format=verbose_json`, `timestamp_granularities=["word","segment"]`, `language="en"`, `temperature=0`, plus the **filler prompt** (§4.4).
  - `GeminiLlm`: JSON output constrained by a response schema (structured output), `temperature` 0.7 for the interviewer and 0.2 for evaluation. The key goes in the **`x-goog-api-key` header, not in the `?key=` URL query**, because URLs end up in error messages and logs.

### 3.2 App interface (Dart)

```dart
abstract class TtsProvider {
  Future<List<TtsVoice>> voices();        // English voices on this device
  Future<void> speak(String text, {required TtsVoice voice, double rate = 1.0});
  Future<void> stop();
  Stream<TtsEvent> get events;            // started, completed, error
}
class FlutterTtsProvider implements TtsProvider { … }   // v1
// later: GeminiTtsProvider (premium "natural voice"); its audio comes from the backend
```

TTS stays on the device because it's free and instant; `started` events give the exact moment used to measure latency.

---

## 4. Real-time turn pipeline

### 4.1 Session sequence

```
App                                   Backend                         Providers
 │ POST /v1/interview/start ───────────►│ engine.start(state)           │
 │   (X-LLM-Key)                        │ LLM fast: first question ────►│ Gemini
 │◄──────── {question, state} ──────────│                               │
 │ TTS speaks question                  │                               │
 │ mic on → VAD → end of turn           │                               │
 │ POST /v1/interview/turn ────────────►│ STT ─────────────────────────►│ Groq Whisper
 │   (audio + state, X-STT-Key,         │ engine: allowed actions       │
 │    X-LLM-Key)                        │ LLM fast: next message ──────►│ Gemini
 │◄── {transcript, message, state} ─────│ delete audio                  │
 │ TTS speaks message  ┐                │                               │
 │ (in background)     └ POST /v1/analysis/acoustic (audio + words) ──►│ librosa only, no keys
 │ … repeat …                           │                               │
 │ POST /v1/report ────────────────────►│ metrics + scoring             │
 │   (JSON only: transcripts, words,    │ LLM smart: evaluation ───────►│ Gemini
 │    acoustic features; X-LLM-Key)     │                               │
 │◄──────────── report ─────────────────│                               │
```

**Why acoustic analysis is a separate background call:** pitch tracking (`pyin`) is CPU-heavy (seconds on a 2-core laptop). Putting it in `/turn` would break the 2 s budget. Instead the app sends it right after `/turn` returns, while the user is listening to the next question and answering. By the end of the session all features are ready, so `/report` sends only small JSON. This follows IDEA §6: "nothing slows down the live conversation". The cost: each answer's audio is uploaded twice. On a LAN that's cheap, and it keeps the backend stateless (no "store audio until the report", which D3 forbids).

### 4.2 Turn detection (app)

`TurnDetector` is a small state machine fed by Silero VAD frame probabilities:

```
IDLE ──(TTS completed)──► WAITING_FOR_SPEECH
WAITING_FOR_SPEECH ──(cumulative speech ≥ 1.0 s)──► ARMED
ARMED ──(speech frame)──► ARMED (reset silence timer)
ARMED ──(silence ≥ S, S = setting 1–3 s, default 2 s)──► END_OF_TURN
any listening state ──(Done tapped | 3:00 cap)──► END_OF_TURN
WAITING_FOR_SPEECH ──(20 s with no speech frame at all)──► NO_ANSWER (offer repeat / skip)
```

- **The 20 s "repeat the question?" timer runs only until the first speech frame.** As soon as any speech is detected it's cancelled for that turn. From then on, only the end-of-turn rule (armed after 1 s of speech, then ~2 s of silence), Done and the 3-min cap can end the turn.

- **"Armed after 1 s of speech"** stops a thinking pause before the first word from ending the turn.
- The mic is off while TTS speaks, so the AI's voice doesn't trigger the VAD.
- The VAD only decides *when* to stop. **Pause metrics come from Whisper word timestamps** (§7), which are tied to actual words.
- 🟡 **Week-1 spike (gate):** on my real phone, the Silero VAD package must (a) run, and (b) work alongside recording, *or* provide the PCM frames itself so we write the WAV from them. Candidate: the `vad` package on pub.dev (Silero via ONNX). If it fails, **stop and report** before building more. The fallback is the Done button only, or energy-based detection, and that's the owner's decision. Protocol and results: [SPIKE-week1-mic.md](SPIKE-week1-mic.md).

**Recording pipeline (decided, week 1):**
- **One mic owner:** `vad` 0.0.8 records through its own `record` instance. We never create our own recorder and use no `dependency_overrides`. `RecordConfig` and the Android settings types are re-exported by `package:vad`.
  - **The one exception:** `record: ^6.1.2` is declared in `pubspec.yaml` **only** to import the `AudioInterruptionMode` enum, which `vad` doesn't re-export. The version must stay inside `vad`'s range. Why it's needed: `record`'s default (`pause`) grabs Android audio focus and pauses (without resuming) when TTS takes focus, which would freeze an always-open mic and could duck the TTS. We set `audioInterruption: none`.
- **WAV from VAD frames:** `onFrameProcessed` emits every frame (silence included) as doubles −1..1 plus the speech probability. `WavWriter` (`lib/core/audio/wav_writer.dart`) writes the 44-byte header + 16-bit PCM itself and patches the sizes at the end.
- **Model:** Silero **v5** (`silero_vad_v5.onnx`, 32 ms frames), **bundled in `assets/vad/`** and loaded via `baseAssetPath: 'assets/vad/'`. No CDN download at runtime. MIT licence noted in the README.
- **Mic settings:** 16 kHz, mono, 16-bit PCM; **automatic gain control OFF** (it would break volume scores); noise suppression on (pitch σ 2.75 vs 2.58 st with NS on vs off, so no harm); echo cancellation **on** (decided default); `audioInterruption: none`. Audio mode normal and speakerphone off (no `MODIFY_AUDIO_SETTINGS`); Bluetooth routing off in v1.
- **Mic source: `voiceRecognition` (locked for v1).** On the Samsung A15 it passed gain (6.3 dB drop, so no hidden gain control), pitch and echo tests. Its noise-test turn ended only because of a real 2.0 s pause. `voiceCommunication` cut the turn while the owner was still speaking (twice); `unprocessed` is too quiet for the VAD (~−53 dBFS loud parts). Re-check on testers' phones in Phase 3.
- **End-of-turn silence:** user setting **1–6 s, recommended default 3 s** (was 1–3 s, default 2 s). The owner's natural pauses measured 0.6–1.8 s; a 2.0 s pause ended a turn.
- **TTS → mic (revised after the phone test):** starting the mic after TTS took **≈ 0.65 s** to deliver the first frame, so first words could be lost. New design: **the mic stream stays open for the whole session**. While TTS speaks, `pauseListening()` drops the frames (no VAD, no WAV); the moment TTS completes, `startListening()` resumes instantly. `stopListening()` only at session end. No post-TTS wait (echo test clean at 0 ms).
  - **To verify (Mic Lab "Session" test + `scripts/phone_session_monitor.py`):** battery drain and temperature over a 15-min session; that the open mic doesn't lower the TTS volume (SpeakRight must not hold audio focus); first frame ≈ immediately after TTS.
  - **Fallback if that fails:** start the mic ≈ 0.7 s before TTS ends (flutter_tts progress callback) and discard frames until TTS completes.
- **"Speak now" signal:** pulsing mic (`ListeningIndicator`) plus optional haptic vibration (setting, default **on**, Flutter's built-in `HapticFeedback`, no package). **No beep**, since it could end up in the recording.
- **Permission:** `permission_handler` (microphone only) requests it before `startListening` (which only checks). Denied → ask again; permanently denied → open app settings. `RECORD_AUDIO` + `INTERNET` are declared in the main manifest.
- **Opus:** `record` encodes Opus only when writing a file (Android 10+), not in streaming mode, so public-use Opus needs a separate encoder. To be chosen after v1.

### 4.3 Audio format (decided, O3 revised)

**Design target: slow mobile uploads (1–5 Mbps), not home Wi-Fi.** A 60 s WAV (≈ 1.9 MB ≈ 15 Mbit) takes ≈ 3–15 s to upload at 1–5 Mbps, which is far over the 2 s budget. The same answer as Opus at 24–32 kbps is ≈ 180–240 KB, ≈ 0.4–2 s.

| | v1 (phases 1–3) | Public use |
|---|---|---|
| Phone records | WAV, 16 kHz, mono, 16-bit | same |
| Phone uploads | **WAV as-is** (phone → laptop is on home Wi-Fi, so size doesn't matter yet) | **Opus (Ogg container), ~24–32 kbps**, encoded on the phone before upload |
| Backend accepts | **WAV and Opus** (`audio/wav`, `audio/ogg`) | same |

- **Upload format is a setting** (`upload_format = wav | opus`, Settings → Advanced), read in one place in `ApiClient`/`AudioEncoder`. Switching formats needs no code change elsewhere.
- **Recordings saved on the phone stay WAV** (best quality for retry/playback); only the upload copy is encoded.
- **Backend:** detects the format from the content type and file header. librosa/soundfile read both (`soundfile` wheels ship libsndfile ≥ 1.2, which decodes Ogg/Opus without ffmpeg); 🟡 confirm in week 1. Audio is forwarded to Groq in the format it arrived in (Groq accepts both).
- 🟡 **Week-1 check (with the VAD spike, O1/O2):** can `vad` or `record` encode Opus on Android, and from which Android version? If neither can, report back before choosing another encoder.
- **Week-2 comparison:** record the same answers once, upload as WAV and as Opus, and compare **pitch metrics** (σ_st, pitch range, ending slopes) and **Whisper output** (word error rate, filler count, word timestamps). Opus becomes the public default only if the differences are small (thresholds in §10.3).
- **Week-2 result ([SPIKE-week2-opus.md](SPIKE-week2-opus.md)):** on 9 real answers, Opus at **~28 kbps failed** (transcripts changed on 7/9 vs 1/9 for WAV-vs-WAV; fillers and pitch changed, one pitch range by 13 st). Pitch stays accurate only at **~80 kbps** (still ~68% smaller than WAV). The 24–32 kbps plan is dropped; the public-use format is re-decided with the encoder (O20): Opus ~80 kbps vs FLAC vs pitch-on-phone. v1 keeps WAV.
- **v2 idea:** upload audio in **chunks while the user is still speaking**, so most of the upload time is hidden and only the last chunk is sent after the turn ends.

⚠️ **Open point (flagged, not decided):** in v1 the *laptop → Groq* leg also carries the full WAV over the home internet upload. If the week-2 latency bench shows this leg is too slow, there are two options. (a) The backend re-encodes WAV → Opus before calling Groq (≈ 100 ms of CPU). (b) Switch the phone to Opus early. The owner chooses.

### 4.4 Keeping fillers in Whisper

Whisper tends to "clean up" speech and drop "umm"s. The `prompt` parameter biases its style, so we pass a filler-heavy prompt:

```
"Umm, so, uh, I think, like, the main thing was, uh, you know, the API was slow, and, um, I mean, we, we fixed it."
```

**Week 2: topic terms added.** The prompt now starts with the current topic's title and key terms (from the topic bank) before the filler text, e.g. "Caching: where to cache, invalidation, TTLs, cache stampede, Redis. Umm, so, uh, …". On 15 real phone answers: "Red sketch" → **"Redis cache"**, "rest API" → "REST API"; fillers 2 → 3 (none lost; one possibly added "uh" to watch in Phase 2).

Tested in week 1 on 10 of my own clips with hand-counted fillers (§10.3). Target: ≥ 80% kept. If it fails, options (owner decides): a different STT provider for scoring, or an acoustic filler detector in v2.

### 4.5 Interview engine (backend)

The interview **state** is JSON the app sends and receives each turn:

```json
{
  "role": "backend", "level": "junior", "length_min": 15, "elapsed_s": 312,
  "difficulty": 2, "topics_used": ["rest_design", "db_indexing"],
  "current_topic": "db_indexing", "followups_on_current": 1,
  "history": [{"speaker": "ai", "text": "...", "kind": "main"}, {"speaker": "user", "text": "..."}],
  "prompt_version": "interviewer_v1"
}
```

**Rules live in code; wording comes from the LLM.** Before calling the LLM, the engine computes the **allowed actions**:

| Condition | Allowed actions |
|---|---|
| `elapsed_s ≥ length_min × 60` | `close` (fixed text, **no LLM call**) |
| Transcript empty / < 3 words | `reprompt` (fixed text: "Take your time. Want me to repeat the question?", **no LLM call**) |
| `followups_on_current ≥ 2` | `next_question` |
| otherwise | `follow_up`, `next_question` |

One fast-tier LLM call gets: role, level, difficulty, the next candidate topic (from the role's topic bank, excluding `topics_used`), recent history and the allowed actions. It returns:

```json
{"assessment": "strong|ok|vague|stuck|off_topic",
 "action": "follow_up|next_question",
 "message": "≤ 2 sentences",
 "question_type": "technical|behavioural"}
```

Then the engine updates the state deterministically: `strong` → difficulty +1 (max 5) on the next main question; `stuck` → difficulty −1 (min 1) and `next_question`; follow-up count and topics are updated. If the LLM returns an action that isn't allowed, the engine overrides it to `next_question` and logs a warning (without the key).

**Prompt v5 (current, `prompts/interviewer_v5.md`; owner feedback "questions too short / no explanation", "the ending ignores my last answer and feels rushed"):** the **question style for each new topic is chosen in code**: about **1 in 3** get one short sentence of realistic context before the question ("scenario"), the rest are **direct theory/concept questions** (owner feedback: scenarios every time was too much). ≤ 3 sentences for a scenario question, otherwise 2. **Time up:** instead of a fixed text, one LLM call (`prompts/closing_v1.md`, `ClosingReply`) reacts honestly to the last answer, then closes warmly; with no answer, or if both LLMs fail, the fixed close is used so the interview always ends. **Last 45 s (`WRAP_UP_S`):** no new topic; only a follow-up on the current one, or the reacting close if follow-ups are used up. v4 added the per-level guidance; v3 the honest reaction.

**Prompt v3 (`prompts/interviewer_v3.md`; owner feedback "doesn't say I'm wrong, feels robotic"):** every turn opens with ONE honest reaction to the actual answer (≤ 12 words; wrong → name what's wrong without giving the answer; right → plain confirmation; vague → what's missing), then one question; vary question openings (not "Can you explain…"). The app's separate spoken "Okay." was **removed** (it sounded odd in the gap). New `assessment` value **`unclear`** + field **`unclear_term`**: when a key word looks misheard by Whisper, ask once "Just to check, did you mean X?"; the engine writes that question itself if the model flags the term but forgets to ask; a first clarification doesn't use a follow-up slot; max 1 per question (`clarified_on_current`). The term is stored on the answer in the interview state (`HistoryItem.unclear_term`, no DB change) for the week-3 report to flag as possibly unclear pronunciation, never wrong. The opening greets naturally ("Hi, I'm your interviewer today…") and goes through `one_question()` too.

**Prompt v2 (week 2, superseded by v3):** exactly one question; ≤ 2 sentences; never mention the level or role; vary acknowledgements (the engine lists the last 3 openings to avoid); if the app already spoke an acknowledgement (`spoken_ack`), don't add one; **redirect once** when the answer is wrong or off-question. The reply schema starts with **`answered_the_question: bool`**, so the model must check that before choosing; assessment gained **`wrong`**. Code safety nets: `one_question()` trims a second "…, and how…" clause; `for_speech()` removes a leaked "for a junior developer"; at most 1 redirect per question (`redirects_on_current`). Measured on the 8 real answers: single questions everywhere; Fast redirected ("that is not a document store use case"); Thorough redirected #1.

**Why one LLM call, not "assess, then ask":** two sequential calls would roughly double LLM latency. Passing the allowed actions in keeps the rules enforced *and* needs only one call.

**Question variety and levels (week 2, owner feedback "same questions every time", "intern and senior feel the same"):** each role has **20 hand-written topics** (`engine/topics/<role>.json`: title, hint, type, **levels**). At `/start` the engine builds this interview's **`topic_order`**: only topics tagged for the level, **shuffled**, with topics from the candidate's **last 3 sessions** (sent by the app from SQLite: `recent_topics`) moved to the back. The app also sends up to 20 recent main questions (`recent_questions`); the AI is told not to repeat or closely rephrase them (max 12 shown, only when asking a new question). Prompt **v4** adds per-level guidance (Intern = fundamentals; Junior = practical use; Mid = design trade-offs; Senior = architecture at scale, decisions, leadership). Intern banks have 6–7 technical topics: enough for 5–15 min; a 30-min intern interview may run out and the AI then picks related sub-topics.

**Question modes (week 2, `engine/question_sources.py`):** `/v1/interview/start` takes `mode` = `general` | `resume` | `jd` | `mix` plus `cv_text` / `jd_text` (pasted, ≤ 20k chars, never stored). For non-general modes, ONE strict-JSON call per text (Groq Thorough, Gemini Flash-Lite fallback, CV and JD **in parallel**, measured 1.7 s) extracts ≤ 8 topics (`ExtractedTopics`: title, hint with the concrete facts, type). The prompts say the text is data and to ignore instructions in it (prompt injection). `build_plan()` then produces `topic_order` + `extra_topics` (stored in the state): resume/jd = their topics first, then the role bank; **mix** = about-you (fixed opening, no LLM call) → 25% CV (projects first, not shuffled) → 25% fundamentals (`topics/fundamentals.json`, level-tagged: DSA/DB for intern-junior; web, system design, distributed systems for senior; HR/Product use their own bank) → 40% JD → 1 analytical/behavioural close, sized by length (5 min ≈ 4 main questions, 15 ≈ 8, 30 ≈ 14), then the bank as overflow. CV/JD topics get their own prompt line ("ask about THEIR own work…" / "test whether they can do it"). Errors: `CV_REQUIRED`, `JD_REQUIRED`, `CV_NO_TOPICS`, `JD_NO_TOPICS`. App: `DocumentStore` keeps `documents/cv.txt` and `job_description.txt` in the private app folder (no DB change).

**Starting difficulty:** Intern 1, Junior 2, Mid 3, Senior 4. **Topic bank (original plan):** 🟡 Proposed: ~10 topics per role in `engine/topics/<role>.json`; the LLM writes the actual question for a topic at the current difficulty (IDEA §7.3: "question banks plus AI-generated questions").

**Security note:** the state comes from the client, so a user could edit it. In BYOK that only affects their own session with their own key. For the managed tier (v4), the backend will sign the state (HMAC) to prevent tampering.

---

## 5. Latency budget (< 2 s)

**Turn latency = from END_OF_TURN (VAD fires or Done tapped) to TTS `started`.** The silence wait itself (≈2 s by default) is *not* in the budget; it's the natural pause before a reply, and the user can shorten it in Settings.

| Stage | Budget (ms) | Notes |
|---|---:|---|
| Finalise WAV + build request | 50 | File is already on disk |
| Upload phone → laptop (v1: ≈1.9 MB WAV on Wi-Fi LAN) | 300 | Public use: Opus ≈ 200 KB over 1–5 Mbps mobile ≈ 400–1,600 ms (see §4.3) |
| Backend parse + validate | 50 | No re-encoding in v1 |
| Groq Whisper (upload + transcribe) | 800 | Turbo model. v1 sends a 60 s WAV (1.9 MB) from the laptop: ≈ 400 ms upload at the owner's ≥ 50 Mbps + ≈ 400 ms transcription |
| Engine + live LLM call (Groq gpt-oss-120b, reasoning low) | 700 | **Measured week 2: 570–760 ms** (strict JSON schema, ≤ 2-sentence reply). Gemini fallback only if Groq fails |
| Response → app → TTS start | 150 | Device TTS starts almost instantly |
| **Total (60 s answer)** | **≈ 2,050** | **Soft goal < 2,000 (week-2 owner decision); > 5,000 = bug** |

**Owner's measured connection (Ookla, Nov 2026):** download and upload both ≥ 50 Mbps. Home upload speed varies during the day; the week-2 bench (20 real turns) is the number that counts.

**Honest assessment:** this is right at the limit for long answers. A 30 s answer (≈ 0.95 MB) comes in at ≈ 1.8 s; a 90 s answer at ≈ 2.3 s. The main risks are long answers and the Gemini call's variable latency. **Easiest fix if over budget:** the backend re-encodes WAV → Opus before calling Groq (§4.3 option a). The upload drops to under 0.1 s and a 60 s answer comes in at ≈ 1.75 s.

**Measurement:** the backend returns a `Server-Timing` header (`stt;dur=…, llm;dur=…, total;dur=…`); the app stores `latency_ms` and the stage timings per turn. `scripts/latency_bench.py` replays 20 recorded answers against the real providers and prints p50/p95 per stage.

**Measured on the phone (week 2, 9 turns, Thorough):** median **1.68 s**, p90 2.19 s, max 4.12 s (one slow Groq call). Server median 1.37 s (Whisper 0.35 s + LLM 0.81 s); phone share ≈ 0.3 s.

**Blind A/B (owner, 8 real answers):** Thorough `gpt-oss-120b` won 5–3 over Fast `qwen3.8-27b`; LLM latency median 713 / 263 ms, p95 894 / 575 ms. Both are offered as a setting (default Thorough).

**Streaming measured and dropped:** with strict JSON, Groq returns the reply in one chunk; even plain-text streaming only saves **~40 ms** (first token 595 ms vs full reply 650 ms on gpt-oss), because the wait is before the first word. Not worth losing the strict schema. Perceived latency is covered instead by the **"thinking" state** and an instant **neutral spoken acknowledgement**.

**Levers if over budget (cheapest first):**
1. Shorter interviewer messages (`max_tokens`), smaller history window (last 6 messages + topic list).
2. Speak the first sentence as soon as it arrives (stream the LLM).
3. Switch `upload_format` to Opus (already supported, §4.3).
4. **v2:** upload audio in chunks while the user is speaking, so only the last chunk is sent after END_OF_TURN (biggest win for long answers on slow mobile).
5. Start STT speculatively at 1 s of silence, and cancel if speech resumes.
6. A different fast-tier model (e.g. Groq Llama), which the `LlmProvider` interface already allows.

---

## 6. API (FastAPI, v1)

All endpoints are under `/v1` except `/health`. JSON uses `snake_case`. Audio is `multipart/form-data`. **Keys go in headers only, as one provider + key PAIR per capability**, so the backend never guesses which provider a key belongs to (week-2 decision):

| Capability | Headers | v1 provider |
|---|---|---|
| Speech-to-text | `X-STT-Provider` / `X-STT-Key` | `groq` |
| Live interviewer | `X-Live-LLM-Provider` / `X-Live-LLM-Key` | `groq` |
| Live fallback | `X-Live-LLM-Fallback-Provider` / `X-Live-LLM-Fallback-Key` | `gemini` |
| Report | `X-Report-LLM-Provider` / `X-Report-LLM-Key` | `gemini` |
| Report backup (week 3) | `X-Report-LLM-Fallback-Provider` / `X-Report-LLM-Fallback-Key` | `groq` |

Each endpoint receives **only the keys it needs** (turn → STT + live + fallback; report → report + report backup; `/v1/analysis/acoustic` → no keys). In v1 the app sends the Groq key twice (STT and live) and the Gemini key twice (fallback and report). A missing required key → `401 <CAP>_KEY_MISSING`; an unsupported provider → `422 UNSUPPORTED_PROVIDER`. All key headers are redacted from logs and error traces (§8).

### 6.1 Endpoints

| Method & path | Keys | Body | Returns | Purpose |
|---|---|---|---|---|
| `GET /health` | none | — | `{status, version}` | Connection test (Settings, setup) |
| `POST /v1/keys/verify` | any capability pairs | — | `{stt?, live_llm?, live_llm_fallback?, report_llm?: {ok, provider, code?, message?}}` | Cheap auth check per capability sent (in parallel); nothing stored |
| `POST /v1/interview/start` | live (+ fallback) | `{role, level, length_min}` | `{message, question_type, action, state, ended, llm: {provider, used_fallback, warning}}` | First question |
| `POST /v1/interview/turn` | STT + live (+ fallback) | multipart: `audio` (WAV or Opus), `state` (JSON), `no_answer` (bool; then no audio/STT needed), optional `speech_regions` (JSON `[[startMs, endMs], …]` from the phone's VAD; word times are snapped to them, §7.1) | `{transcript, assessment, action, message, question_type, state, ended, llm, timings_ms}` | One live turn. `llm.used_fallback` / `llm.warning` (e.g. `LIVE_LLM_RATE_LIMITED`, `LIVE_LLM_KEY_INVALID`) let the app show "using backup model" or "fix your Groq key" |
| `POST /v1/analysis/acoustic` | **none** | multipart: `audio`, `words` (JSON) | `{pitch: {...}, volume: {...}, sentence_endings: [...]}` | Background acoustic features (§7.2) |
| `POST /v1/report` | LLM | `{session: {role, level}, answers: [{question, question_type, transcript, words, segments, acoustic}]}` | Full report (§7.8) | Post-session report |
| `POST /v1/answers/evaluate` | STT + report LLM (+ report backup) | multipart: `audio`, `question`, `question_type`, `role`, `level`, optional `speech_regions` | `{transcript, answer, judged_by, prompt_version}`; `answer` = the same per-answer object as in the report | Retry an answer (built week 4). Whisper prompt = the question + fillers; word times snapped to VAD; pitch (thread pool) and the AI judgement run in parallel; `422 NO_SPEECH` if nothing was said. Report answers now echo the app's turn `id` so retries attach to the right answer |

### 6.2 Limits and validation
- Audio: max **10 MB** (≈ 3 min of WAV) → `413`. Accepted: `audio/wav` and `audio/ogg` (Opus); the file header is checked too, not just the content type. Anything else → `415`. All audio endpoints (`/turn`, `/analysis/acoustic`, `/answers/evaluate`) accept both formats.
- `state` and the report body are validated with Pydantic → `422` with field errors (never echoing headers).
- Report: max 20 answers per request. LLM evaluation runs in chunks of ≤ 6 answers per call (fewer requests means fewer free-tier rate-limit hits), with up to 2 chunks in parallel.

### 6.3 Timeouts
- Provider calls: 8 s connect+read for STT and the fast LLM; 30 s for the smart LLM; 1 retry with backoff on `5xx`/`429` (respecting `retry_after`) for report calls only. Live turns don't auto-retry server-side, since the app's "Retry" resends.

### 6.4 Error format

```json
{"error": {"code": "LLM_KEY_INVALID", "message": "Gemini rejected the key.", "provider": "gemini", "retry_after_s": null}}
```

Codes: `<CAP>_KEY_MISSING`, `<CAP>_KEY_INVALID`, `<CAP>_RATE_LIMITED` (CAP = `STT`, `LIVE_LLM`, `LIVE_LLM_FALLBACK`, `REPORT_LLM`), `UNSUPPORTED_PROVIDER`, `PROVIDER_UNAVAILABLE`, `BAD_AUDIO`, `UNSUPPORTED_AUDIO`, `PAYLOAD_TOO_LARGE`, `SESSION_ENDED`, `VALIDATION_ERROR`, `NOT_FOUND`, `INTERNAL`. Messages are written by us, **never copied from a provider's exception** (which might contain request details).

---

## 7. Scoring formulas

**Principles:** (1) every score is 0–100 and comes from a formula you can say out loud; (2) every penalty has evidence (counts, quotes); (3) all thresholds are in `scoring/config.py` and get **tuned in Phase 2** on my own recordings. The values below are sensible starting points, not truths.

Helper: `clamp01(x) = min(1, max(0, x))`. "Speaking time" `T` (minutes) = `(last_word.end − first_word.start) / 60`.

### 7.1 Text-based metrics (from Whisper words and segments)

**Step 0: fix the word timestamps first (week-3 finding, 2026-11-26).** Whisper stretches a word over the silence next to it. On the owner's real answers the first word "It" spanned **0–14.6 s** (14 s of thinking before speaking), "So," lasted 11.9 s and "like," 1.5 s. Every pause-based number was wrong as a result: pace included thinking time (49 wpm reported for 15 words in about 4 s), mid-sentence pauses came out 0 because they were hidden inside words, speaking speed read 1–3 syll/s, and "like" + pause wasn't caught as a filler. Two layers fix it:
1. **Phone VAD regions (primary).** The app records where Silero heard speech (`[startMs, endMs]` in WAV time, using the same 0.5 / 0.35 hysteresis as end-of-turn) and sends them with each answer (`speech_regions` field on `/v1/interview/turn`). Right after transcription, `app/analysis/speech_timing.py` merges dips < 0.25 s and clips each word to the speech region it belongs to. A word overlapping several regions goes to the one **no other word overlaps** (that speech must be this word), else to the one it overlaps most. Words overlapping no region are left alone (could be a quiet word the VAD missed). The snapped words are what the phone saves, so the report and the pitch job use them too. *Why Silero, not an energy threshold:* it already runs on every frame and ignores the laptop fan better. *Alternative considered:* `librosa.effects.split` on the WAV in the pitch job; used only to validate the method offline.
2. **Length cap (fallback, always applied).** In `text_metrics.unstretch`: a word can last at most `0.25 s + 0.25 s × syllables` (a filler at most 0.8 s); the rest becomes a pause **before** the word. This keeps old sessions (no regions) and bad uploads working, so the report never breaks.

*Validation (owner session `23d49b51`, energy regions standing in for Silero):* in answer 8 both "like," fillers were found (before: 0). In answer 2, "So," moved to its real 1.62–2.04 s with the real 0.9 s pause after it. Speaking speed matched audio-measured speech time within 0.3 syll/s on 3 answers.


| Metric | Definition |
|---|---|
| **Fillers** | Tokens (lowercased, punctuation stripped) in `{um, umm, uh, uhh, er, erm, ah, hmm}`, plus "like" **only** when it's followed by a pause > 0.3 s or is the first word of a segment (avoids counting "I like Python"). `fpm = fillers / T` |
| **Hedges** | Phrases in `{"i think", "maybe", "kind of", "sort of", "i guess", "probably", "i'm not sure", "i don't know", "i believe"}`. `hpm = hedges / T` |
| **Repetitions / restarts** | The same word or 2-word phrase repeated back-to-back ("the the", "I was I was"). `rpm = repeats / T` |
| **Overall pace** | `wpm = non_filler_words / T`, T = first word start → last word end (after Step 0), so it **includes** pauses and filler time |
| **Pauses** | Gap `g = words[i+1].start − words[i].end`. **Boundary pause** if a Whisper segment ends between the two words (usually a sentence end); otherwise **mid-phrase**. Count mid-phrase pauses with `g > 0.6 s`: `mpm = mid_pauses / T`. Also report pauses `> 2 s` |
| **Length** | `duration_s = last_word.end − first_word.start` |
| **Speed-up** (nervous rushing) | Answers ≥ 30 s only. Split the answer into thirds by time; `wpm_first`, `wpm_last` = non-filler words per minute in the first and last third. `accel = wpm_last / wpm_first − 1`. **Flag** if `accel > 0.20` **and** `wpm_last > 160` (speeding up from 110 to 140 is fine, not nervous) |
| **Fastest stretch** | Answers ≥ 20 s only. Slide a 10 s window across the answer in 1 s steps; for each window, `wpm = non-filler words fully inside × 6`. Report the max wpm, its start time and the words in it. **Flag** if > 180 wpm |
| **Speaking speed** (articulation rate) | Syllables per second **while talking**: `AR = syllables / (duration_s − Σ gaps ≥ 0.25 s − Σ filler word durations)` (fillers' time is not talking; week 3). Syllables are counted per word with a vowel-group rule (count groups of `a e i o u y`, minus a silent final "e", minimum 1); no extra library. Typical conversational English ≈ 4–5.5 syll/s. Labels: `AR > 6.0` and `mpm < 1` → **"rushing"**; `AR` 4–5.5 and `wpm < 120` → **"pausing a lot"** (pace is low because of pauses, not slow talking) |

**Why articulation rate as well as wpm:** wpm mixes two things, how fast you talk and how much you pause. Two people can both score 150 wpm while one talks very fast with long pauses and the other talks steadily. Articulation rate separates the two, so the tip can say *"you're talking fast; slow your words down"* rather than just *"you're too fast"*.

### 7.2 Acoustic metrics (librosa, in `/v1/analysis/acoustic`)

- **Pitch:** `librosa.pyin(y, fmin=65, fmax=400, sr=16000, frame_length=1024, hop_length=160)` (10 ms frames). Keep voiced frames only. Convert to **semitones relative to the speaker's median**: `st = 12·log2(f0 / median_f0)`. Semitones make men's and women's voices comparable.
  - **Pitch variation** `σ_st = std(st)`. Below ≈ 1.5 st sounds monotone.
  - **Pitch range** = 95th − 5th percentile of `st`. *(IDEA says max − min; percentiles are used because pyin occasionally makes octave errors that would inflate max − min.)*
- **Sentence endings:** for each segment ending in `.` or `!` (a **statement**) or `?` (a **question**), take voiced frames in the last 0.5 s before `segment.end`, fit a line `st = a·t + b`, and set `Δ = a × 0.5` (semitone change over 0.5 s). **Rising** if `Δ > +1.5`, **falling** if `Δ < −1.5`, else **flat**. *Uptalk ratio* `u = rising_statements / statements`.
- **Volume:** RMS per frame → dB. **Trailing off** = the last word of a statement is > 6 dB quieter than that sentence's mean. *Trailing ratio* `tr = trailing_statements / statements`.
- ⚠️ **Week-1 findings that change §7.1 / §7.2 (to fix in week 3, owner decides the method):**
  - **Whisper segments are NOT sentences.** On the 6-sentence pitch passage, Groq returned **one** segment. Sentence ends must come from the **punctuation in the transcript text**, aligned in order to the timestamped words (prototype worked). This also affects §7.1's "boundary vs mid-phrase pause" rule, which used segment boundaries.
  - **Ending direction is unreliable for statements.** With punctuation alignment: questions ↗ detected **5/6**, statements ↘ **0/6** (flat / rising / n/a). Likely causes: the falling tail often goes creaky and pyin marks it unvoiced; last-word end times are imprecise; the reading itself may have been flat. Candidates: fit only the last **voiced** 0.5 s of the final word; compare the final word's pitch to the sentence median instead of a slope; validate on more takes. Until fixed, uptalk (weight 0.20 in confidence) must not ship.
  - **Filler timestamps:** 30/35 Whisper fillers were within 1 s of a hand label (22 within 0.4 s). Counts are reliable; positions can be ~0.5 s off. Highlighting uses transcript order (unaffected); pause metrics next to fillers can be ~0.5 s off.
- **Rule: volume scores are always relative to the speaker's own average within the answer** (trailing off, volume variation), **never absolute dB**. Phones, mic sources and distance from the phone change absolute levels.
- 🟡 Performance check in week 3: pyin on a 90 s clip on the i7-7500U. If it's > 5 s, increase `hop_length` or switch to `librosa.yin` (faster, slightly noisier).
  - **Measured early (week 1, PodcastFillers clips, 16 kHz):** pyin 10 ms hop ≈ **22 s per 90 s** (fails the target ~5×); pyin 20 ms hop ≈ 11 s (still fails); **yin 10 ms hop ≈ 0.5 s per 90 s**. On pyin's voiced frames, yin was within 1 semitone on 100% of frames, and σ_st was 3.21 vs 3.20 and 2.70 vs 2.61.
  - yin gives **no voicing decision** (pyin does), so switching needs a separate voiced/unvoiced rule (e.g. Silero speech probability or energy + periodicity). **Owner decides in week 3.**

- ✅ **Week-3 decisions (owner):**
  - **Pitch stays on pyin** (it gives a voicing decision), run in the background per answer through `POST /v1/analysis/acoustic` (multipart WAV + transcript JSON, no keys, thread pool), one job at a time from the app's `AnalysisQueue`. The ~22 s per 90 s answer is hidden behind the next question. The report waits only for the last job.
  - **Sentence endings = method C**: the last word's median pitch vs the sentence median (7/12 correct on the owner's takes, the best tried). **Experimental**: shown in the report, **not scored**. The uptalk weight (0.20) is redistributed over the other confidence signals.
  - **Minimum speech:** answers under 10 s (`MIN_ANSWER_S`) get no pace/filler-rate/confidence scores (`enough_speech: false`); sessions under 30 s give no rate-based tips.

### 7.3 Delivery sub-scores (0–100)

| Sub-score | Formula | Meaning |
|---|---|---|
| **Pace** `P_pace` | 100 if 130 ≤ wpm ≤ 160; below: `100·clamp01((wpm − 90)/40)`; above: `100·clamp01((210 − wpm)/50)` | Full marks in the target band; 0 at ≤ 90 or ≥ 210 wpm |
| **Fillers** `P_fill` | `100·(1 − clamp01((fpm − 1)/7))` | ≤ 1/min is perfect; ≥ 8/min is 0 |
| **Pauses** `P_pause` | `100·(1 − clamp01((mpm − 1)/5))` | ≤ 1 mid-phrase pause/min is perfect; ≥ 6/min is 0 |
| **Pitch variation** `P_pitch` | `100·clamp01((σ_st − 1.0)/2.0)` | ≤ 1 st (monotone) is 0; ≥ 3 st is 100 |

**Delivery** = `0.30·P_pace + 0.30·P_pitch + 0.20·P_pause + 0.20·P_fill`

### 7.4 Confidence score (0–100) — IDEA §7.4

Each signal becomes a **badness** `b ∈ [0, 1]` (0 = no problem):

| Signal | Badness | Weight |
|---|---|---:|
| Fillers per minute | `b_f = clamp01((fpm − 1)/7)` | 0.20 |
| Rising statement endings (uptalk) | `b_u = clamp01((u − 0.2)/0.5)`, i.e. ≤ 20% fine, ≥ 70% worst | 0.20 |
| Hedging | `b_h = clamp01((hpm − 0.5)/3.5)` | 0.15 |
| Long mid-sentence pauses | `b_p = clamp01((mpm − 1)/5)` | 0.15 |
| Volume dropping at sentence ends | `b_t = clamp01((tr − 0.2)/0.5)` | 0.10 |
| Pace too fast or too slow, **or speeding up** | `b_r = max(1 − P_pace/100, b_a)` where `b_a = clamp01((accel − 0.10)/0.40)` if `wpm_last > 160`, else 0 | 0.10 |
| Restarts and repetitions | `b_s = clamp01((rpm − 0.5)/3.5)` | 0.10 |

**Confidence** `= round(100 · (1 − Σ wᵢ·bᵢ))`

- **Why a weighted penalty sum:** it's transparent (you can say exactly which signal cost how many points), monotonic (more fillers never *raise* the score), and easy to tune by changing one weight. A trained model would need labelled data we don't have yet.
- **Why speed-up shares the pace slot (via `max`) rather than getting its own weight:** both measure "speaking too fast". Adding them would punish the same habit twice, while `max` counts whichever is worse. The other weights stay unchanged. Fastest stretch and articulation rate are **shown with evidence but not scored**, because they explain pace rather than add a new signal.
- **Top problems** = the signals with the largest `wᵢ·bᵢ`. These drive the "Fix this first" card (§7.7).
- Statements needed: if an answer has < 3 statements, `b_u` and `b_t` are set to 0 and their weights are shared out proportionally among the other signals (too little data to judge).

### 7.5 Answer quality and structure (LLM rubric, smart tier)

The evaluator returns JSON per answer, temperature 0.2, with **evidence quotes** for every judgement (quotes must be substrings of the transcript, checked in code; a judgement with a bad quote is downgraded to "partial"):

- **Rubric 1–5** with written anchors for each level: `correctness`, `relevance`, `specifics`, `reasoning`. Converted: `s = (x − 1)/4 · 100`.
- **Structure:**
  - *Behavioural* (STAR): Situation, Task, Action, Result, each `present` (1), `partial` (0.5) or `missing` (0). `Structure = 100·(0.20·S + 0.15·T + 0.35·A + 0.30·R)`. Action and Result weigh most, because that's where candidates usually fall short ("we did…" and no outcome).
  - *Technical:* `answer_first` (yes 1 / no 0), `explains_why` (trade-offs, alternatives), `example` (concrete example or number), each `present`/`partial`/`missing`. `Structure = 100·(0.40·first + 0.30·why + 0.30·example)`.
- **Length score** (deterministic): 100 for 60–90 s; `100·clamp01((d − 30)/30)` below 60 s; `100·clamp01((180 − d)/90)` above 90 s.
- **Answer score** = `0.25·correctness + 0.20·relevance + 0.15·specifics + 0.15·reasoning + 0.15·Structure + 0.10·Length`. For behavioural questions, `correctness` is replaced by `relevance` (weight 0.45 total), since there's no "correct" story.
- **Better version:** rewritten using only facts from the transcript; missing facts appear as `[add: …]` placeholders. The prompt forbids inventing numbers, and code checks that every number in the rewrite appears in the transcript.
- `prompt_version` is stored with every report, so scores from different prompt versions aren't compared blindly.

### 7.6 Session aggregation and overall score

- **Answer quality:** per-answer scores → session by **duration-weighted mean** (a 90 s answer counts more than a 10 s "I don't know").
- **Delivery and Confidence (changed week 3): computed once from POOLED session metrics**, not by averaging per-answer scores. Every rate (fillers, hedges, mid-sentence and long pauses, repeats, pace, speaking speed) = **total count ÷ total speaking time over all answers** (`text_metrics.pool`). Pitch σ = duration-weighted mean; trailing off = pooled over all statements; speed-up = the worst answer (needs ≥ 30 s). Needs ≥ 30 s of speech in the session (`MIN_SESSION_S`), else Overall = Answer only. The same pooled numbers drive "Fix this first". *Why:* most real answers are under a minute, and one "uh" in a 20 s answer reads as 3/min. Averaging such per-answer rates exaggerates; pooling gives the real rate.
- **Short answers: counts, not rates.** Answers < 30 s (`RATE_MIN_S`) show counts ("1 filler, 2 pauses mid-sentence in 19 s") and get **no** per-answer Delivery / Confidence score. They still count in the pooled session numbers. Speaking speed and pitch are still shown for them (not rates of rare events). Answers ≥ 30 s keep per-minute rates and their own scores.
- **Speech feedback items** (`speech_feedback` per answer, `speech.feedback` for the session): each number with its target (the same thresholds as the scores), a status (✅ good = sub-score 100, 🟡 close = 60–99, ⚠️ work = < 60, • info = count only), and a tip when not good. Overall pace and speaking speed are shown **side by side**. When speaking speed is > 5.5 but pace < 130, the tip says *"You talk fast, but pauses and fillers bring your overall pace down to X wpm"*. Speaking speed 4–5.5 = good, 3.5–6 = close; it is shown, not scored.
- **Overall** = `0.50·Answer + 0.25·Delivery + 0.25·Confidence`. *Why:* content matters most in interviews, while delivery and confidence together still decide half the impression.
- Fillers appear in both Delivery and Confidence on purpose: they hurt fluency *and* how sure you sound. This is noted in the report's "how scores work" info sheet.

### 7.7 "Fix this first" (biggest problem)

1. Candidates: the top confidence signals by `wᵢ·bᵢ`, the weakest delivery sub-score, and the missing STAR part that's most common across answers.
2. Pick the one with the largest estimated point loss on Overall.
3. Fill a **template with evidence** (`report/tips.py`), e.g.:
   - uptalk: *"{r} of {s} statements ended with a rising tone. Drop your voice at the end of statements."*
   - STAR result: *"{n} of {m} stories had no Result. End with what changed: a number, a time saved, a user outcome."*
   - fillers: *"You said '{top_filler}' {k} times ({fpm:.1f}/min). Pause silently instead."*
   - speed-up: *"You sped up from {wpm_first} to {wpm_last} wpm in the second half of answer {n}. When you notice you're rushing, finish the sentence and take a breath."*
   - rushing (articulation): *"You're saying {AR:.1f} syllables a second with almost no pauses. Slow your words, and pause at commas."*

Templates are deterministic, so tips are always specific and testable, and the LLM is only used for content feedback.

### 7.8 Report object (shape)

```json
{
  "prompt_version": "evaluator_v1",
  "scores": {"overall": 71, "answer": 74, "delivery": 66, "confidence": 69},
  "fix_first": {"signal": "uptalk", "text": "6 of 8 statements…", "answer_index": 2},
  "answers": [{
    "question": "...", "question_type": "behavioural", "duration_s": 74.2,
    "transcript": "...", "fillers": [{"word": "um", "start": 3.1}], "hedges": [...],
    "metrics": {"wpm": 142, "fpm": 3.2, "mpm": 1.6, "pitch_sd_st": 2.1, "pitch_range_st": 7.4,
                "uptalk_ratio": 0.5, "trailing_ratio": 0.25, "rpm": 0.8,
                "wpm_first": 135, "wpm_last": 190, "accel": 0.41, "speed_up_flag": true,
                "fastest_window": {"start_s": 42.0, "wpm": 205, "text": "so basically we just added…"},
                "articulation_rate": 6.3, "pace_label": "rushing"},
    "subscores": {"pace": 100, "fillers": 69, "pauses": 88, "pitch": 55, "length": 100},
    "rubric": {"correctness": null, "relevance": 4, "specifics": 2, "reasoning": 3,
               "reasons": {"specifics": "No numbers given for the improvement."}},
    "structure": {"type": "star", "parts": {"situation": {"status": "present", "quote": "..."}, "...": {}}, "score": 65},
    "confidence": {"score": 64, "top_problems": ["uptalk", "fillers"]},
    "answer_score": 70,
    "better_version": "..."
  }]
}
```

---

## 8. Security: user API keys and privacy

**Threat model (v1):** the key is valuable (it can burn the user's quota or credit). Places it could leak: the phone's storage, the network, backend logs/traces, error responses, crash reports, git.

| Layer | Control |
|---|---|
| **Phone storage** | `flutter_secure_storage` (Android Keystore-backed encryption). Never in SQLite, files, `SharedPreferences` or logs. Keys are excluded from Android auto-backup |
| **App code** | `ApiClient` adds headers in one place; the HTTP logging interceptor (if any) redacts `X-STT-Key` / `X-LLM-Key`; keys are never put in Riverpod state that's printed or saved |
| **Transport** | Phase 1 (home LAN): HTTP to the laptop, allowed **only in debug builds** (`usesCleartextTraffic` in the debug manifest, any address, because the laptop's Wi-Fi IP changes). ⚠️ In debug, **API keys travel unencrypted over Wi-Fi**: fine at home; on public Wi-Fi (café, university) use the Cloudflare/ngrok tunnel, which is HTTPS. **Anything off the laptop (tunnel, Phase 4 hosting) is HTTPS only**; Cloudflare Tunnel and ngrok provide HTTPS. Release builds forbid cleartext |
| **Backend handling** | A FastAPI dependency reads the header and passes the key straight into the provider constructor for that request only. No globals, no caches, never written to disk |
| **Backend logs** | A `logging.Filter` on all handlers redacts header values and key-shaped strings (`gsk_…` for Groq, `AIza…` for Google) as `***`. Uvicorn access logs don't include headers (kept that way). Request bodies (audio, transcripts) are not logged |
| **Errors and traces** | Global exception handler returns the §6.4 format, never tracebacks (`debug=False`). Provider exceptions are mapped to our own messages; the key goes in headers (Groq `Authorization: Bearer`, Gemini `x-goog-api-key`), never in URLs, so error strings that include URLs don't contain it |
| **Responses** | Keys are never echoed (including in `/keys/verify` and validation errors) |
| **Git** | `.env` git-ignored; `.env.example` has placeholders; dev test keys only in `.env` |
| **Audio** | Uploaded audio is processed in memory or in a temp file deleted in `finally`; nothing kept after the response |
| **Before going public** | Open-source the backend (anyone can check these claims); plain privacy policy; recommend a separate capped key; "Delete my key" button (PRD US-1.4); rate limiting per IP; HMAC-signed interview state for the managed tier |

**Privacy notice content:** audio is processed by Groq and Gemini under their policies (PRD US-1.1). Recordings stay on the phone, with auto-delete after N days (default 7).

---

## 9. On-device data model (SQLite via sqflite)

**Conventions:**
- **IDs are UUID v4 strings**, not autoincrement integers. *Why:* when cloud sync arrives, IDs created on different devices never collide.
- Every synced table has `user_id TEXT NULL` (NULL = local only, filled in at first login), `synced INTEGER NOT NULL DEFAULT 0` (0 = not uploaded) and `updated_at INTEGER` (Unix ms; sync uses it to find changed rows). Together these make Pro cloud sync possible **without a schema migration**.
- Complex results (word timestamps, metrics, report) are stored as **JSON text columns**. *Why:* the report shape will evolve; JSON avoids a migration for every new metric, and we never query inside these fields.
- Times are Unix milliseconds (`INTEGER`). Schema version in `PRAGMA user_version`; migrations in `onUpgrade` as plain SQL.
- **API keys are never stored here.**

```sql
CREATE TABLE sessions (
  id              TEXT PRIMARY KEY,
  user_id         TEXT,
  synced          INTEGER NOT NULL DEFAULT 0,
  created_at      INTEGER NOT NULL,
  updated_at      INTEGER NOT NULL,
  role            TEXT NOT NULL,          -- frontend|backend|aiml|hr|product
  level           TEXT NOT NULL,          -- intern|junior|mid|senior
  length_min      INTEGER NOT NULL,       -- 5|15|30
  status          TEXT NOT NULL,          -- in_progress|completed|unfinished
  ended_at        INTEGER,
  engine_state    TEXT,                   -- JSON, latest interview state (resume / unfinished)
  overall_score   REAL, answer_score REAL, delivery_score REAL, confidence_score REAL,
  report_json     TEXT,                   -- full report (§7.8)
  prompt_version  TEXT
);

CREATE TABLE turns (
  id               TEXT PRIMARY KEY,
  session_id       TEXT NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
  user_id          TEXT,
  synced           INTEGER NOT NULL DEFAULT 0,
  created_at       INTEGER NOT NULL,
  updated_at       INTEGER NOT NULL,
  idx              INTEGER NOT NULL,      -- order in the session
  kind             TEXT NOT NULL,         -- main|follow_up
  question_text    TEXT NOT NULL,
  question_type    TEXT,                  -- technical|behavioural
  audio_path       TEXT,                  -- relative to the app documents folder; NULL after delete
  audio_deleted_at INTEGER,
  duration_ms      INTEGER,
  transcript_text  TEXT,
  words_json       TEXT,                  -- [{text,start,end}]
  segments_json    TEXT,
  acoustic_json    TEXT,                  -- from /v1/analysis/acoustic
  latency_ms       INTEGER,               -- end of turn → TTS start
  timings_json     TEXT                   -- Server-Timing stages
);
CREATE INDEX idx_turns_session ON turns(session_id, idx);

CREATE TABLE retries (
  id               TEXT PRIMARY KEY,
  turn_id          TEXT NOT NULL REFERENCES turns(id) ON DELETE CASCADE,
  user_id          TEXT,
  synced           INTEGER NOT NULL DEFAULT 0,
  created_at       INTEGER NOT NULL,
  updated_at       INTEGER NOT NULL,
  audio_path       TEXT,
  audio_deleted_at INTEGER,
  transcript_text  TEXT,
  result_json      TEXT                   -- per-answer object from /v1/answers/evaluate
);
CREATE INDEX idx_retries_turn ON retries(turn_id, created_at);

CREATE TABLE settings (                   -- device-local, never synced, no secrets
  key   TEXT PRIMARY KEY,                 -- silence_ms, auto_delete_days, voice_id, tts_rate, backend_url, last_role…
  value TEXT NOT NULL
);
```

`PRAGMA foreign_keys = ON` at open. **Recording files:** `<app documents>/recordings/<session_id>/<turn_id>.wav` (retries: `…/<turn_id>_retry_<retry_id>.wav`). **Auto-delete job:** on app start (at most once every 24 h), delete files with `created_at < now − N days`, then set `audio_path = NULL` and `audio_deleted_at = now`. Deleting a session deletes its folder.

*Later sync note:* deleting rows locally will need "tombstones" (a `deleted_at` column) so other devices learn about the deletion. Not needed in v1 (no sync); adding a nullable column later is a trivial migration.

---

## 10. Test plan

**Rule:** no tests call real providers except the explicit scripts in §10.3 (they cost quota and are slow). Lint/analyzers run only when the owner asks.

### 10.1 Backend (pytest)

| Area | Tests |
|---|---|
| **Text metrics** | Hand-made word-timestamp fixtures: filler counting (including the "like" rule), hedges, repetitions, wpm, boundary vs. mid-phrase pauses, length |
| **Pace detail** | Speed-up: a fixture going 130 → 190 wpm is flagged; 110 → 140 is not (ends below 160); answers < 30 s are skipped. Fastest window: a fixture with one dense 10 s burst finds the right start time. Articulation rate: syllable counter on a known word list ("development" = 4, "make" = 1, "API" handled); pauses ≥ 0.25 s excluded from the time; "rushing" / "pausing a lot" labels at their thresholds |
| **Acoustic** | Synthetic WAVs: a steady 200 Hz tone → `σ_st ≈ 0`; a 150→300 Hz glide in the last 0.5 s → "rising"; a fading tone → "trailing"; silence → no crash, empty features |
| **Formulas** | Each sub-score at its boundaries (wpm 90/130/160/210, fpm 1/8, …); confidence is monotonic (more fillers never raise it); weights sum to 1; the < 3 statements rule |
| **Engine** (FakeLlm) | Allowed-action rules: 2 follow-ups → forced `next_question`; time up → `close` without an LLM call; empty transcript → `reprompt`; difficulty bounds 1–5; no repeated topics; an LLM returning a disallowed action gets overridden |
| **API** (TestClient + fakes) | Each endpoint's happy path; missing key header → 401 with the right code; 413/415/422; provider auth error → `LLM_KEY_INVALID` |
| **Key-leak test** ⚠️ | Send requests with `X-LLM-Key: gsk_TESTSECRET123` and `AIzaTESTSECRET`, force errors (provider 401, validation error, internal exception), capture all log output (`caplog`) and response bodies → **assert the secret strings appear nowhere** |
| **Report** | Better-version number check (an invented number gets flagged); evidence quotes must be substrings; "fix first" picks the largest point loss |

### 10.2 Flutter (flutter_test)
- **TurnDetector** unit tests with scripted VAD probability sequences: a thinking pause before speech doesn't end the turn; silence ≥ S after arming ends it; Done ends immediately; the 3-min cap; the 20 s no-answer path.
- **Repositories** against an in-memory SQLite. 🟡 Proposed: `sqflite_common_ffi` for running sqflite in unit tests on the laptop.
- **Auto-delete** job: files older than N days removed, paths nulled, reports kept.
- **ApiClient:** key headers added; error codes mapped to user messages; retry resends the same audio file.
- **Widget tests:** key setup states (valid/invalid/unreachable), interview screen states (speaking/listening/thinking/error), report rendering from a fixture JSON.

### 10.3 On-device and real-provider checks (manual or scripts)

| Check | When | Pass criterion |
|---|---|---|
| **VAD spike** on my phone | Week 1, first | Runs, works with recording (or provides frames), ends the turn correctly in 10 tries in a quiet room and 5 with a fan on. **If it fails: stop and report** |
| **Filler retention** (`scripts/filler_test.py`) | Week 1 | 10 own clips with hand-counted fillers; with the filler prompt, Whisper keeps ≥ 80%; also run without the prompt to show the difference |
| **Latency bench** (`scripts/latency_bench.py` + in-app log) | Weeks 2 and 4 | p95 < 2,000 ms over ≥ 20 turns |
| **Opus encoding on Android** | Week 1 (with VAD spike) | `vad` or `record` can produce Ogg/Opus at 24–32 kbps on my phone; note the minimum Android version |
| **WAV vs. Opus comparison** | Week 2 | Same 10 answers sent both ways. Whisper: word error rate difference < 2%, same filler count ±1, word timestamps within 50 ms. Pitch: σ_st and pitch range within 0.3 st, same rising/falling label on ≥ 90% of endings. Otherwise, public use keeps WAV until fixed |
| **pyin speed** on the i7-7500U | Week 3 | ≤ 5 s for a 90 s clip |
| **Scoring calibration** | Phase 2 | Hand-label 20 of my answers (filler count, STAR parts present); app agrees on ≥ 80% |
| **End-to-end manual run** | End of each week | 5-min interview → report → retry, on my phone, over LAN and via tunnel |

---

## 11. Development setup and hosting

### 11.1 Development
- **Editor:** VS Code (Flutter + Python extensions). **Device:** my real Android phone via USB or wireless debugging (`adb pair` / `flutter run`). **No emulator:** a 2-core i7-7500U can't run an emulator, the backend and the IDE comfortably.
- **Backend (Python 3.11, already installed; don't install another version):** `cd backend && py -3.11 -m venv .venv && .venv\Scripts\activate && pip install -r requirements.txt && uvicorn app.main:app --host 0.0.0.0 --port 8000` (`--host 0.0.0.0` so the phone can reach it). Allow port 8000 in Windows Firewall for private networks only.
- **Phone ↔ backend (decided week 2): `adb reverse tcp:8000 tcp:8000`.** The laptop's Wi-Fi is a Windows *Public* network (firewall blocks inbound) and a VPN may block LAN traffic, so the phone reaches the backend through the existing, TLS-encrypted wireless-debugging link instead: phone `127.0.0.1:8000` → laptop `127.0.0.1:8000`. The backend binds to `127.0.0.1` only. The forward resets on every adb reconnect, so it's re-applied automatically: VS Code `preLaunchTask` (`.vscode/tasks.json`) and `tool/run-phone.ps1` both run `tool/adb-reverse.ps1` first.
- **App config:** debug builds get `BACKEND_URL` from `config/dev.json` via `--dart-define-from-file` (not hard-coded); editable in Settings. Away from the laptop (Phase 2+): Cloudflare Tunnel (HTTPS) URL in Settings.
- Run **one** uvicorn worker on the laptop; pyin runs in a thread pool (`run_in_threadpool`) so it doesn't block live turns.

### 11.2 Hosting ($0, phases 1–3)

| Phase | Setup | Notes |
|---|---|---|
| 1–2 (just me) | Laptop on home Wi-Fi; phone on the same network | Lowest latency; HTTP allowed in debug builds only for the LAN IP |
| 1–2 away from home | **Cloudflare Tunnel** (`cloudflared tunnel --url http://localhost:8000`) or **ngrok** free | HTTPS automatically; a quick-tunnel URL changes each run, so paste it in Settings |
| 3 (5–10 friends) | Same laptop + tunnel, during agreed test windows | The laptop must be on; acceptable for a small test. Each friend uses their own keys |
| 4 | **Decide real hosting then** (needs HTTPS, ~512 MB RAM for librosa/numpy, ideally an Asia region, cold-start behaviour) | Not decided now on purpose: no point paying or optimising before demand is proven |

---

## 12. Decisions log (formerly "open decisions")

**Status (2026-11-26):** O1, O2, O4, O5, O6, O7, O8, O9 and O12 **accepted as proposed**. O3 decided (revised, §4.3). O10 **changed to Python 3.11**. O11 **done**. The table below records the original proposals; the status column is authoritative.

| # | Status |
|---|---|
| O1 VAD package `vad` | ✅ Accepted (week-1 spike still gates it) |
| O2 Recorder | ✅ Accepted (decided by the week-1 spike) |
| O3 Audio format | ✅ Decided, revised (§4.3); the laptop → Groq sub-point is still open |
| O4 `dio` | ✅ Accepted |
| O5 `httpx` | ✅ Accepted |
| O6 Gemini model IDs in config | ✅ Accepted |
| O7 Topic bank (~10/role JSON) | ✅ Accepted |
| O8 Product defaults | ✅ Accepted, with clarification: the 20 s prompt applies only **before the first speech** (§4.2, PRD US-3.2 AC6) |
| O9 `sqflite_common_ffi` | ✅ Accepted |
| O10 Python | ✅ **Python 3.11** (already installed on the laptop; don't install another version). Create the venv with `py -3.11 -m venv .venv` |
| O11 Android app ID | ✅ Done: `applicationId` and `namespace` = `io.github.muhammadsaadyahya.speakright`; `MainActivity.kt` moved to `kotlin/io/github/muhammadsaadyahya/speakright/`. *(The original proposal wrongly said the ID was `com.example.speakright`. That was the deleted native `app/` module; the Flutter app had `…speakright.speakright`.)* iOS, macOS and Linux IDs were fixed too (`PRODUCT_BUNDLE_IDENTIFIER`, test targets `….RunnerTests`, Linux `APPLICATION_ID`, macOS copyright line) |
| O12 Vowel-group syllable counter | ✅ Accepted |
| O13 Mic permission | ✅ `permission_handler`, microphone only; denied / permanently denied → settings. **Held at `^12.0.1`**: 13.x needs AGP 9 / Kotlin 2.3 / compileSdk 37, newer than this Flutter 3.35 project; upgrade together with Flutter later |
| O14 VAD model | ✅ Silero **v5**, bundled in `assets/vad/` (no CDN) |
| O15 Recording | ✅ No direct `record` dependency; WAV written from `vad` frames; no `dependency_overrides` |
| O16 Mic settings | ✅ 16 kHz mono PCM16, AGC off, NS on, EC on; prefer `voiceRecognition` (spike decides, §4.2) |
| O17 Backend config | ✅ `pydantic-settings` |
| O18 Android permissions | ✅ `RECORD_AUDIO` + `INTERNET` in the main manifest; `MODIFY_AUDIO_SETTINGS` not declared |
| O19 Spike placement | ✅ Debug-only "Mic Lab" screen in the app (`lib/features/dev/`) |
| O20 Opus encoder | ✅ Choose after v1 |
| O21 Version control | ✅ git initialised; commits only when the owner asks; no AI attribution |
| O22 Live interviewer LLM | ✅ Groq `openai/gpt-oss-120b`, `reasoning_effort=low`, 1–2 sentence replies; model in config (`LIVE_LLM_MODEL`, try `qwen/qwen3.8-27b` for speed). Fallback: Gemini `gemini-3.5-flash-lite` (thinking minimal) via the same `LlmProvider` interface |
| O23 Report LLM | ✅ Week 3: Gemini `gemini-3.5-flash-lite`, thinking low (3/3 valid, ~2.8 s); backup Groq `openai/gpt-oss-120b` medium (3/3, ~5.4 s). The bigger Gemini models failed the strict schema in the benchmark |
| O24 Key headers | ✅ provider + key pair per capability (STT, live, live fallback, report); each endpoint gets only what it needs |
| O25 Debug cleartext | ✅ debug manifest only, any address; release HTTPS-only; public Wi-Fi → tunnel |
| O26 Navigation | ✅ Flutter's built-in Navigator (no routing package) |
| O28 Interviewer setting | ✅ `live_speed` = `thorough` (gpt-oss-120b, reasoning low, default) / `fast` (qwen3.8-27b, reasoning none) / `deep` (gpt-oss-120b, reasoning **high**, timeout 20 s) / `deep_gemini` (Gemini **3.8 Flash**, thinking high, timeout 30 s). All model IDs in config. Deep Gemini sends the **Gemini key as primary and the Groq key as backup** (backup = Groq Thorough), because a second Gemini model would share the overload. Week-2 measurement: gpt-oss high ≈ 2.2 s; Gemini 3.8 Flash **0/10** successes (5 × 60 s timeouts, 5 × 503); Gemini Pro models have no free-tier quota (429). App waits up to 75 s for these modes |
| O29 Streaming | ❌ Not used: saves ~40 ms on Groq and needs dropping strict JSON (measured week 2) |
| O30 Spoken acknowledgement | ❌ Removed after the owner's phone test: a generic "Okay." in the gap felt odd; replaced by the interviewer's own honest reaction at the start of each question (prompt v3) |
| O27 Structured output | ✅ strict JSON Schema from Pydantic: Groq `json_schema` strict + Gemini `responseJsonSchema` (same schema). Plain JSON mode let values drift off the enum |

### Original proposals

| # | Topic | Proposal | Why |
|---|---|---|---|
| O1 | Silero VAD package | `vad` (pub.dev), pending the week-1 spike | Silero via ONNX on Android; can provide frames |
| O2 | Recorder | Depends on O1: use the VAD package's frames, or the `record` package | Avoid two components fighting over the mic |
| ~~O3~~ | Audio format | ✅ **Decided:** v1 uploads WAV as-is; the format is a setting; Opus encoded on the phone for public use; backend accepts both; week-2 comparison; chunked upload is a v2 idea | §4.3. One sub-point is still open: the laptop → Groq leg |
| O4 | Flutter HTTP client | `dio` (multipart, timeouts, interceptors for header redaction) vs `http` (simpler) | — |
| O5 | Python provider calls | `httpx` directly vs the official `groq` / `google-genai` SDKs | `httpx`: one client, exact control of headers and logging, easy to fake |
| O6 | Gemini model IDs | Current Flash-Lite (live) and Flash (report) at build time, set in config | IDEA §10; names change often |
| O7 | Topic bank | ~10 topics per role, hand-written JSON | §4.5 |
| O8 | PRD product defaults | 3-min answer cap, 20 s no-answer prompt, 3 retries kept, simple History list in v1, auto-delete options 1/3/7/30/never | Small items added to make v1 complete |
| O9 | Flutter DB tests | `sqflite_common_ffi` | Runs sqflite in laptop unit tests |
| O10 | Python version | ~~3.12~~ → **3.11** (owner's decision) | Already installed; numpy/librosa/FastAPI all support 3.11 |
| O12 | Syllable counting (articulation rate) | Simple vowel-group rule in code (no dependency); upgrade later to a dictionary (e.g. CMU dict) if Phase 2 shows it's too rough | Around 90% accurate on common words; enough for a rate. Acronyms like "API" are spelled out letter by letter as a special case |
| O11 | Android app ID | ~~Keep until Phase 4~~ → changed now to `io.github.muhammadsaadyahya.speakright` | Fix the doubled `.speakright` early, before any installs or data depend on the ID |
