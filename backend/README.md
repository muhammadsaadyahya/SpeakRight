# SpeakRight backend (FastAPI, Python 3.11)

Stateless API: provider calls (Groq Whisper, Gemini), interview engine and scoring. See [../docs/TRD.md](../docs/TRD.md).

```bash
py -3.11 -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env
uvicorn app.main:app --host 0.0.0.0 --port 8000   # phone on the same Wi-Fi uses http://<laptop-IP>:8000
pytest
```

## Endpoints (week 1)
| | |
|---|---|
| `GET /health` | `{status, version}` |
| `POST /v1/keys/verify` | Headers `X-STT-Key` (Groq) and/or `X-LLM-Key` (Gemini) → `{stt: {ok, code, message}, llm: {...}}`. Nothing stored |

## Key safety (TRD §8)
- Keys come only from request headers, go straight into a provider object for that request, and are sent to providers in headers (`Authorization: Bearer`, `x-goog-api-key`), never in URLs.
- `app/core/redaction.py` redacts keys from **every** log record and traceback (exact per-request values + key-shaped patterns).
- Unhandled errors return a generic `INTERNAL` error; provider error text is never copied into responses.
- `tests/test_key_leak.py` forces failures (including an exception message that contains the key) and asserts the key appears in no log and no response.

## Scripts (use your own dev key from `.env`)
- `scripts/filler_test.py`: does Whisper keep "umm"s? (week-1 test)
- `scripts/spike_mic_analyze.py`: analyses Mic Lab recordings (see `docs/SPIKE-week1-mic.md`)

Windows + Avast: Avast's HTTPS scanning breaks certificate checks for pip and for calls to Groq/Gemini. Turn it off or add exclusions for `pypi.org`, `files.pythonhosted.org`, `api.groq.com`, `generativelanguage.googleapis.com`.
