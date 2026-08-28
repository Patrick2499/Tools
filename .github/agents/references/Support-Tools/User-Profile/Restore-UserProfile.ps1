#requires -Version 5.1
# See Restore-UserProfile.md for purpose, safety requirements, and usage examples.

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
    [string] $BackupPath,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $DestinationProfilePath,

    [Parameter(Mandatory = $true)]
    [switch] $ConfirmRestore
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not $ConfirmRestore) {
    throw 'Specify -ConfirmRestore only after verifying the source backup and destination profile path.'
}

if (-not (Test-IsAdministrator)) {
    $elevatedArguments = @(
        '-NoProfile'
        '-ExecutionPolicy'
        'Bypass'
        '-File'
        ('"{0}"' -f $PSCommandPath)
        '-BackupPath'
        ('"{0}"' -f $BackupPath)
        '-DestinationProfilePath'
        ('"{0}"' -f $DestinationProfilePath)
        '-ConfirmRestore'
    )

    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $elevatedArguments | Out-Null
    }
    catch {
        Write-Error "Elevation was cancelled or failed: $($_.Exception.Message)"
        exit 1
    }

    exit
}

$backupRoot = (Resolve-Path -LiteralPath $BackupPath).Path
$manifestPath = Join-Path -Path $backupRoot -ChildPath 'BackupManifest.json'
if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
    throw "BackupManifest.json was not found in '$backupRoot'."
}

$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
if ($manifest.SchemaVersion -ne 1) {
    throw "Unsupported backup schema version: $($manifest.SchemaVersion)."
}

if (-not (Test-Path -LiteralPath $DestinationProfilePath)) {
    New-Item -Path $DestinationProfilePath -ItemType Directory -Force | Out-Null
}
$destinationRoot = (Resolve-Path -LiteralPath $DestinationProfilePath).Path

Write-Warning "Restoring profile data from '$backupRoot' to '$destinationRoot'."
Write-Warning 'Close applications using the destination profile before continuing.'

$logPath = Join-Path -Path $backupRoot -ChildPath 'Restore-Robocopy.log'
$robocopyArguments = @(
    $backupRoot
    $destinationRoot
    '/E'
    '/COPY:DAT'
    '/DCOPY:DAT'
    '/XJ'
    '/ZB'
    '/R:2'
    '/W:2'
    '/MT:8'
    '/TEE'
    "/LOG:$logPath"
    '/XF'
    'BackupManifest.json'
    'Robocopy.log'
    'Restore-Robocopy.log'
)

& robocopy.exe @robocopyArguments
$robocopyExitCode = $LASTEXITCODE
if ($robocopyExitCode -ge 8) {
    throw "Robocopy reported a restore failure with exit code $robocopyExitCode. Review $logPath."
}

Write-Output "Profile restore completed with Robocopy exit code $robocopyExitCode."
Write-Output "Restore log: $logPath"
Write-Output 'Sign in to the destination profile and recreate Office 365, browser, and other application credentials.'
