# SpeakRight

AI interview and communication coach: practise spoken, adaptive mock interviews and get feedback on **what you said** (content, STAR structure) and **how you said it** (pace, fillers, pitch, pauses, confidence).

Flutter app (repo root) + FastAPI backend ([backend/](backend/)). Bring-your-own-key (Groq Whisper + Gemini) in v1.

> Status: **v1, week 1**. Backend skeleton, key verification, provider interfaces, on-device database, turn detection and the microphone spike (Mic Lab).

## Docs
- [docs/IDEA.md](docs/IDEA.md): product idea and locked v1 decisions
- [docs/BRD.md](docs/BRD.md) · [docs/PRD.md](docs/PRD.md) · [docs/TRD.md](docs/TRD.md)
- [docs/SPIKE-week1-mic.md](docs/SPIKE-week1-mic.md): week-1 mic/VAD/filler spike

## Run it

**Backend** (Python 3.11):
```bash
cd backend
py -3.11 -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env        # config only; user keys arrive per request
uvicorn app.main:app --host 0.0.0.0 --port 8000
pytest                        # tests use fake providers: no keys, no network
```

**App** (real Android phone, USB or wireless debugging):
```bash
flutter run
flutter test
```
In debug builds the home screen has **Mic Lab (dev)** for the week-1 spike.

## Layout
```
lib/            Flutter app (core/, features/, providers/)
test/           Flutter tests
assets/vad/     Bundled Silero VAD v5 model (no CDN download)
backend/app/    FastAPI: api/, core/ (config, key redaction), providers/, analysis/
backend/tests/  pytest (incl. key-leak test)
backend/scripts filler_test.py, spike_mic_analyze.py
docs/           IDEA, BRD, PRD, TRD, spike reports
```

## Privacy and keys
- User API keys live only in `flutter_secure_storage` on the phone and travel per request in headers (`X-STT-Key`, `X-LLM-Key`). The backend never stores, logs or returns them.
- The backend keeps no audio. Recordings stay on the phone.
- Audio is processed by Groq and Google Gemini under their own policies.

## Third-party licences
- **Silero VAD** model (`assets/vad/silero_vad_v5.onnx`): © Silero Team, **MIT licence**, https://github.com/snakers4/silero-vad. The file is the v5 model as distributed for the `vad` Flutter package.
- Dart and Python packages: see `pubspec.yaml` / `backend/requirements.txt` for their own licences.
