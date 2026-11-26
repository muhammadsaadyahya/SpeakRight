# SpeakRight: Business Requirements Document (BRD)

| | |
|---|---|
| **Product** | SpeakRight: AI interview and communication coach |
| **Owner** | Solo developer (FAST-NUCES CS '26) |
| **Status** | Draft v1.0, 2026-11-26 |
| **Related** | [IDEA.md](IDEA.md) · [PRD.md](PRD.md) · [TRD.md](TRD.md) |

> **What a BRD answers:** *why* we're building this, *for whom*, *how it could make money*, and *how we'll know it worked*. It deliberately says nothing about screens (that's the PRD) or code (that's the TRD).

---

## 1. Background and problem

Candidates often know the answer but lose the interview on **delivery**: "umm"s, rambling, a flat or unsure voice, and answers with no structure. Practising with real people is rare and awkward. Existing AI tools are paid (Yoodli, Final Round AI), focus only on pronunciation (ELSA), or ask fixed questions that don't react to the answer. Non-native English speakers, especially in South Asia, need this most and can afford it least.

## 2. Business goals

This is first a **portfolio project** and a **personal practice tool**, and only possibly a product. Goals are ranked; when they conflict, the higher one wins.

| # | Goal | Why it matters | Time frame |
|---|---|---|---|
| G1 | **Help me get hired:** a working, well-explained project I can demo and defend in interviews | It directly supports the job search; this is the main reason the project exists | End of v1 (≈4 weeks) |
| G2 | **Improve my own interview performance** by using it daily | I'm the first user; if it doesn't help me, it won't help anyone | Phase 2 (2 weeks after v1) |
| G3 | **Validate demand** with 5–10 friends: do they come back without being asked? | Cheap test before spending time on ads, payments or the Play Store | Phase 3 |
| G4 | **Option to launch** on the Play Store with a sustainable cost model | Only if G3 succeeds | Phase 4+ (no date) |

**Non-goals (for now):** revenue in phases 1–3; becoming an English-learning app; competing on features with funded companies.

**Time constraint:** 1–2 hours a day, after job applications. The project supports the job search; it never replaces it.

## 3. Target users

| Segment | Example persona | Main need | Priority |
|---|---|---|---|
| Fresh graduates / final-year students | *Ayesha, 22, CS grad applying for junior roles* | Practise common behavioural and technical questions; stop rambling | **Primary (v1)** |
| Software engineers preparing for technical rounds | *Bilal, 25, backend dev, 2 yrs experience* | Explain trade-offs clearly; handle follow-ups | **Primary (v1)** |
| People applying abroad / for remote international jobs | *Sara, 27, applying to EU remote roles* | Sound confident in English; fewer fillers; clear endings | Secondary (v1 helps, v2 pronunciation helps more) |
| People moving into client-facing roles | *Hamza, 29, moving from dev to solutions engineer* | Handle pushback and negotiation | Later (v3 debate/scenarios) |

**First user:** me. Every v1 decision is checked against "would I use this every day?"

**v1 user assumption:** technically comfortable enough to create a free Groq and Gemini API key with a 2-minute guide (BYOK). This holds for the primary segments, not for everyone, which is why the ads tier exists later.

## 4. Positioning

**SpeakRight is an interview-preparation and communication platform, not an English-learning app.** English and speech quality are one part of being interview-ready.

**Edge over competitors:**
1. **Completely free** via BYOK (and later, ads), which matters for South Asian users.
2. **Structure + confidence feedback**: STAR completeness and a confidence score built from measurable signals, not only pronunciation.
3. **Adaptive follow-ups** that react to what you actually said.
4. **Specific fixes, biggest problem first** ("6 of 8 statements ended with a rising tone. Drop your voice at the end."), not generic tips.

## 5. Business model

| Tier | Who pays for the AI | User gets | When |
|---|---|---|---|
| **Free, own key (BYOK)** | The user's own Groq + Gemini keys (free tiers available) | Unlimited sessions, no ads | **v1** |
| **Free with ads** | My keys, covered by rewarded video ads (AdMob) | X sessions/day; watch an ad to unlock more | v4 |
| **Pro** | Monthly subscription | No key, no ads, higher limits, cloud history, advanced reports | v4 |
| **Premium** | Higher subscription | Long realistic sessions, real-time voice model (Gemini Live), technical deep-dives, personal prep plan | v4+ |

**Why this order:** BYOK costs me nothing per session, needs no payments or ad integration, and lets me test the core value first. The architecture already routes all AI calls through the backend, so adding managed tiers later means swapping in the server's key rather than rewriting the app (see TRD §2).

**Rough unit economics (verify prices before Phase 4):**
- A 10-minute session costs about **$0.01–0.03** on managed keys (Groq Whisper turbo + Gemini Flash-Lite/Flash; TTS runs on the phone for free).
- A rewarded ad pays about **$0.002–0.01** per view in Pakistan/India (more in the US/UK) → **1–3 ads per session** cover the AI cost. Banner ads alone won't.
- BYOK still has a hosting cost, which is $0 in phases 1–3 (my laptop) and decided in Phase 4.

**Constraint:** provider free tiers belong to the key owner and can't be pooled to serve other users. So the ads tier needs my own **paid** key, daily per-user caps, and server-side verification of ad rewards.

## 6. Success metrics

| Phase | Metric | Target | How measured |
|---|---|---|---|
| v1 build | v1 feature-complete | Within 4 weeks at 1–2 h/day | PRD v1 acceptance criteria all pass |
| v1 / Phase 2 | **Turn latency** (end of answer → interviewer starts speaking) | p50 < 1.5 s, **p95 < 2 s** on home Wi-Fi | Logged per turn in the app (TRD §5) |
| Phase 2 | **My own usage** | ≥ 5 sessions/week for 2 weeks | Session history |
| Phase 2 | **My own improvement** | Confidence score +10 points and fillers/min down ≥ 30% vs. week 1 | Report trend |
| Phase 2 | **Scoring trust** | My hand-labels agree with the app on ≥ 80% of 20 answers (fillers, STAR parts) | Manual labelling exercise (TRD §10) |
| Phase 3 | **Retention: the key test** | ≥ 5 of 10 testers do ≥ 3 sessions in 14 days **without reminders** | Tester self-report + screenshots of history |
| Phase 3 | **Feedback usefulness** | ≥ 70% rate feedback "specific and useful" ≥ 4/5 | Short form after testing |
| Portfolio (G1) | Demo-ready | README, architecture diagram, 2-min demo video, open-source backend | Repo |

**Decision gate after Phase 3:** if the retention target is missed, keep SpeakRight as a portfolio piece and don't build ads, payments or the Play Store.

## 7. Scope by version (business view)

| Version | Business purpose | Contents (detail in PRD) |
|---|---|---|
| **v1** | Prove the core loop; portfolio centrepiece | Live turn-based interview, report (answer quality, STAR, fillers, pace, pitch, pauses, confidence), retry an answer; BYOK only |
| v2 | Deeper speech coaching | Pronunciation (Azure), Read and Speak, grammar, CV-based questions, progress charts |
| v3 | Stickiness | Debate and scenarios, interviewer personalities, readiness score, Quick Drill, streaks |
| v4 | Monetise and launch | Ads tier, Pro/Premium, Gemini Live mode, Play Store ($25 developer account) |

## 8. Assumptions

| # | Assumption | If wrong… | How we test it |
|---|---|---|---|
| A1 | Primary users can create free Groq + Gemini keys with a 2-minute guide | v1 audience shrinks to developers | Phase 3: watch 3 friends set up from scratch |
| A2 | Groq and Gemini free tiers stay usable for one person's daily practice | BYOK breaks; users need paid keys | Monitor rate-limit errors in Phase 2 |
| A3 | Whisper keeps fillers ("umm") when given a filler-heavy prompt | The filler metric, and part of the confidence score, is unreliable | Week-1 test on 10 recordings (TRD §10) |
| A4 | Turn latency can stay < 2 s with a laptop backend and a free-tier LLM | The conversation feels broken | Week-2 latency measurement |
| A5 | Silero VAD runs on my Android phone alongside recording | End-of-turn detection must be redesigned | Week-1 spike; **stop and report if it fails** |
| A6 | Simple, explainable formulas (fillers/min, pitch variation, rising endings) track how confident someone sounds | Scores feel arbitrary | Phase 2 tuning on my own recordings |
| A7 | People will come back to practise without reminders | No product, only a portfolio piece | Phase 3 retention metric |

## 9. Risks

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| **Scope creep** (three products in one) | High | High | Ship v1 fully before anything else; PRD lists v1 "won't do" items; weekly cut list (PRD §6) |
| **Latency > 2 s** | Medium | High | Latency budget per stage (TRD §5); measure from week 2; short interviewer replies; faster model for live turns |
| **Scoring feels wrong** | Medium | High | Transparent formulas with evidence ("6 of 8 statements…"); tune in Phase 2; label my own data |
| **User API key leak** | Low | High (trust) | Key never stored, logged or returned by the backend; redaction + leak test; recommend a separate capped key (TRD §8) |
| **Provider changes** (models renamed, free tiers cut) | Medium | Medium | Provider interfaces per capability; model names in config, not code |
| **VAD doesn't work on device** | Medium | Medium | Always-visible "Done" button works regardless; week-1 spike |
| **Time: job search vs. project** | High | Medium | Fixed 1–2 h/day; v1 sized to ~35–40 hours |
| **Cost abuse on the ads tier** (later) | Medium | High | Daily caps, server-side reward verification, rate limits |
| **Competition** (Yoodli, Final Round AI, ELSA) | Certain | Low for G1/G2 | Different edge (free, structure + confidence, South Asia focus); portfolio value doesn't depend on winning |
| **Privacy concerns** (voice data) | Medium | Medium | No audio kept on the server; on-device history with auto-delete; clear notice that Groq/Gemini process audio |

## 10. Stakeholders

| Who | Interest |
|---|---|
| Me (developer, first user) | Portfolio, practice, learning |
| 5–10 friends (Phase 3 testers) | Free practice; honest feedback |
| Future interviewers / recruiters | A project with real engineering decisions to discuss |
| Groq, Google (providers) | Their terms of service and free-tier limits apply to BYOK use |
