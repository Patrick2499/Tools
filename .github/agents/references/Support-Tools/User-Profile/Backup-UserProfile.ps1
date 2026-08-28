#requires -Version 5.1
# See Backup-UserProfile.md for purpose, exclusions, and usage examples.

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
    [string] $SourceProfilePath,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $DestinationPath
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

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
        '-SourceProfilePath'
        ('"{0}"' -f $SourceProfilePath)
        '-DestinationPath'
        ('"{0}"' -f $DestinationPath)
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

$sourceProfile = (Resolve-Path -LiteralPath $SourceProfilePath).Path
if ($sourceProfile.TrimEnd('\') -ieq $env:USERPROFILE.TrimEnd('\')) {
    Write-Warning 'The source profile is the current administrator profile. Close applications before continuing.'
}

if (-not (Test-Path -LiteralPath $DestinationPath)) {
    New-Item -Path $DestinationPath -ItemType Directory -Force | Out-Null
}

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$profileName = Split-Path -Path $sourceProfile -Leaf
$backupRoot = Join-Path -Path (Resolve-Path -LiteralPath $DestinationPath).Path -ChildPath "UserProfile-$profileName-$timestamp"
New-Item -Path $backupRoot -ItemType Directory -Force | Out-Null

$excludedDirectories = New-Object System.Collections.Generic.List[string]
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Temp'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Microsoft\Windows\INetCache'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Microsoft\Windows\WebCache'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Microsoft\Windows\Caches'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\D3DSCache'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Microsoft\Office\16.0\OfficeFileCache'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Microsoft\Office\16.0\Wef'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Microsoft\OneAuth'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Microsoft\TokenBroker'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Microsoft\IdentityCache'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Microsoft\Credentials'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Roaming\Microsoft\Credentials'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Roaming\Microsoft\Protect'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Packages\Microsoft.AAD.BrokerPlugin_cw5n1h2txyewy\AC\TokenBroker'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Google\DriveFS'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Local\Dropbox'))
$excludedDirectories.Add((Join-Path $sourceProfile 'AppData\Roaming\Dropbox'))

$cloudStorageNames = '^(OneDrive(?:\s+-\s+.*)?|Dropbox|Google Drive)$'
Get-ChildItem -LiteralPath $sourceProfile -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match $cloudStorageNames } |
    ForEach-Object { $excludedDirectories.Add($_.FullName) }

$browserRoots = @(
    (Join-Path $sourceProfile 'AppData\Local\Google\Chrome\User Data'),
    (Join-Path $sourceProfile 'AppData\Local\Microsoft\Edge\User Data'),
    (Join-Path $sourceProfile 'AppData\Roaming\Mozilla\Firefox\Profiles')
)
$browserCacheNames = @('Cache', 'Cache_Data', 'Code Cache', 'GPUCache', 'ShaderCache', 'GrShaderCache', 'DawnCache', 'startupCache')
foreach ($browserRoot in $browserRoots) {
    if (Test-Path -LiteralPath $browserRoot -PathType Container) {
        Get-ChildItem -LiteralPath $browserRoot -Directory -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -in $browserCacheNames } |
            ForEach-Object { $excludedDirectories.Add($_.FullName) }
    }
}

$excludedFiles = @(
    'NTUSER.DAT'
    'ntuser.dat.LOG*'
    'UsrClass.dat'
    'UsrClass.dat.LOG*'
    '*.ost'
)
$logPath = Join-Path -Path $backupRoot -ChildPath 'Robocopy.log'
$robocopyArguments = @(
    $sourceProfile
    $backupRoot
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
) + $excludedFiles + @('/XD') + @($excludedDirectories)

Write-Output "Backing up profile: $sourceProfile"
Write-Output "Backup destination: $backupRoot"
Write-Output 'OneDrive, OneDrive for Business, Dropbox, and Google Drive content is excluded and must be synchronized on the destination PC.'
& robocopy.exe @robocopyArguments
$robocopyExitCode = $LASTEXITCODE
if ($robocopyExitCode -ge 8) {
    throw "Robocopy reported a failure with exit code $robocopyExitCode. Review $logPath."
}

$manifest = [ordered]@{
    SchemaVersion       = 1
    CreatedUtc           = (Get-Date).ToUniversalTime().ToString('o')
    SourceComputerName  = $env:COMPUTERNAME
    SourceProfilePath    = $sourceProfile
    BackupPath           = $backupRoot
    CloudStorageIncluded = $false
    RobocopyExitCode     = $robocopyExitCode
    ExcludedDirectories  = @($excludedDirectories)
    ExcludedFiles        = $excludedFiles
    ExcludedReasons      = @(
        'Browser and Windows caches are rebuildable.'
        'OneDrive, OneDrive for Business, Dropbox, and Google Drive content is excluded so each provider can synchronize it after the user signs in on the destination PC.'
        'Office, Entra ID, OneAuth, TokenBroker, Credential Manager, and DPAPI material is device/profile-bound and must be recreated by signing in on the new PC.'
        'Profile registry hives are excluded so the destination profile can be created cleanly on the new PC.'
    )
    RobocopyLog           = $logPath
}
$manifestPath = Join-Path -Path $backupRoot -ChildPath 'BackupManifest.json'
$manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

Write-Output "Backup completed with Robocopy exit code $robocopyExitCode."
Write-Output "Manifest: $manifestPath"
