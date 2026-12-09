# Push mirror to Community git via bash script (I2P HTTP proxy).
# Set credentials in the shell — do not commit them:
#
#   $env:I2P_HTTP_PROXY = "http://127.0.0.1:4444"
#   $env:I2P_GIT_USER = "your_user"
#   $env:I2P_GIT_PASSWORD = "your_password"
#   .\scripts\sync-community-i2p-git.ps1
#
# Or prompt for password:
#   $env:I2P_GIT_USER = "your_user"
#   $env:I2P_GIT_PASSWORD = Read-Host "I2P git password" -AsSecureString
#   ... (see below for secure string export)

param(
    [string]$Proxy = $(if ($env:I2P_HTTP_PROXY) { $env:I2P_HTTP_PROXY } else { "http://127.0.0.1:4444" })
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

if (-not $env:I2P_GIT_USER) {
    Write-Error "Set `$env:I2P_GIT_USER first."
}

if (-not $env:I2P_GIT_PASSWORD) {
    $secure = Read-Host "I2P_GIT_PASSWORD" -AsSecureString
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try {
        $env:I2P_GIT_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    } finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    }
}

$env:I2P_HTTP_PROXY = $Proxy
$bash = Get-Command bash -ErrorAction SilentlyContinue
if (-not $bash) {
    Write-Error "bash not found. Install Git for macOS or run from Terminal with bash."
}

Push-Location $root
try {
    & bash "./scripts/sync-community-i2p-git.sh"
} finally {
    Remove-Item Env:I2P_GIT_PASSWORD -ErrorAction SilentlyContinue
    Pop-Location
}