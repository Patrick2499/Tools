#requires -Version 5.1
# See Manage-WindowsApplications.md for purpose, prerequisites, and usage examples.

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $OutputPath = 'C:\SupportReports',

    [Parameter()]
    [string[]] $EssentialPackageId = @(
        '7zip.7zip'
        'Notepad++.Notepad++'
        'VideoLAN.VLC'
    ),

    [Parameter()]
    [switch] $InstallEssential,

    [Parameter()]
    [switch] $UpgradeAll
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
        '-OutputPath'
        ('"{0}"' -f $OutputPath)
    )

    foreach ($packageId in $EssentialPackageId) {
        $elevatedArguments += @('-EssentialPackageId', ('"{0}"' -f $packageId))
    }
    if ($InstallEssential) { $elevatedArguments += '-InstallEssential' }
    if ($UpgradeAll) { $elevatedArguments += '-UpgradeAll' }

    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $elevatedArguments | Out-Null
    }
    catch {
        Write-Error "Elevation was cancelled or failed: $($_.Exception.Message)"
        exit 1
    }

    exit
}

$winget = Get-Command winget.exe -ErrorAction SilentlyContinue
if (-not $winget) {
    throw 'winget.exe was not found. Install or update App Installer from Microsoft Store, then run this tool again.'
}

if (-not (Test-Path -LiteralPath $OutputPath)) {
    New-Item -Path $OutputPath -ItemType Directory -Force | Out-Null
}

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$reportRoot = Join-Path -Path (Resolve-Path -LiteralPath $OutputPath).Path -ChildPath "ApplicationMaintenance-$timestamp"
New-Item -Path $reportRoot -ItemType Directory -Force | Out-Null

$installedPackages = @(Get-Package -ErrorAction SilentlyContinue | Select-Object Name, Version, ProviderName, Source)
$installedPackagePath = Join-Path -Path $reportRoot 'InstalledPackages.csv'
$installedPackages | Export-Csv -LiteralPath $installedPackagePath -NoTypeInformation -Encoding UTF8

$wingetListPath = Join-Path -Path $reportRoot 'WinGetList.txt'
& $winget.Source list --accept-source-agreements 2>&1 | Tee-Object -FilePath $wingetListPath
$wingetListExitCode = $LASTEXITCODE

$upgradePath = Join-Path -Path $reportRoot 'WinGetUpgrades.txt'
& $winget.Source upgrade --include-unknown --accept-source-agreements 2>&1 | Tee-Object -FilePath $upgradePath
$upgradeExitCode = $LASTEXITCODE

$actions = New-Object System.Collections.Generic.List[object]
if ($InstallEssential) {
    foreach ($packageId in $EssentialPackageId) {
        Write-Output "Installing or updating approved essential package: $packageId"
        & $winget.Source install --id $packageId --exact --silent --accept-source-agreements --accept-package-agreements 2>&1 | Tee-Object -FilePath (Join-Path $reportRoot ("Install-{0}.txt" -f ($packageId -replace '[^a-zA-Z0-9._-]', '_')))
        $actions.Add([pscustomobject]@{ Action = 'InstallEssential'; PackageId = $packageId; ExitCode = $LASTEXITCODE })
    }
}

if ($UpgradeAll) {
    Write-Output 'Upgrading all WinGet-managed applications.'
    & $winget.Source upgrade --all --include-unknown --silent --accept-source-agreements --accept-package-agreements 2>&1 | Tee-Object -FilePath (Join-Path $reportRoot 'UpgradeAll.txt')
    $actions.Add([pscustomobject]@{ Action = 'UpgradeAll'; PackageId = '*'; ExitCode = $LASTEXITCODE })
}

$actionsPath = Join-Path -Path $reportRoot 'Actions.csv'
$actions | Export-Csv -LiteralPath $actionsPath -NoTypeInformation -Encoding UTF8

$manifest = [ordered]@{
    SchemaVersion       = 1
    CollectedUtc        = (Get-Date).ToUniversalTime().ToString('o')
    ComputerName        = $env:COMPUTERNAME
    InstalledPackageCsv = $installedPackagePath
    WinGetListReport    = $wingetListPath
    WinGetUpgradeReport = $upgradePath
    WinGetListExitCode  = $wingetListExitCode
    UpgradeCheckExitCode = $upgradeExitCode
    ActionsCsv          = $actionsPath
    EssentialPackageIds = $EssentialPackageId
    InstallEssential   = [bool]$InstallEssential
    UpgradeAll         = [bool]$UpgradeAll
}
$manifestPath = Join-Path -Path $reportRoot 'ApplicationMaintenanceManifest.json'
$manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

Write-Output "Application maintenance report: $reportRoot"
Write-Output "Installed package records: $($installedPackages.Count)"
Write-Output "WinGet upgrade check exit code: $upgradeExitCode"
Write-Output "Actions recorded: $($actions.Count)"
