param(
    [Parameter(Mandatory = $true)]
    [string]$ApiUrl,
    [int]$BuildNumber = 0
)

$ErrorActionPreference = "Stop"

$uri = $null
if (-not [System.Uri]::TryCreate($ApiUrl.Trim(), [System.UriKind]::Absolute, [ref]$uri)) {
    throw "ApiUrl must be an absolute HTTPS URL."
}
if ($uri.Scheme -ne "https") {
    throw "Production builds require an HTTPS ApiUrl. Got: $($uri.Scheme)"
}

if (-not (Test-Path "android\key.properties")) {
    throw "Missing android\key.properties. Copy android\key.properties.example and add your release keystore before building production."
}

$args = @(
    "build", "apk",
    "--release",
    "--target-platform", "android-arm64",
    "--no-pub",
    "--dart-define=AUREL_API_URL=$($uri.AbsoluteUri.TrimEnd('/'))"
)
if ($BuildNumber -gt 0) {
    $args += "--build-number=$BuildNumber"
}

& flutter @args
if ($LASTEXITCODE -ne 0) {
    throw "Flutter release build failed."
}

New-Item -ItemType Directory -Force -Path "dist" | Out-Null
$source = "build\app\outputs\flutter-apk\app-release.apk"
$target = "dist\aurel-release-arm64.apk"
Copy-Item $source $target -Force
Write-Host "Production APK: $target"
Write-Host "API URL: $($uri.AbsoluteUri.TrimEnd('/'))"
