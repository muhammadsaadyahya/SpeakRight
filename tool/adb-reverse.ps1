# Forward the phone's 127.0.0.1:8000 to this laptop's backend (port 8000) over adb.
#
# Why: Windows Firewall blocks incoming Wi-Fi connections on a "Public" network,
# and the VPN can block LAN traffic. `adb reverse` tunnels through the existing
# (TLS-encrypted) wireless-debugging link instead, so no firewall changes are needed
# and keys don't cross Wi-Fi as plain HTTP.
#
# The forward is lost whenever adb reconnects (phone restart, wireless debugging
# dropped), so VS Code runs this before every launch (.vscode/tasks.json) and
# tool/run-phone.ps1 runs it before `flutter run`.

$ErrorActionPreference = 'Stop'
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
if (-not (Test-Path $adb)) { $adb = 'adb' }

$devices = & $adb devices | Select-Object -Skip 1 | Where-Object { $_ -match '\tdevice$' } |
    ForEach-Object { ($_ -split "`t")[0] }
if (-not $devices) {
    Write-Error 'No phone connected to adb. Reconnect wireless debugging (adb pair / adb connect) or plug in USB.'
}
foreach ($d in $devices) {
    & $adb -s $d reverse tcp:8000 tcp:8000 | Out-Null
    Write-Output "adb reverse OK on $d : phone 127.0.0.1:8000 -> laptop :8000"
}
