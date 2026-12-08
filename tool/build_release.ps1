param(
    [Parameter(Mandatory = $true)]
    [string]$ApiBaseUrl
)

$ErrorActionPreference = 'Stop'
$uri = $null
if (-not [Uri]::TryCreate($ApiBaseUrl, [UriKind]::Absolute, [ref]$uri) -or
    $uri.Scheme -ne 'https' -or -not $uri.Host -or
    $uri.UserInfo -or $uri.Query -or $uri.Fragment) {
    throw 'ApiBaseUrl must be an HTTPS origin or base path without credentials, query, or fragment.'
}

$workspace = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$keyFile = Join-Path $workspace 'app/android/key.properties'
if (-not (Test-Path -LiteralPath $keyFile)) {
    throw 'Create the ignored app/android/key.properties with a private release keystore before building an APK.'
}
$keyProperties = Get-Content -LiteralPath $keyFile -Raw
foreach ($name in @('storeFile', 'storePassword', 'keyAlias', 'keyPassword')) {
    if ($keyProperties -notmatch "(?m)^$name=.+$") {
        throw "Missing $name in app/android/key.properties."
    }
}

function Run-Checked([string]$program, [string[]]$arguments) {
    & $program @arguments
    if ($LASTEXITCODE -ne 0) { throw "$program failed with exit code $LASTEXITCODE" }
}

Push-Location $workspace
try {
    Run-Checked 'npm.cmd' @('run', 'check')
    Run-Checked 'npm.cmd' @('test', '--workspace', 'backend')

    Push-Location 'app'
    try {
        Run-Checked 'flutter.bat' @('analyze')
        Run-Checked 'flutter.bat' @('test')
        Run-Checked 'flutter.bat' @('build', 'web', '--release', "--dart-define=API_BASE_URL=$ApiBaseUrl")
        Run-Checked 'node' @('tool/verify_web_offline.mjs')
        Run-Checked 'flutter.bat' @('build', 'apk', '--release', "--dart-define=API_BASE_URL=$ApiBaseUrl")
    } finally { Pop-Location }

    Push-Location 'admin'
    try {
        Run-Checked 'flutter.bat' @('analyze')
        Run-Checked 'flutter.bat' @('test')
        Run-Checked 'flutter.bat' @('build', 'web', '--release', "--dart-define=API_BASE_URL=$ApiBaseUrl")
    } finally { Pop-Location }

    $apk = Join-Path $workspace 'app/build/app/outputs/flutter-apk/app-release.apk'
    $sdkRoot = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } elseif ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { $null }
    if (-not $sdkRoot) { throw 'Set ANDROID_HOME or ANDROID_SDK_ROOT to verify the Android signature.' }
    $signer = Get-ChildItem -LiteralPath (Join-Path $sdkRoot 'build-tools') -Directory |
        Sort-Object Name -Descending |
        ForEach-Object { Join-Path $_.FullName 'apksigner.bat' } |
        Where-Object { Test-Path -LiteralPath $_ } |
        Select-Object -First 1
    if (-not $signer) { throw 'Android build-tools apksigner.bat is required.' }
    Run-Checked $signer @('verify', '--verbose', $apk)
    $digest = (Get-FileHash -Algorithm SHA256 -LiteralPath $apk).Hash
    Write-Host "APK SHA-256: $digest"
    Write-Host 'Release builds: app/build/app/outputs/flutter-apk/app-release.apk, app/build/web, admin/build/web'
    Write-Host 'Run backend integration tests with TEST_DATABASE_URL set to a disposable local PostgreSQL database.'
} finally { Pop-Location }
