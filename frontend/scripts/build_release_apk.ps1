# Release APK: same app code as Chrome, but API must be reachable from the phone.
# Bundled assets/app.env often uses 127.0.0.1 for laptop dev — that breaks on a real device.
# This script passes production API via --dart-define (overrides app.env at runtime).
#
# Usage (from repo root):
#   cd Bhojan-app\frontend
#   .\scripts\build_release_apk.ps1
#
# Custom API:
#   $env:RELEASE_API_BASE_URL = "http://YOUR_HOST"; .\scripts\build_release_apk.ps1

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot\..

$api = $env:RELEASE_API_BASE_URL
if (-not $api -or $api.Trim() -eq "") {
  $api = "http://187.127.160.79"
}

Write-Host "Building release APK with API_BASE_URL=$api" -ForegroundColor Cyan

flutter build apk --release `
  --dart-define=API_BASE_URL=$api

Write-Host "Output: build\app\outputs\flutter-apk\app-release.apk" -ForegroundColor Green
