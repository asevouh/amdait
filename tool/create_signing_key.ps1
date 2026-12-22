# Creates the permanent release key and android/key.properties.
# Kept in ASCII because Windows PowerShell 5.1 misreads UTF-8 without a BOM.
param(
    [string]$KeystorePath = (Join-Path $HOME 'keystores\amdait-release.jks'),
    [string]$PropertiesPath = (Join-Path $PSScriptRoot '..\android\key.properties')
)
$ErrorActionPreference = 'Stop'
$alias = 'amdait'

foreach ($path in $KeystorePath, $PropertiesPath) {
    if (Test-Path -LiteralPath $path) {
        throw "$path already exists. Replacing the key would make updates impossible, so nothing was changed."
    }
}

$candidates = @(
    'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe'
    if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME 'bin\keytool.exe' }
)
$keytool = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $keytool) { $keytool = (Get-Command keytool).Source }

function Read-Password([string]$prompt) {
    $secure = Read-Host $prompt -AsSecureString
    (New-Object System.Net.NetworkCredential('', $secure)).Password
}

$password = Read-Password 'New password for the signing key'
# Gradle reads the file as Latin-1, so anything beyond ASCII would be garbled.
if ($password -cnotmatch '^[\x21-\x7E]{8,}$') {
    throw 'Use at least 8 English letters, digits or symbols, without spaces.'
}
if ($password -cne (Read-Password 'Repeat the password')) {
    throw 'The passwords do not match. Nothing was created.'
}

New-Item -ItemType Directory -Force -Path (Split-Path $KeystorePath) | Out-Null
try {
    # Passed through the environment to stay out of the process list.
    $env:AMDAIT_KEY_PASSWORD = $password
    # keytool reports progress on stderr, which must not count as a failure.
    $ErrorActionPreference = 'Continue'
    & $keytool -genkeypair -keystore $KeystorePath -storetype PKCS12 -alias $alias `
        -keyalg RSA -keysize 4096 -validity 10950 -dname 'CN=Amdait' `
        -storepass:env AMDAIT_KEY_PASSWORD -keypass:env AMDAIT_KEY_PASSWORD
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE -ne 0) { throw 'keytool could not create the key.' }
} finally {
    Remove-Item Env:AMDAIT_KEY_PASSWORD -ErrorAction SilentlyContinue
}

# A backslash starts an escape sequence in a properties file.
$escaped = $password.Replace('\', '\\')
$storeFile = (Resolve-Path -LiteralPath $KeystorePath).ProviderPath.Replace('\', '/')
$lines = "storeFile=$storeFile", "storePassword=$escaped", "keyAlias=$alias", "keyPassword=$escaped"
Set-Content -LiteralPath $PropertiesPath -Value $lines -Encoding ascii

Write-Host ''
Write-Host "Key:      $storeFile"
Write-Host 'Settings: android/key.properties (ignored by Git)'
Write-Host 'Back up the key file and the password in a safe place now.'
