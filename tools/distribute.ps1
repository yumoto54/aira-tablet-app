# Build release APK and upload to Firebase App Distribution.
# Usage:
#   .\tools\distribute.ps1 -AppId "1:123:android:abc" -Group "testers" -Notes "memo"
# Requires: firebase CLI (npm i -g firebase-tools; firebase login), android\key.properties for real signing.
# NOTE: keep this file ASCII only (Windows PowerShell 5.1 breaks on UTF-8 without BOM).
param(
  [Parameter(Mandatory=$true)][string]$AppId,
  [string]$Group = "testers",
  [string]$Notes = "",
  [string]$Flutter = "C:\dev\flutter\bin\flutter.bat",
  # Distribution builds ask for an activation code (no embedded host key is used).
  [bool]$ForceActivation = $true
)
$ErrorActionPreference = "Stop"
if (-not (Test-Path "android\key.properties")) {
  Write-Warning "android\key.properties not found: debug signing (do not use for production)."
}
$defs = @()
# Pass the pubspec version (e.g. 1.0.0+3) so the dashboard shows the real app version.
$ver = (Select-String -Path "pubspec.yaml" -Pattern '^version:\s*(\S+)').Matches[0].Groups[1].Value
if ($ver) { $defs += "--dart-define=APP_VERSION=$ver" }
if ($ForceActivation) { $defs += "--dart-define=FORCE_ACTIVATION=true" }
& $Flutter build apk --release @defs
if ($LASTEXITCODE -ne 0) { throw "build failed" }
$apk = "build\app\outputs\flutter-apk\app-release.apk"
firebase appdistribution:distribute $apk --app $AppId --groups $Group --release-notes $Notes
