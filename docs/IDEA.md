# SpeakRight: AI Interview and Communication Coach
*(working name)*

> **Status:** BRD, PRD and TRD are written (`docs/`). Locked v1 decisions are in §12a.
>
> **Original note:** this is the product idea. Use it to write `docs/BRD.md`, `docs/PRD.md` and `docs/TRD.md`. Context about me: I'm a fresh CS graduate (FAST-NUCES '26) building this mainly as a portfolio project and for my own interview practice, with the option to publish on the Play Store later. I know Flutter, FastAPI, Node.js, React and RAG with Gemini; I have built Whisper and Llama voice chatbots before. Keep v1 small and shippable in 3–4 weeks part-time.

## 1. The idea in one line
A free app where you practise **real-time spoken interviews and debates** with an AI. It judges **what you say** (content, structure, reasoning) and **how you say it** (pronunciation, fluency, confidence), then shows you exactly how to improve.

## 2. Problem
- Candidates often know the answer but lose the interview on delivery: a flat voice, "umm"s, rambling, sounding unsure, weak structure.
- Mock interviews with real people are rare and awkward. Existing AI tools are paid, only check pronunciation, or ask fixed questions that don't react to your answer.
- Yoodli is the closest tool, but it isn't fully free and lacks strong structure and confidence feedback.
- Non-native speakers have it hardest, and get the least affordable help.

## 3. Who it's for
- University students and fresh graduates
- Software engineers preparing for technical rounds
- People applying abroad or for remote international jobs
- People moving into client-facing roles

## 4. Positioning
**Not** an English-learning app. It's an **interview preparation and communication platform**. English and speech quality are one part of being interview-ready.

## 5. Modes

### A. Live Interview (the core)
- Pick a role (Frontend, Backend, AI/ML, HR/behavioural, Product…), a level (Intern / Junior / Mid / Senior) and a length (5 / 15 / 30 min).
- The AI interviewer **speaks** and you **answer out loud**.
- It's **adaptive**: it asks follow-ups based on your answer, digs in if you're vague, raises the difficulty if you're strong, and moves on if you're stuck.
- Interviewer personalities: friendly, neutral, tough.
- Optional **CV mode**: upload your CV and it asks about *your* projects and numbers. ("You said 10x faster. How did you find the bottleneck?")

### B. Debate
- Pick a topic and a side. The AI takes the other side, pushes back and challenges you.
- Trains thinking on your feet, staying calm under pressure and defending a point with reasons.
- **Scenario variants:** client pushback, salary negotiation, "defend your system design", explaining a delay to a manager.

### C. Read and Speak (warm-up)
- Levelled passages marked with **stress**, **pauses** (|) and **tone** (↗ ↘).
- Play a **model reading**, read it yourself, compare, retry weak sentences.

### D. Quick Drill
- One question, a 60-second answer, an instant score. Good for daily 5-minute practice and streaks.

## 6. Session flow
1. **Setup:** mode, role, level, length.
2. **Live conversation:** the AI speaks, you speak, a live transcript runs, the AI follows up.
3. **Recording saved:** every answer is stored with word timestamps.
4. **Analysis after the session:** nothing slows down the live conversation.
5. **Report:** an overall score and three intelligence scores, then the details for each answer.
6. **Fix:** retry the weakest answer or sentence and see before and after.
7. **Progress:** scores over time, streaks, level-ups.

## 7. The three intelligences

### 7.1 Answer intelligence (what you said)
- **Correctness:** technically right?
- **Relevance:** did you answer *the* question?
- **Structure:** answer first? STAR complete (Situation, Task, Action, Result)? Which part was missing?
- **Specifics:** numbers, examples, or vague claims?
- **Reasoning:** trade-offs, alternatives, the "why".
- **Length:** 60–90 s is ideal; flags rambling.
- **Better version:** your answer rewritten with **your own facts**, better structured.

### 7.2 Speech intelligence (how you said it)

| Group | Trait | How to measure |
|---|---|---|
| Pronunciation | Phoneme accuracy | Azure Pronunciation Assessment (per-phoneme score) |
| Pronunciation | Word stress (*de-VEL-op*) | Azure syllable stress; or loudness/pitch peaks vs the model reading |
| Pronunciation | Vowel quality (*ship* vs *sheep*) | Phoneme scores |
| Pronunciation | Final consonants (*worked* → *work*) | Missing phonemes at word ends |
| Pronunciation | Mispronounced words | Transcript vs passage (word error rate) |
| Prosody | Pitch variation (monotone check) | Pitch standard deviation (librosa `pyin`); contour vs reference |
| Prosody | Pitch range | Max − min pitch in semitones |
| Prosody | Sentence stress | Loudness and pitch peaks on content words |
| Prosody | Rising/falling endings (↗ questions, ↘ statements) | Pitch slope over the last 0.5 s of each sentence |
| Prosody | Rhythm (English is stress-timed) | Variation in syllable durations (nPVI) |
| Fluency | Speaking rate (target 130–160 wpm) | Words ÷ speaking time |
| Fluency | Articulation rate | Syllables ÷ time spent speaking |
| Fluency | Pauses (good at commas, bad mid-phrase) | Gaps between word timestamps > 0.5 s |
| Fluency | Fillers ("umm", "uh", "like", "you know") | Count in the transcript (needs speech-to-text that keeps fillers) |
| Fluency | Repetitions and restarts | Repeated or abandoned words in the transcript |
| Fluency | Hesitation | Pause length before particular words |
| Voice | Volume | RMS energy (dB) |
| Voice | Volume variation / emphasis | Standard deviation of energy |
| Voice | Clarity | Speech-to-text confidence plus phoneme scores |
| Voice | Trailing off | Energy of the last words vs the average |
| Voice | Vocal fry / breathiness (advanced) | Jitter, shimmer, HNR (parselmouth) |
| Language | Grammar | LLM: your sentence → corrected → why |
| Language | Sentence structure | LLM; average sentence length; run-ons |
| Language | Vocabulary range | Type-token ratio; LLM suggestions |
| Language | Coherence and conciseness | LLM rubric |

### 7.3 Interview intelligence (how the session went)
- Adaptive follow-ups and realistic interviewer behaviour
- Role-specific question banks plus AI-generated questions
- Difficulty that rises over the session
- **Interview readiness score**, e.g. "Ready for junior backend roles: 72/100"

### 7.4 Confidence score (0–100)
Combines measurable signals:
- Fillers per minute
- Long pauses mid-sentence
- Statements ending ↗ (unsure) vs ↘ (sure)
- Hedging words ("I think maybe", "kind of", "I'm not sure but")
- Volume dropping at the end of sentences
- Pace too fast (nervous) or too slow
- Restarts and repetitions

The report shows the **biggest problem first**, with one specific fix: *"6 of 8 statements ended with a rising tone. Drop your voice at the end."*

### 7.5 Debate scores (extra)
Argument strength, rebuttal quality (did you answer *their* point?), evidence used, composure under pushback.

## 8. How it teaches (not just scores)
- **Before speaking:** the marked passage plus a model reading from text-to-speech.
- **After speaking:** a pitch graph of your voice next to the model's, per-word highlights, "tap to hear it".
- **Tips:** always specific, never general ("Lift 'four', drop at the end", not "improve intonation").
- **Retry loop:** redo one sentence or answer and compare scores.
- **Personalised plan:** "This week: fillers and STAR results", based on your weakest scores.

## 9. Business model

| Tier | Who pays for the AI | What the user gets |
|---|---|---|
| **Free, own key (BYOK)** | The user's own Gemini or Groq key (free tiers available) | Unlimited sessions, **no ads** |
| **Free with ads** | My keys, covered by **rewarded video ads** (AdMob) | X sessions a day; watch an ad to unlock more |
| **Pro** | Subscription | No key, no ads, higher limits, cloud history, advanced reports |
| **Premium** | Higher subscription | Long realistic sessions, the real-time voice model, technical deep-dives, a personalised prep plan |

**Cost logic (rough; verify current prices):** a 10-minute session costs about **$0.01–0.03** with Groq Whisper turbo, Gemini Flash-Lite and free on-device TTS. A rewarded ad pays roughly **$0.002–0.01** per view in Pakistan and India, and more in the US and UK. So 1–3 ads per session covers the cost. Banner ads alone won't.

**Keeping costs down:**
- Use the cheapest model that's good enough for the live conversation; save stronger models for the final report.
- Compute pitch, pace, pauses and fillers **ourselves** (Python + librosa on the backend), not with paid APIs. *(Originally "on the phone"; changed so all scoring lives in one Python codebase, see §10.)*
- Set hard daily limits per user on the ad tier.
- Give a 2-minute guide to getting a free API key, so many users choose BYOK.

**Constraints:**
- Provider free tiers are for the key owner. Free-tier keys can't be pooled to serve users, so the ad tier needs my own paid key.
- BYOK doesn't mean zero cost: there's still hosting.

## 10. Architecture

```
Flutter app (repo root)
 ├─ Recorder + Silero VAD (knows when you stop talking) + always-visible "Done" button
 ├─ Device text-to-speech (flutter_tts) behind a TtsProvider interface
 ├─ Secure key storage (BYOK): flutter_secure_storage
 ├─ Local history: SQLite (sqflite); recordings as files, auto-deleted after N days
 └─ AdMob (rewarded ads; later)
        │  HTTPS (once off the laptop); user key sent per request in a header
        ▼
FastAPI backend (backend/ folder; used by ALL tiers, including BYOK; stateless)
 ├─ Provider abstraction layer, one interface per capability
 │    ├─ LlmProvider: Gemini (v1) / Groq / OpenAI / Claude (later)
 │    ├─ SttProvider: Groq Whisper (v1) / others (later)
 │    └─ Pronunciation: Azure Speech (v2)
 ├─ Interview engine (state, follow-up logic, difficulty)
 ├─ Analysis: librosa (pitch, volume), fillers, pace, pauses, confidence formula
 ├─ Report generator
 └─ Usage limits + server-side ad reward verification (later)
        │
        ▼
v1: no server database (history stays on the phone). Later (Pro): cloud sync to Firebase or Postgres.
```

**Why BYOK also goes through the backend:** all provider calls, prompts, the interview engine and scoring live in Python, in one place. The managed tier later just swaps the user's key for the server's key, with no second implementation in Dart. The backend uses the user's key for that one provider call only and never stores, logs or returns it. *(Earlier draft: "BYOK can call providers directly". That is kept only as a possible later **private mode**.)*

**Real-time pipeline (v1, turn-based):** you speak → Silero VAD notices you've stopped (≈2 s of silence, adjustable 1–3 s; the timer only starts after ≈1 s of real speech) or you tap **Done** → audio goes to the backend → Groq Whisper → the interview engine plus Gemini decide the next question → device TTS speaks it. Target: under 2 s from end of turn to the interviewer's voice. Device `speech_to_text` live captions are left out of v1, since they can conflict with recording.

**Premium later:** the Gemini Live API (speech-to-speech, can be interrupted) for a phone-call feel.

**Provider abstraction:** each capability is a separate interface, so a user can mix providers (e.g. Gemini for evaluation and Groq for transcription). No single provider can lock the app in.

### Speech-to-text options considered

| Option | Cost | Pros | Cons |
|---|---|---|---|
| Groq Whisper API (large-v3-turbo) | Free tier | Fast, accurate, word timestamps | Needs internet; rate limits |
| Device `speech_to_text` (Flutter) | Free | Real-time partial results | Drops fillers; no timestamps; may block raw audio recording |
| Gemini audio input | Free tier | Transcription and feedback in one call | Slower; weaker timestamps |
| whisper.cpp on device | Free | Offline | Bigger app, less accurate |

Choice: **Groq Whisper** for scoring, with device STT optional for the live display.

### Model options: three ways to power the AI
The user chooses **per capability** (transcription, live interviewer, report), not per provider. Model names and free tiers change often, so check current versions before building.

**1. On-device (optional download; free, offline, private)**

| Capability | Model | Size | Notes |
|---|---|---|---|
| Speech-to-text | **whisper.cpp `base.en`** (default) | ~140 MB | Good speed/accuracy balance on mid-range phones |
| | `tiny.en` | ~75 MB | Low-end phones; less accurate |
| | `small.en` | ~470 MB | Better accuracy; slow on older phones |
| LLM | Small Gemma (~1–2B) via MediaPipe / llama.cpp, Llama 3.2 1B/3B, or Qwen 2.5 1.5B | 0.7–2 GB | OK for simple follow-up questions; **too weak for good answer scoring**. Show "Feedback quality is basic. Use an API for full reports." |

**2. Bring your own key (BYOK)**

| Capability | Providers |
|---|---|
| Speech-to-text | **Groq `whisper-large-v3-turbo`** (default: fast, free tier, word timestamps), OpenAI transcription, Deepgram, Gemini audio input |
| LLM | **Gemini Flash / Flash-Lite**, **Groq Llama 3.3 70B**, Claude (Haiku = cheap, Sonnet = best quality), OpenAI mini models |

Claude has **no speech-to-text**, so a Claude user still needs Groq, OpenAI, Gemini or on-device Whisper for transcription. This is why the choice is per capability.

**3. Managed by me (no setup)**: the user buys credits or Pro, or watches rewarded ads. On my keys:
- Speech-to-text: Groq `whisper-large-v3-turbo`
- Live interviewer: Gemini Flash-Lite or Groq Llama (fast, cheap)
- Final report: Gemini Flash (better reasoning, once per session)

**First-launch setup screen**
> **How do you want to power SpeakRight?**
> 1. Free with ads: start right away
> 2. Use my own API key: no ads, choose providers
> 3. Buy credits / Pro: no ads, no setup
> 4. Advanced: on-device speech (download a 140 MB model)

**Settings, per capability**
- Transcription: On-device / Groq / OpenAI / Gemini / Managed
- Interviewer (live): Gemini / Groq / Claude / OpenAI / On-device / Managed
- Report and feedback: Gemini / Claude / OpenAI / Managed

**Fallback:** if a user's key fails or hits its limit mid-session, offer "Watch an ad to finish this session" or "Switch to on-device", so the interview doesn't break halfway.

**Fillers warning:** Whisper tends to clean up speech and drop "umm"s. Pass a prompt that already contains fillers (e.g. "Umm, so, uh, I think…") to keep them. Test this early, because the filler count depends on it.

## 11. Security and privacy
- Never put my own API keys in the Flutter app.
- Keep user keys in `flutter_secure_storage` on the device. The app sends a key per request in a header; the backend uses it for that one provider call and **never stores, logs or returns it** (it's stripped from request logs and error traces). HTTPS only once the backend leaves my laptop.
- **No audio kept on the server:** analyse, return the result, delete.
- Recordings stay on the phone (app documents folder) and are auto-deleted after N days (default 7).
- The app says clearly that audio is processed by Groq and Gemini under their own policies.
- **Before going public:** open-source the backend, publish a plain-language privacy policy, recommend a separate capped API key, and add a "Delete my key" button.
- Play Store declarations for the microphone and ads.

## 12. Tech stack
Flutter (Riverpod, sqflite, flutter_secure_storage, flutter_tts, Silero VAD) · FastAPI · Groq Whisper · Gemini · librosa · Azure Pronunciation Assessment (v2) · AdMob (later). No Edge TTS (unofficial endpoint).

## 12a. Decisions for v1 (locked)
Full detail in `docs/TRD.md`.
1. One repo: Flutter at the root, FastAPI in `backend/` (own `requirements.txt`, venv, `.env`).
2. BYOK through the backend, with the key sent per request in a header (see §10, §11).
3. Privacy as in §11.
4. Storage: on-device SQLite (sqflite, plain SQL, no codegen); stateless backend; no accounts in v1; recordings as files with only the path in SQLite; `user_id` and `synced` columns from day one.
5. TTS: device `flutter_tts` behind `TtsProvider`; the user picks a voice; Gemini TTS later as a premium "natural voice".
6. VAD: Silero + an always-visible "Done" button; end of turn after ~2 s of silence (1–3 s setting), counted only after ~1 s of speech; pause metrics come from Whisper word timestamps. Week-1 spike on my real phone.
7. Providers in v1 (updated week 2): Groq `whisper-large-v3-turbo` for speech-to-text; **live interviewer on Groq `gpt-oss-120b`** (reasoning low) with **automatic Gemini Flash-Lite fallback**; **report on Gemini**. All behind `SttProvider` / `LlmProvider` / `TtsProvider`. **BYOK needs both a Groq and a Gemini key in v1.** Filler-heavy Whisper prompt.
8. Hosting $0: laptop for phases 1–3 (same Wi-Fi, or Cloudflare Tunnel / ngrok); real hosting is decided in Phase 4.
9. Dev: VS Code, real Android phone (USB or wireless debugging), no emulator (2-core i7-7500U laptop).
10. State management: Riverpod.

## 13. Roadmap

| Version | Scope |
|---|---|
| **v1 (3–4 weeks part-time)** | Live interview (turn-based), BYOK only, report covering answer quality, STAR, fillers, pace, pitch, pauses and confidence; retry an answer |
| **v2** | Pronunciation (Azure), Read and Speak mode, grammar, CV-based questions, progress charts |
| **v3** | Debate mode and scenarios, interviewer personalities, readiness score, Quick Drill and streaks |
| **v4** | Ads tier, Pro and Premium, Gemini Live realistic mode, Play Store launch ($25 developer account) |

### Build phases (the order to actually do it)
1. **Phase 1: build v1 with one stack only.** Groq Whisper + Gemini, but behind the provider interfaces, so other providers can be added later without a rewrite. No on-device models, no ads, no payments.
2. **Phase 2: use it myself for 2 weeks.** Daily interview practice; tune the scoring formulas (confidence, structure, fillers) on my own recordings; get turn latency under 2 s.
3. **Phase 3: give it to 5–10 friends.** The test: do they come back to it without being asked? If yes, the idea works.
4. **Phase 4: only then expand.** More BYOK providers, then on-device Whisper, then the ads tier and payments, then the Play Store.

**Time rule:** 1–2 hours a day, after job applications. This project supports the job search; it doesn't replace it.

## 14. Risks
- **Scope creep:** three products in one. Ship v1 fully before starting anything else.
- **Latency:** each turn must stay under about 2 s, or it feels broken.
- **Scoring accuracy:** the confidence and structure scores need testing on real recordings (my own first).
- **Cost abuse on the ad tier:** rate limits and server-side checks of ad rewards.
- **Competition** (Yoodli, Final Round AI, ELSA): my edge is **completely free via BYOK and ads**, **structure plus confidence**, **adaptive follow-ups**, and the focus on South Asian candidates.

## 15. CV line
*"SpeakRight: AI interview coach (Flutter, FastAPI). Real-time adaptive voice interviews with a turn-based STT → LLM → TTS pipeline; speech analysis (pitch, pace, fillers, pronunciation) and a confidence score from prosodic and linguistic signals; STAR structure feedback; multi-provider LLM abstraction with BYOK."*

## 16. How I'll know it's good
- I use it every day, and my own scores improve.
- Each turn's latency stays under 2 s.
- Friends who test it say the feedback was specific and useful.
- Then the Play Store.
