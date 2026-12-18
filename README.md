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

## Status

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

## Voice pipeline

```
Phone: mic (16 kHz) -> Silero VAD finds the end of your answer -> WAV
Backend: Whisper (words + timestamps) -> interviewer LLM (next question, strict JSON)
Phone: the question is spoken -> the mic listens again
After the interview: Gemini rates the content, Python measures pace, fillers, pauses and pitch
                     -> a fixed formula in Python combines both into the scores
```

| Step | Default | Alternative |
|---|---|---|
| End of answer | Silero VAD on the phone, 3 s of silence (1-6 s setting) | "Done" button |
| Speech to text | Groq `whisper-large-v3-turbo` | Whisper tiny.en on the phone; falls back to Groq if it fails |
| Interviewer | Groq `gpt-oss-120b` | Gemini Flash-Lite as automatic backup |
| Voice | The phone's own text-to-speech | Gemini TTS, or Indic Tiny TTS on the backend |
| Report | Gemini Flash-Lite judges the content | Groq `gpt-oss-120b` as backup |

Measured during development:
- **Reply time:** median 1.68 s from the end of an answer to the spoken reply, over 9 turns on the phone ([TRD](docs/TRD.md)).
- **Fillers:** Whisper usually removes "um" and "uh". A filler-heavy prompt raised the share kept from 8% to 83% by count, or 61% when matched by time (10 clips, 36 fillers; [results](docs/SPIKE-week1-fillers-podcast.md)).

## Tech stack

- **App:** Flutter, Riverpod, sqflite, dio, `vad` (Silero), flutter_secure_storage
- **Backend:** Python 3.11, FastAPI, httpx, librosa, ONNX Runtime
- **Storage:** SQLite and recordings on the phone; the backend is stateless

## Run it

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
