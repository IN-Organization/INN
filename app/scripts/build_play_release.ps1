# Builds a Play-ready release AAB with a production HTTPS API URL.
# Usage:
#   .\scripts\build_play_release.ps1 -ApiUrl "https://api.yourdomain.com"
# Or copy dart_defines.production.json.example → dart_defines.production.json and run without -ApiUrl.

param(
    [string]$ApiUrl = ""
)

$ErrorActionPreference = "Stop"
$appRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $appRoot

$definesFile = Join-Path $appRoot "dart_defines.production.json"

if ([string]::IsNullOrWhiteSpace($ApiUrl)) {
    if (-not (Test-Path $definesFile)) {
        Write-Error @"
No -ApiUrl provided and dart_defines.production.json is missing.

1. Copy dart_defines.production.json.example to dart_defines.production.json
2. Set INN_API_URL to your live HTTPS backend (no trailing slash)
3. Run this script again

Or: .\scripts\build_play_release.ps1 -ApiUrl `"https://api.yourdomain.com`"
"@
    }
    $json = Get-Content $definesFile -Raw | ConvertFrom-Json
    $ApiUrl = $json.INN_API_URL
}

$ApiUrl = $ApiUrl.Trim().TrimEnd('/')

if ($ApiUrl -notmatch '^https://') {
    Write-Error "INN_API_URL must use HTTPS for Play releases. Got: $ApiUrl"
}

$blocked = @(
    'localhost',
    '127.0.0.1',
    '10.0.2.2',
    'ngrok',
    '192.168.',
    '10.',
    'onrender.com'
)
foreach ($pattern in $blocked) {
    if ($ApiUrl -match [regex]::Escape($pattern)) {
        Write-Error "INN_API_URL must not be a dev/staging host ($pattern). Use your public production API."
    }
}

Write-Host "Building release AAB with INN_API_URL=$ApiUrl"
flutter build appbundle --release --dart-define=INN_API_URL=$ApiUrl

Write-Host ""
Write-Host "Upload: build\app\outputs\bundle\release\app-release.aab"
