# 配布用ビルド → Firebase App Distribution にアップロード
# 使い方(PowerShell):
#   .\tools\distribute.ps1 -AppId "1:123456789:android:abcdef" -Group "testers" -Notes "起動コード対応"
# 事前: android\key.properties(署名)、firebase CLI(npm i -g firebase-tools; firebase login)
param(
  [Parameter(Mandatory=$true)][string]$AppId,
  [string]$Group = "testers",
  [string]$Notes = "",
  [string]$Flutter = "C:\dev\flutter\bin\flutter.bat"
)
$ErrorActionPreference = "Stop"
if (-not (Test-Path "android\key.properties")) {
  Write-Warning "android\key.properties がありません。debug署名になります(配布用には使わないでください)。"
}
& $Flutter build apk --release
if ($LASTEXITCODE -ne 0) { throw "build failed" }
$apk = "build\app\outputs\flutter-apk\app-release.apk"
firebase appdistribution:distribute $apk --app $AppId --groups $Group --release-notes $Notes
