# Run in Windows PowerShell. Uses the one USB device, never an emulator.
[CmdletBinding()]
param(
    [string]$AdbPath = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe",
    [switch]$SkipInstall
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$Apk = Join-Path $RepoRoot 'apps/mobile/build/app/outputs/flutter-apk/zmen-phone-debug.apk'
$Images = Join-Path $RepoRoot 'output/ai-test-images'

if (-not (Test-Path -LiteralPath $AdbPath)) {
    throw 'ADB was not found. Pass -AdbPath with the path to Android SDK platform-tools/adb.exe.'
}

function Invoke-PhoneAdb {
    param([string[]]$AdbArgs)
    & $AdbPath -d @AdbArgs
    if ($LASTEXITCODE -ne 0) {
        throw 'ADB failed. Connect one USB phone, enable USB debugging, and accept its authorization prompt.'
    }
}

Invoke-PhoneAdb -AdbArgs @('get-state')
if (-not $SkipInstall -and -not (Test-Path -LiteralPath $Apk)) {
    throw 'Phone APK missing. Build it using docs/PHONE_TESTING.md first.'
}

foreach ($Port in @(8000, 8080, 9099)) {
    Invoke-PhoneAdb -AdbArgs @('reverse', "tcp:$Port", "tcp:$Port")
}

if (-not $SkipInstall) {
    Invoke-PhoneAdb -AdbArgs @('install', '-r', $Apk)
}

if (Test-Path -LiteralPath $Images) {
    Invoke-PhoneAdb -AdbArgs @('shell', 'mkdir', '-p', '/sdcard/Pictures/ZmenTest')
    foreach ($Image in Get-ChildItem -LiteralPath $Images -Filter '*.png') {
        $Remote = '/sdcard/Pictures/ZmenTest/' + $Image.Name
        Invoke-PhoneAdb -AdbArgs @('push', $Image.FullName, $Remote)
        Invoke-PhoneAdb -AdbArgs @('shell', 'am', 'broadcast', '-a',
            'android.intent.action.MEDIA_SCANNER_SCAN_FILE', '-d', "file://$Remote")
    }
}

Invoke-PhoneAdb -AdbArgs @('reverse', '--list')
Write-Host 'USB setup complete. Keep the cable connected and open ZMEN on your phone.'
Write-Host 'Keep the local Firebase emulator and AI server running. See docs/PHONE_TESTING.md.'
