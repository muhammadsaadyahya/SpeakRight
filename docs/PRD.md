# SpeakRight: Product Requirements Document (PRD)

| | |
|---|---|
| **Status** | Draft v1.0, 2026-11-26 |
| **Related** | [IDEA.md](IDEA.md) · [BRD.md](BRD.md) · [TRD.md](TRD.md) |

> **What a PRD answers:** *what* the product does for the user, written as user stories with **acceptance criteria** (testable "done" conditions). *How* it's built is in the TRD.

**Story format:** *As a [user], I want [action] so that [benefit].*
**Acceptance criteria (AC):** "Given / When / Then" or a plain checklist. A story is done only when every AC passes on my real phone.

---

## 1. v1 summary

**One sentence:** pick a role and level, have a spoken, adaptive mock interview with an AI that talks back, then get a report on what you said and how you said it, and retry your weakest answer.

**In v1:** BYOK only (Groq Whisper for speech-to-text, Gemini for the LLM), device TTS, Android phone, history on the phone.

**Not in v1** (so it fits 3–4 weeks part-time):
- Pronunciation scoring (Azure), Read and Speak, grammar feedback, CV mode → v2
- Debate, scenarios, interviewer personalities (v1 uses **one neutral interviewer**), readiness score, Quick Drill, streaks → v3
- Ads, payments, managed keys, login/cloud sync, Gemini Live, Play Store → v4
- Live word-by-word captions while speaking (device STT can conflict with recording). v1 shows each answer's transcript right after the turn.
- Pitch graph vs. a model reading, "tap a word to hear it", sentence-level retry → v2
- Other providers (OpenAI, Claude, Groq Llama, on-device Whisper) → Phase 4
- iOS testing (the code stays cross-platform, but only Android is tested)

## 2. User flow (v1)

```
First launch ──► Privacy notice ──► Key setup (guide + verify) ──► Home
Home ──► Session setup (role, level, length) ──► Live interview (turn loop)
Live interview ──► End (time up or "End interview") ──► Analysing… ──► Report
Report ──► Retry an answer ──► Before/after comparison
Home ──► History (past reports)       Home ──► Settings
```

---

## 3. v1 features in detail

### F1. First launch: privacy notice and key setup (BYOK)

**US-1.1** As a new user, I want to know what happens to my voice before I record anything, so that I can decide whether to trust the app.
- AC1: On first launch, a privacy screen says, in plain words: audio is sent to *my* backend and processed by **Groq** (transcription) and **Google Gemini** (feedback) **under their own policies**; the backend keeps **no audio** and **never stores my key**; recordings stay on my phone and are auto-deleted after 7 days (changeable).
- AC2: Links to the Groq and Google privacy policies open in the browser.
- AC3: The user must tap "I understand" before the microphone permission is requested.
- AC4: The same text is always reachable from Settings → Privacy.

**US-1.2** As a new user, I want a short guide to getting free Groq and Gemini keys, so that I can start without paying.
- AC1: The guide has numbered steps with a "Open Groq console" / "Open Google AI Studio" button for each provider.
- AC2: The guide recommends **creating a separate key just for SpeakRight, with a spending cap if the provider offers one**.
- AC3: The guide is readable in under 2 minutes (≤ 8 short steps in total).

**US-1.3** As a new user, I want to paste my keys and have them checked, so that I find a wrong key now and not mid-interview.
- AC1: Two fields, "Groq API key" and "Gemini API key", masked by default with a show/hide toggle.
- AC2: "Verify" sends each key to the backend's verify endpoint; within 5 s the app shows ✅ valid or ❌ with a human-readable reason (invalid key / rate-limited / backend unreachable).
- AC3: Valid keys are saved in secure storage (`flutter_secure_storage`), **never** in SQLite, files or logs.
- AC4: The user can't start an interview until both keys are valid. Both are needed in v1: Groq runs transcription and the live interviewer; Gemini writes the report and is the interviewer's automatic backup.
- AC5: If the backend is unreachable, the message tells the user to check the backend URL (Settings) and that the laptop is on the same Wi-Fi.

**US-1.4** As a user, I want to delete my keys at any time, so that I stay in control.
- AC1: Settings → API keys → "Delete my key" for each provider; a confirmation dialog; after confirming, the key is removed from secure storage and the field is empty.
- AC2: After deletion, starting an interview leads to key setup.

### F2. Session setup

**US-2.1** As a candidate, I want to pick a role, level and length, so that the interview matches the job I'm applying for.
- AC1: Role: Frontend, Backend, AI/ML, HR/Behavioural, Product (one choice).
- AC2: Level: Intern, Junior, Mid, Senior.
- AC3: Length: 5, 15 or 30 minutes.
- AC4: The last-used choices are preselected.
- AC5: "Start" asks for microphone permission if it hasn't been granted; if it's denied, the app explains why it's needed and links to system settings.
- AC6: If the backend is unreachable, show an error with "Retry" before the interview starts (never fail on the first turn).

**US-2.2** As a candidate, I want to choose where the questions come from, so that I can practise for a specific job.
- AC1: Four modes: **General** (our bank for role + level), **Resume deep dive** (my projects, technologies and numbers), **Job description** (the job's skills and responsibilities), **Real interview** ("Tell me about yourself" → ~25% CV → ~25% fundamentals → ~40% JD → an analytical or behavioural close).
- AC2: Fundamentals depend on the level: Intern/Junior get more DSA and databases; Senior gets web architecture, system design and distributed systems. HR and Product use their own banks.
- AC3: CV and job description are **pasted as text**, saved on the phone (private files) and reused until I change or delete them ("Delete my CV"). Start is disabled until the mode has what it needs.
- AC4: They are sent to the backend only at interview start; one AI call per text turns them into topics (~2 s); they're never stored on the server.
- AC5: CV questions refer to my own work ("You cut lookup time from 5 minutes to 20 seconds; how?"). The CV's project and technology names are also added to the Whisper prompt, so they're heard correctly.

### F3. Live interview (turn-based) — **the core**

**US-3.1** As a candidate, I want the interviewer to speak each question out loud, so that it feels like a real interview.
- AC1: Each interviewer message is spoken by device TTS in the voice chosen in Settings, and shown as text on screen.
- AC2: The first question is spoken within 3 s of tapping Start (on home Wi-Fi with a warm backend).
- AC3: The user can tap "Repeat" to hear the last question again.
- AC4: Nothing the interviewer says is recorded or analysed. The mic stays open for the session, but frames are discarded while TTS speaks, so the user can start answering the instant the question ends.

**US-3.2** As a candidate, I want to just answer out loud and have the app notice when I'm done, so that I don't have to keep touching the screen.
- AC1: Listening starts automatically the moment TTS finishes, shown by a **pulsing mic** ("Listening… speak now") and an optional **short vibration** (setting, default on). No beep.
- AC2: End of turn = **≈3 s of silence** (Settings: 1–6 s, recommended default 3 s), detected by Silero VAD.
- AC3: The silence timer **only starts after ≈1 s of detected speech**, so a thinking pause before I begin doesn't end my turn.
- AC4: A **"Done" button is always visible** while listening; tapping it ends the turn immediately.
- AC5: Answers are capped at **3 minutes**; at 2:45 the app shows "15 s left", and at 3:00 the turn ends automatically.
- AC6: If the user hasn't **started speaking** 20 s after a question (no speech detected at all), the interviewer offers to repeat it or move on (no LLM call needed). This applies **only before the first speech**: once speech is detected the 20 s timer stops for that turn, and from then on only the end-of-turn rule (AC2–AC3), Done and the 3-min cap can end the turn.

**US-3.3** As a candidate, I want the interviewer to respond quickly, so that the conversation doesn't feel broken.
- AC1: **Turn latency** (end of answer → the interviewer starts speaking the real reply) is logged per turn, with p50/p95 shown in the session summary. **< 2 s is a soft goal; only turns over ~5 s count as bugs** (owner decision, week 2). Measured on the phone: median 1.68 s.
- AC2: During the wait, a clear **"Interviewer is thinking…"** state with a slow pulse shows, so a gap never feels like a freeze.
- AC2a: **Honest reaction first** (prompt v3, owner feedback "it doesn't say I'm wrong, feels robotic"): each interviewer turn opens with one short, natural reaction to what was actually said, then the question, spoken in one go with no gap: wrong → says so and names what's wrong ("Hmm, encryption isn't really how passwords are stored."), right → plain confirmation ("Right, 201 is the one for creation."), vague → what's missing. No gushing praise, no model answers. Questions vary their wording (not always "Can you explain…"). The earlier separate spoken "Okay." was removed: it felt odd in the gap.
- AC2c: **Misheard words:** if a key word looks garbled by speech-to-text ("Red sketch" for "Redis cache"), the interviewer asks once, naturally: "Just to check, did you mean Redis cache?", instead of calling the answer wrong.
- AC2b: Replies are **not streamed** into TTS: measured on Groq, streaming would save only ~40 ms and would require dropping the strict JSON schema (TRD §5).
- AC3: Each turn's latency is saved locally so I can check it.

**US-3.4** As a candidate, I want follow-up questions that react to my answer, so that I practise thinking on my feet, not memorised answers.
- AC1: If my answer is **vague** (no specifics, no example), the interviewer asks a targeted follow-up about what's missing ("What was the actual latency before and after?").
- AC2: If my answer is **strong**, the next main question is harder (difficulty +1, max 5).
- AC3: If I'm **stuck** ("I don't know", very short answer, long silence), the interviewer moves on politely and difficulty goes down (−1, min 1).
- AC4: At most **2 follow-ups** per main question; then it always moves to a new topic.
- AC5: No main topic repeats within a session.
- AC6: Interviewer messages are ≤ 2 sentences with **exactly one question** (no two-part questions), never mention the candidate's level or role, and vary their acknowledgements (owner feedback after the blind A/B test).
- AC6a: If an answer is **wrong or doesn't answer the question**, the interviewer briefly points it out and **redirects once**, like a real interviewer; if it's missed again, it moves on.
- AC7: When the chosen length is reached, the interviewer **reacts honestly to the last answer** (right, wrong or vague), then closes warmly ("…thank you for your time; your report will be ready in a moment"). In the **last 45 s** it doesn't start a new topic: it finishes the current one, so the ending never feels rushed.
- AC7a: New topics mix question styles: mostly **direct theory/concept questions**, and about 1 in 3 with one short sentence of realistic context (a scenario) first.
- AC7b (backlog, owner: "quality issues to fix later; first a working app"): occasional level mismatches (e.g. "imagine you were the lead" for a junior) and other wording quality, to tune in Phase 2.

**US-3.5** As a candidate, I want to see what the app heard after each answer, so that I trust the transcript the report is built on.
- AC1: After each turn, my answer's transcript (from Whisper, including fillers like "umm") appears under the question.
- AC2: The transcript keeps fillers, verified by the week-1 filler test (TRD §10).

**US-3.6** As a candidate, I want to end early or survive a network problem, so that I don't lose my practice.
- AC1: "End interview" (with confirmation) ends the session and goes to the report, using the answers so far (minimum 1 answer).
- AC2: If a turn request fails (network, 5xx, timeout > 10 s), the app keeps my recording and shows "Couldn't reach the interviewer. Retry?". Retry resends the same audio, so I never have to repeat my answer.
- AC3: If Groq rate-limits or fails mid-interview, the backup interviewer (Gemini) answers that turn automatically and a small "Using backup interviewer" note shows; if the Groq key is invalid, the note says "Fix your Groq key in Settings". Only if both fail does the app pause with "Fix key" (→ Settings) and "Resume". The session state survives.
- AC4: If the app is killed mid-session, the session appears in History as "Unfinished" with whatever answers were saved; the user can generate a report from them.

### F4. Report

**US-4.1** As a candidate, I want an overall score and a few headline scores, so that I know at a glance how I did.
- AC1: The report shows **Overall (0–100)** plus three scores: **Answer quality**, **Delivery**, **Confidence**. Formulas are in TRD §7.
- AC2: Each score has a one-line meaning ("Delivery: pace, pauses, pitch variation, fillers").
- AC3: The report is ready **≤ 30 s** after a 15-minute session ends (progress indicator while it waits).

**US-4.2** As a candidate, I want the single biggest problem first, with one specific fix, so that I know what to work on next.
- AC1: Above the per-answer details, a "Fix this first" card names the weakest signal **with evidence and a concrete action**, e.g. *"6 of 8 statements ended with a rising tone. Drop your voice at the end."*
- AC2: Tips are always specific (numbers, quotes from my answer); generic tips ("improve intonation") count as a bug.
- AC3: The card has "Retry that answer" when the problem is tied to one answer.

**US-4.3** As a candidate, I want details for each answer, so that I see exactly what was good and bad.

For each answer, the report shows:
- AC1: **Question** and my **transcript**, with fillers highlighted and hedges ("I think maybe") underlined.
- AC2: **Answer intelligence:** correctness, relevance, specifics and reasoning (each 1–5 with a one-sentence reason), plus **length** (seconds; flag if < 30 s or > 120 s; ideal 60–90 s).
- AC3: **Structure:** for behavioural questions, STAR with each part marked present / partial / missing, quoting the words used as evidence; for technical questions, "answer first?", "explained why / trade-offs?" and "gave an example?".
- AC4: **Speech:** words per minute (target 130–160), fillers (count and per minute), long mid-sentence pauses (count), pitch variation (monotone flag), rising vs. falling statement endings, trailing-off count.
- AC4a: **Speed-up detection:** for answers ≥ 30 s, the report compares pace in the first and last third of the answer. If it rose by more than 20% *and* ended above 160 wpm, it shows e.g. *"You sped up from 135 to 190 wpm in the second half."*
- AC4b: **Fastest stretch:** for answers ≥ 20 s, the report shows the fastest 10-second window (wpm, start time and the words spoken), flagged if it's above 180 wpm, e.g. *"Fastest at 0:42–0:52: 205 wpm ('so basically we just added the index and then…')"*.
- AC4c: **Articulation rate:** syllables per second counted only while actually talking (pauses excluded), shown next to wpm with a one-line meaning. A high articulation rate with few pauses is labelled "rushing"; normal articulation with low wpm is labelled "pausing a lot".
- AC5: **Confidence** for that answer (0–100) with its top 2 contributing problems.
- AC5a: **Possibly unclear words:** a term the interviewer had to clarify ("did you mean Redis cache?") is **not** marked wrong; the report flags it as possibly unclear pronunciation ("'Redis' may have been unclear. Tap to hear it.").
- AC6: **Better version:** my answer rewritten using **only my own facts**, better structured. If I didn't give a fact, it shows a placeholder like `[add a number: how much faster?]` instead of inventing one.

**US-4.4** As a candidate, I want my report saved, so that I can read it later without internet.
- AC1: The report is stored on the phone (SQLite) and opens offline from History.
- AC2: Deleting a recording (manual or auto-delete) keeps the report and transcript.

### F5. Retry an answer

*✅ Built in week 4: "Retry" on each answer in the report → `POST /v1/answers/evaluate` (STT + pitch + judgement in parallel) → before/after with ▲/▼; newest 3 kept per answer (older recordings deleted); interview scores unchanged.*

**US-5.1** As a candidate, I want to redo one answer and compare, so that I can see myself improve right away.
- AC1: From any answer in the report, "Retry": the question is spoken again, I answer, and the same end-of-turn rules apply.
- AC2: No follow-ups during a retry; it evaluates just that one answer.
- AC3: A before/after view shows each per-answer score with ▲/▼ and the change, plus both transcripts.
- AC4: Retries are saved under the original answer; the session's headline scores **don't** change (the report reflects the real interview).
- AC5: Up to 3 retries per answer are kept (the newest replaces the oldest).

### F6. History (simple list)

*✅ Built in week 4: long-press to select one or several interviews, then Delete (rows + recordings); "Delete all history" in Settings. Each report answer has "Listen to your answer" while its recording exists (the reason recordings are kept for N days).*

**US-6.1** As a user, I want a list of my past sessions, so that I can reopen reports.
- AC1: Newest first: date, role, level, length, Overall score, status (Completed / Unfinished).
- AC2: Tapping a session opens its report.
- AC3: Swipe or long-press → "Delete session" (with confirmation) removes its rows and recording files.
- *(Charts and trends over time come in v2.)*

### F7. Settings

*✅ Week 4: auto-delete recordings (1/3/7/30 days or never, default 7; runs at app start at most once a day; reports and transcripts kept) and "Delete all recordings now"; keys screen shows each key's status with "Re-check my keys".*

**US-7.1** As a user, I want to control the app's behaviour, so that it fits my phone and habits.
- AC1: **API keys:** status (valid / not set), re-verify, "Delete my key" (US-1.4).
- AC2: **Interviewer voice:** a list of the device's English TTS voices with a "Preview" button; speech rate slider (0.8×–1.2×).
- AC3: **End-of-turn silence:** 1.0–6.0 s in 0.5 s steps (recommended default 3.0 s).
- AC3a: **Vibrate when it's my turn:** on/off (default on).
- AC3b: **Interviewer:** Thorough (default; deeper follow-ups, ~0.7 s), Fast (~0.3 s), **Deep** (Groq gpt-oss-120b with high reasoning; ⚠️ responses can be very slow, ~2–20 s) or **Deep Gemini** (Gemini 3.8 Flash, thinking high; ⚠️ up to 30 s, and Google's free tier is often overloaded, in which case the Thorough interviewer answers instead). Thorough won 5–3 in the owner's blind A/B test. While a Deep mode thinks, the screen says it can take up to 30 s.
- AC4: **Auto-delete recordings after:** 1, 3, 7 (default), 30 days, or Never.
- AC5: **Delete all recordings now** (with confirmation).
- AC6: **Backend URL** (default LAN address; editable for Cloudflare Tunnel / ngrok) with "Test connection".
- AC7: **Privacy** screen (same text as US-1.1).
- AC8: **Advanced → Upload format:** WAV (default in v1) or Opus (smaller, for mobile data). Recordings saved on the phone stay WAV either way. See TRD §4.3.

### F8. Recordings on the phone

**US-8.1** As a user, I want old recordings removed automatically, so that my voice isn't kept forever.
- AC1: On every app start (and at most once a day), recordings older than the setting are deleted from the app documents folder; their database path is cleared and `audio_deleted_at` set.
- AC2: Reports and transcripts stay.
- AC3: Recordings are in the app-private documents folder (not the shared gallery or downloads).

---

## 4. Non-functional requirements (v1)

| Area | Requirement |
|---|---|
| Latency | Turn latency logged (p50/p95); < 2 s is a soft goal, > 5 s is a bug; report ≤ 30 s for a 15-min session |
| Reliability | No lost answers: the audio stays on the phone until the turn succeeds; retries resend it |
| Privacy/Security | Keys only in secure storage and request headers; backend never stores, logs or returns keys; no audio kept on the server |
| Device | Android 8.0+ (minSdk 26 or higher if a package needs it); tested on my own phone |
| Offline | History and reports open offline; interviews need a network |
| Cost | $0 hosting in phases 1–3; providers on the user's free-tier keys |
| Accessibility | Text for every spoken message; buttons ≥ 48 dp; works with system font scaling up to 1.3× |
| Explainability | Every score has a formula (TRD §7) and evidence in the report |

## 5. v1 "definition of done"
1. Every AC in F1–F8 passes on my phone.
2. Latency: p50/p95 logged over ≥ 20 phone turns; no turn over 5 s.
3. Filler test (TRD §10): Whisper keeps ≥ 80% of the fillers in my 10 test clips.
4. Key-leak test passes (TRD §10).
5. README with setup steps, an architecture diagram and screenshots.

## 6. v1 build plan (~35–40 h, 1–2 h/day)

| Week | Goal | Risky item tested first |
|---|---|---|
| 1 | Skeleton: Flutter shell + Riverpod + sqflite tables; backend `/health` and `/v1/keys/verify`; recording + **Silero VAD spike on my phone**; Groq STT with filler prompt | **VAD on device** (stop and report if it fails); **filler retention** |
| 2 | Interview engine + `/v1/interview/start` and `/turn`; TTS; full turn loop; latency logging | **Latency < 2 s** |
| 3 | Acoustic analysis (pitch/volume), metrics, scoring, `/v1/report`; report UI | Pitch analysis speed on the 2-core laptop |
| 4 | Retry, history, settings, auto-delete, error states, tests, README | — |

**Cut list if behind (in this order):** 30-min length → trailing-off metric → retry history (keep 1 instead of 3) → voice picker (use the default voice).

---

## 6a. Feedback from real use (backlog, not v1 scope yet)

| Date | From | Feedback | Where it fits |
|---|---|---|---|
| 2026-11-26 | Owner, first phone interview | At higher difficulty the interviewer should **put on pressure**: push back or get firmer when the candidate clearly doesn't know something | v3 interviewer personalities ("tough"); maybe a v1.x tweak to the prompt by difficulty |
| 2026-11-26 | Owner | Same questions every interview; intern vs senior felt the same | ✅ Done (week 2): 20 level-tagged topics per role, shuffled per interview, recent topics last, recent questions avoided, per-level prompt guidance |
| 2026-11-26 | Owner | Interviewer voice sounds robotic | ✅ Week 4: Settings → Interviewer voice: the phone's English voices grouped by region (readable names, "needs internet" vs offline), ▶ Preview, speed 0.8–1.2×; used for the interview and retries. Gemini TTS later as premium |
| 2026-11-26 | Owner | UI colours / layout feel off; wants a modern, big-tech-quality app with images, not a dry or AI-looking one | 🟡 Week 4, approved mockups in `docs/design/mockups.html`: light **and** dark themes following the phone; neutral surfaces, indigo-violet primary, violet→cyan gradient only for AI moments (listening mic, score ring, progress, Thinking…); green/amber/red score colours everywhere; big bold scores and a short confetti burst when Overall improves (skipped with "remove animations"); Material 3 with a bottom bar (Home, History, Settings); fonts Plus Jakarta Sans (headings, numbers) + Inter (text), bundled (OFL); custom in-repo SVG illustrations recoloured to the theme, drawn with `flutter_svg` |
| 2026-11-27 | Owner | No phone voice sounds good; wants Indian English male and female voices with real intonation | 🟡 In progress: Gemini TTS (`gemini-3.8-flash-lite-tts`, streamed; ~0.8 s to first sound) generated **inside `/turn` on the backend** (no extra phone round trip; keeps provider calls in Python), with Google's ready-made `en-IN` library voices. Voice picker in two sections: **Gemini voices** as named interviewers with traits ("Requires Gemini key"), and **phone voices** described by traits with a Recommended tag. Persona: warm professional. Phone voice stays as automatic fallback (Gemini free tier rate-limits after a few requests); Repeat replays saved audio |
| 2026-11-27 | Owner | Start-interview radio buttons and badges don't feel good | Planned (after voices): redesign the setup screen with visual selection cards; mockup first |
| 2026-11-27 | Owner | Add System design and Low-level design (and later: move Analytical next to them) | ✅ Built: three new **roles**, System design, Low-level design and **Analytical** (estimation, logic puzzles, metric diagnosis, A/B tests, prioritisation), each with 20 level-tagged topics; spoken, the interviewer probes step by step. Interviewers have **personalities** (Ananya, Kavya, Meera, Rohan, Arjun, Vikram) that change how questions are asked, with any voice (prompt v6) |
| 2026-11-27 | Owner | A Learn area | Planned (after setup): sections **Voice training** (drills per trait: pace, pauses, fillers, pitch, trailing off), **Answer structure** (STAR and technical answer-first, structured lessons + practice), **Question practice** (common questions, write your own, (analytical moved to an interview role); technical sections later. ✅ Built: Learn tab, voice drills via `POST /v1/practice/speech` (STT key only, no AI judge), structure + question practice via `/v1/answers/evaluate`, "My questions" saved on the phone; practice audio deleted after analysis, attempts not stored yet. **Revised 2026-11-27 (owner):** a step-by-step **path of 5 levels per track** (Pace, Pauses, Fillers, Expressive voice, Strong endings, STAR, Answer first, Common questions), each level a different exercise (read a sentence/paragraph, pause-marked or stressed text, listen & repeat, timed Q&A, interview question), unlocked by passing the previous one (progress in the settings table, key `learn_progress`); lesson and tip **variants** so the explanation changes; a **Random question** per track from the interview topic banks (`GET /v1/practice/random-question`, no key), judged on that track's skill; **Read your own text** with reading accuracy (`reference_text` on `/v1/practice/speech`; Whisper is not prompted with the text so skipped words show). Each round: short lesson → answer out loud → feedback on that one skill → "try again with this tip" → before/after + a short reflection prompt. Mockup first |
| 2026-11-26 | Owner | Question modes: General / Resume deep dive / JD-specific / Real-interview mix | ✅ Done (week 2, pulled forward from v2): see US-2.2 |
| 2026-11-26 | Owner, first phone interview | The interview didn't open with the standard **"Tell me about yourself"** | Small engine change: optional fixed opening question before the first topic (owner to decide) |

## 7. v2–v4 (brief)

### v2: Deeper speech coaching
- **Pronunciation** via Azure Pronunciation Assessment: phoneme accuracy, word stress, final consonants, mispronounced words.
- **Read and Speak:** levelled passages marked with stress, pauses (|) and tone (↗ ↘); model reading; compare; retry weak sentences.
- **Grammar and language:** corrected sentence + why; vocabulary range; run-ons.
- **CV mode:** upload a CV; questions about my own projects and numbers.
- **Progress charts:** scores over time; personal weekly plan ("This week: fillers and STAR results").
- Pitch graph vs. model reading; tap-to-hear per word; sentence-level retry.
- *Key stories:* "As a non-native speaker, I want to see which sounds I mispronounce…"; "As a candidate, I want questions about my own CV…"

### v3: Practice variety and stickiness
- **Debate mode:** pick a topic and side; the AI argues back; scores for argument strength, rebuttal, evidence and composure.
- **Scenarios:** client pushback, salary negotiation, defend your system design, explaining a delay.
- **Interviewer personalities:** friendly / neutral / tough.
- **Interview readiness score:** "Ready for junior backend roles: 72/100".
- **Quick Drill:** one question, 60 s, instant score; **streaks** and level-ups.

### v4: Monetise and launch
- **Ads tier:** managed keys, X sessions/day, rewarded ads unlock more, server-side reward verification.
- **Pro / Premium:** subscriptions, cloud history (sync via the `user_id` / `synced` columns), higher limits, advanced reports.
- **Realistic mode:** Gemini Live (speech-to-speech, interruptible). **Natural voice:** Gemini TTS behind `TtsProvider`.
- More BYOK providers (OpenAI, Claude, Groq Llama), on-device Whisper, optional **private mode** (the app calls providers directly).
- Real hosting, privacy policy, open-source backend, Play Store launch.
