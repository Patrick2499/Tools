#requires -Version 5.1
# See Restore-OutlookUserData.md for purpose, safety requirements, and usage examples.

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

if (-not $ConfirmRestore) {
    throw 'Specify -ConfirmRestore only after verifying the backup and destination profile paths.'
}

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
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
$manifestPath = Join-Path $backupRoot 'OutlookBackupManifest.json'
if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
    throw "OutlookBackupManifest.json was not found in '$backupRoot'."
}

$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
if ($manifest.SchemaVersion -ne 1) {
    throw "Unsupported Outlook backup schema version: $($manifest.SchemaVersion)."
}

if (-not (Test-Path -LiteralPath $DestinationProfilePath)) {
    New-Item -Path $DestinationProfilePath -ItemType Directory -Force | Out-Null
}
$destinationRoot = (Resolve-Path -LiteralPath $DestinationProfilePath).Path

function Copy-BackupFolder {
    param(
        [Parameter(Mandatory = $true)] [string] $Source,
        [Parameter(Mandatory = $true)] [string] $Destination,
        [Parameter(Mandatory = $true)] [string] $LogPath
    )

    if (-not (Test-Path -LiteralPath $Source -PathType Container)) {
        Write-Output "Skipping missing backup folder: $Source"
        return
    }

    if (-not (Test-Path -LiteralPath $Destination)) {
        New-Item -Path $Destination -ItemType Directory -Force | Out-Null
    }

    & robocopy.exe $Source $Destination /E /COPY:DAT /DCOPY:DAT /XJ /ZB /R:2 /W:2 /MT:8 /TEE "/LOG+:$LogPath"
    if ($LASTEXITCODE -ge 8) {
        throw "Robocopy failed while restoring '$Source' with exit code $LASTEXITCODE."
    }
}

$logPath = Join-Path $backupRoot 'Restore-Robocopy.log'
Copy-BackupFolder -Source (Join-Path $backupRoot 'PST') -Destination (Join-Path $destinationRoot 'Documents\Outlook Files') -LogPath $logPath
Copy-BackupFolder -Source (Join-Path $backupRoot 'Signatures') -Destination (Join-Path $destinationRoot 'AppData\Roaming\Microsoft\Signatures') -LogPath $logPath
Copy-BackupFolder -Source (Join-Path $backupRoot 'Templates') -Destination (Join-Path $destinationRoot 'AppData\Roaming\Microsoft\Templates') -LogPath $logPath
Copy-BackupFolder -Source (Join-Path $backupRoot 'AutoComplete') -Destination (Join-Path $destinationRoot 'AppData\Local\Microsoft\Outlook') -LogPath $logPath

Write-Output "Outlook data restore completed for $destinationRoot."
Write-Output "Restore log: $logPath"
Write-Output 'OST files and cached credentials were not restored.'
Write-Output 'Create a new Outlook profile, authenticate to Exchange, and allow the OST cache to rebuild.'
Write-Output 'Use RuleInventory.csv as a reference to recreate Outlook rules manually.'
