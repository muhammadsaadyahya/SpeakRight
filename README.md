# SpeakRight

An AI interview coach for Android. An interviewer asks questions out loud, listens to your spoken answers and asks follow-ups. Afterwards you get a report on **what** you said (correctness, structure) and **how** you said it (pace, fillers, pauses, pitch, confidence).

Flutter app + FastAPI backend. You bring your own Groq and Gemini API keys.

**How it was built:** with Claude Code, which wrote most of the code. I made the product and design decisions and did the hands-on testing on my own phone.

## 🎥 Project Demo

https://github.com/user-attachments/assets/edc2eb4e-331d-40a6-9347-6ae94ded724f

Recorded on my phone with real AI replies. Answers are shortened, and the first question was chosen in advance from one the app had asked earlier.

| New interview | Live interview | Report | Technical prep |
|---|---|---|---|
| ![New interview screen](docs/screenshots/new-interview.png) | ![Interviewer listening to an answer](docs/screenshots/interview.png) | ![Feedback report with scores](docs/screenshots/report.png) | ![Technical prep areas](docs/screenshots/technical-prep.png) |

## Features

- **Spoken mock interviews** for 9 roles, at 4 levels, lasting 5, 15 or 30 minutes. The interviewer asks follow-ups based on what you said.
- **A report after each interview:** what you said (correctness, structure) and how you said it (pace, fillers, pauses, pitch).
- **Technical prep:** answer one question at a time and get a checklist result. It has 10 areas, 167 topics and 2,055 questions.
- **Learn:** short speaking exercises.

## Architecture

```mermaid
flowchart TB
    MIC["Phone<br/>microphone"] --> VAD["Phone<br/>Silero VAD finds the<br/>end of the answer"]
    VAD --> CTRL["Phone<br/>interview controller"]
    CTRL <--> LOCAL[("Phone<br/>SQLite +<br/>recordings")]
    CTRL <-->|each answer| TURN["Backend<br/>interview<br/>engine"]
    CTRL <-->|background| AC["Backend<br/>pitch and<br/>volume"]
    CTRL <-->|at the end| REPORT["Backend<br/>report and<br/>scores"]
    TURN --> GROQ["Groq<br/>Whisper + LLM"]
    TURN --> GEMINI["Gemini<br/>report, voice,<br/>backup LLM"]
    REPORT --> GEMINI
```

### One interview turn

```mermaid
%%{init: {"sequence": {"wrap": true, "width": 105, "actorMargin": 12, "messageMargin": 22, "noteMargin": 6}}}%%
sequenceDiagram
    actor U as You
    participant A as App
    participant B as Backend
    participant G as Groq

    A->>U: Speaks the question
    U->>A: Answers out loud
    Note over A: 3 s of silence ends it
    A->>B: Recording + interview state
    B->>G: Whisper: speech to text
    G-->>B: Words with times
    Note over B: Python decides: follow-up, next topic or close
    B->>G: One LLM call
    G-->>B: Next question as JSON
    Note over B: Checks the reply, updates the state
    B-->>A: Transcript, next question, new state
    A->>U: Speaks the next question
    par While you answer
        A->>B: Same recording for pitch and volume
        B-->>A: Results, saved on the phone
    end
```

If Groq's language model fails, the backend uses Gemini Flash-Lite for that turn.

| Step | Default | Alternative |
|---|---|---|
| End of answer | Silero VAD on the phone, 3 s of silence (1-6 s setting) | "Done" button |
| Speech to text | Groq `whisper-large-v3-turbo` | Whisper tiny.en on the phone; falls back to Groq if it fails |
| Interviewer | Groq `gpt-oss-120b` | Gemini Flash-Lite as automatic backup |
| Voice | The phone's own text-to-speech | Gemini TTS, or Indic Tiny TTS on the backend |
| Report | Gemini Flash-Lite judges the content | Groq `gpt-oss-120b` as backup |

## Key design decisions

- **Python sets the rules, the LLM writes the words.** Code decides when to stop, which topic comes next and how many follow-ups are allowed (at most 2). The LLM can't run over time or get stuck on one question.
- **One LLM call per answer.** It judges the answer and writes the next question together, because a second call would add a pause to a spoken conversation.
- **The backend stores nothing.** The app sends the interview state and your API keys with each request. Your recordings and history stay on your phone.
- **Scores come from fixed formulas.** The LLM rates the content, then Python combines the ratings with the measured pace, fillers and pauses. Sentence endings are shown but not scored, because that check was right only 7 times out of 12.

## Tech stack

- **App:** Flutter, Riverpod, sqflite, dio, `vad` (Silero), flutter_secure_storage
- **Backend:** Python 3.11, FastAPI, httpx, librosa, ONNX Runtime
- **Storage:** SQLite and recordings on the phone; the backend is stateless

## Results

Measured during development:
- **Reply time:** median 1.68 s from the end of an answer to the spoken reply, over 9 turns on the phone ([TRD](docs/TRD.md)).
- **Fillers:** Whisper usually removes "um" and "uh". A filler-heavy prompt raised the share kept from 8% to 83% by count, or 61% when matched by time (10 clips, 36 fillers; [results](docs/SPIKE-week1-fillers-podcast.md)).

## How to run

You need Python 3.11, Flutter 3.50.1, an Android phone with USB debugging, and Groq and Gemini API keys (entered in the app). Commands are for Windows PowerShell.

Backend:
```powershell
cd backend
py -3.11 -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env
uvicorn app.main:app --host 127.0.0.1 --port 8000
```
The first start downloads the Indian voice model (about 90 MB) in the background.

App, in a second terminal at the repo root:
```powershell
powershell -ExecutionPolicy Bypass -File tool\run-phone.ps1
```
This forwards port 8000 from the phone to the laptop, then runs the app.

## Tests

```powershell
cd backend; pytest      # 202 passed
flutter test            # 84 passed (from the repo root)
```
Results from 19 December 2026. The tests use fake providers, so they need no API keys. One of them checks that keys never reach logs or responses.

## Status and limits

A working prototype, tested mostly with one voice on one phone (Samsung Galaxy A15). It is not on the Play Store and has no hosted backend.

**Used on the phone with the current build** (Flutter 3.50.1)
- Short AI Engineer interviews with follow-ups, in the Gemini voice
- Feedback report and interview history
- Technical prep: one question, from the spoken answer to the checklist result

**Used on the phone before the Flutter upgrade**
- The other 8 interview roles, 4 levels, 5/15/30 minutes
- Learn speaking exercises
- Hold to think during an interview

**Built, but not yet tested on a device** (automated tests only)
- On-phone transcription with Whisper tiny.en
- Free Indian English voice, and the chosen voice in Retry and Learn
- Hold to think in Retry, Learn and Technical prep
- Retrying an answer with a before/after comparison
- Most of Technical prep: it has 10 areas, 167 topics and 2,055 questions

**Not finished**
- Scoring weights are starting points, not validated on a large dataset
- Rising or falling sentence endings are experimental (7 of 12 correct), so they are shown but not scored
- The Technical prep questions were drafted with AI and still need a full review
- iOS is untested

## Privacy

- API keys are kept in the phone's secure storage and sent with each request. The backend never stores or logs them.
- The backend keeps no audio. Recordings stay on the phone and are deleted after 7 days by default.
- Groq and Google process audio and text under their own policies.

## Docs

[Idea](docs/IDEA.md) · [Business requirements](docs/BRD.md) · [Product requirements](docs/PRD.md) · [Technical design](docs/TRD.md) · [Mic and VAD tests](docs/SPIKE-week1-mic.md) · [Backend](backend/README.md)

## Third-party credits

- **Silero VAD** model (`assets/vad/`): Silero Team, MIT, https://github.com/snakers4/silero-vad
- **Indic Tiny TTS** by Sulabh Katiyar, https://huggingface.co/sulabhkatiyar/indic-tiny-tts-english. Code MIT (included in `backend/app/vendor/`, import paths changed); model weights CC-BY-4.0 (downloaded, not included). Trained on the LIMMITS 2024 / SYSPIN corpus, © Indian Institute of Science, Bangalore, CC-BY-4.0. Details in its [licence file](backend/app/vendor/indic_tiny_tts/LICENSE.md).
- **Fonts:** Inter and Plus Jakarta Sans, SIL Open Font License (`assets/fonts/`)
