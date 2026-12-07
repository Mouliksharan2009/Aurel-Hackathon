param(
    [string]$Serial = "",
    [string]$Apk = "dist\aurel-0.1-debug.apk",
    [int]$BackendPort = 8000,
    [switch]$Install,
    [switch]$Launch,
    [switch]$NoMirror
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$adb = Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe"
if (!(Test-Path $adb)) {
    $adb = (Get-Command adb -ErrorAction Stop).Source
}

$scrcpy = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages\Genymobile.scrcpy_Microsoft.Winget.Source_8wekyb3d8bbwe\scrcpy-win64-v5.0.1\scrcpy.exe"
if (!(Test-Path $scrcpy)) {
    $scrcpy = (Get-Command scrcpy -ErrorAction SilentlyContinue).Source
}

function Get-OnlineDevice {
    param([string]$Requested)
    $lines = & $adb devices |
        Select-String -Pattern "^\S+\s+device$" |
        ForEach-Object { ($_ -split "\s+")[0] }
    if ($Requested) {
        if ($lines -contains $Requested) { return $Requested }
        return $null
    }
    if ($lines.Count -eq 1) { return $lines[0] }
    $physical = $lines | Where-Object { $_ -notlike "emulator-*" } | Select-Object -First 1
    if ($physical) { return $physical }
    return ($lines | Select-Object -First 1)
}

$device = Get-OnlineDevice -Requested $Serial
if (!$device) {
    $offline = & $adb devices | Select-String "offline"
    if ($offline) {
        Write-Host "The phone is visible but ADB reports it offline." -ForegroundColor Yellow
        Write-Host "Unlock the phone, open Developer options, enable USB debugging,"
        Write-Host "replug the cable, and tap 'Allow' on the USB debugging prompt."
    } else {
        Write-Host "No online Android device found." -ForegroundColor Yellow
        Write-Host "Connect a phone with USB debugging enabled, or start an emulator."
    }
    exit 1
}

Write-Host "Using device: $device"
& $adb -s $device reverse "tcp:$BackendPort" "tcp:$BackendPort" | Out-Null
Write-Host "ADB reverse configured for http://127.0.0.1:$BackendPort"

$package = "ai.aurel.aurel"
$installed = (& $adb -s $device shell pm list packages $package) -match [regex]::Escape("package:$package")
if ($Install -or !$installed) {
    $apkPath = (Resolve-Path (Join-Path $root $Apk)).Path
    Write-Host "Freeing Android cache space..."
    & $adb -s $device shell pm trim-caches 8G | Out-Null
    Write-Host "Installing $apkPath"
    & $adb -s $device install -r $apkPath
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Streamed install failed; retrying with a pushed APK..." -ForegroundColor Yellow
        & $adb -s $device install --no-streaming -r $apkPath
    }
    if ($LASTEXITCODE -ne 0) {
        throw "APK installation failed. Check free storage and the USB connection."
    }
}

if ($Launch) {
    & $adb -s $device shell am force-stop $package
    & $adb -s $device shell am start -n "$package/.MainActivity" | Out-Null
    Write-Host "AUREL launched."
}

if (!$NoMirror) {
    if (!$scrcpy -or !(Test-Path $scrcpy)) {
        throw "scrcpy is not installed. Run: winget install --id Genymobile.scrcpy -e"
    }
    Write-Host "Starting precise mouse/keyboard control with scrcpy..."
    Write-Host "Click targets normally; type directly into selected fields. Clipboard sync is enabled by scrcpy by default."
    & $scrcpy -s $device --no-audio --stay-awake --max-fps=60 --max-size=1080 --window-title="AUREL - $device"
}
