# Run the app on the phone with the dev config, after restoring the adb forward.
# Usage (repo root):  powershell -ExecutionPolicy Bypass -File tool\run-phone.ps1
# The backend must be running:  cd backend; .venv\Scripts\activate; uvicorn app.main:app --port 8000

$ErrorActionPreference = 'Stop'
& "$PSScriptRoot\adb-reverse.ps1"
flutter run --dart-define-from-file=config/dev.json @args
