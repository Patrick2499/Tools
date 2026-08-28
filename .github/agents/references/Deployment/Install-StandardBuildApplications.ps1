#requires -Version 5.1

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $ManifestPath = (Join-Path $PSScriptRoot '..\..\..\..\config\StandardBuildApplications.json'),

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $OfficeSourcePath,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $LogPath = 'C:\SupportReports\StandardBuild'
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-IsAdministrator)) {
    throw 'Run this installer as Administrator.'
}

if (-not (Test-Path -LiteralPath $ManifestPath -PathType Leaf)) {
    throw "Application manifest was not found: $ManifestPath"
}

$manifest = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json
$resolvedLogPath = [System.IO.Path]::GetFullPath($LogPath)
New-Item -Path $resolvedLogPath -ItemType Directory -Force | Out-Null
$transcriptPath = Join-Path $resolvedLogPath ('StandardBuild-{0}.log' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
Start-Transcript -LiteralPath $transcriptPath -Force | Out-Null

try {
    $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $winget) {
        throw 'winget.exe was not found. Install Microsoft App Installer before running this tool.'
    }

    foreach ($package in @($manifest.WinGetPackages)) {
        Write-Output "Installing $($package.Name) [$($package.Id)]"
        & $winget.Source install --id $package.Id --exact --silent --scope machine --accept-source-agreements --accept-package-agreements
        if ($LASTEXITCODE -notin @(0, 1)) {
            throw "WinGet failed for $($package.Id) with exit code $LASTEXITCODE."
        }
    }

    $officePath = $OfficeSourcePath
    if ([string]::IsNullOrWhiteSpace($officePath)) {
        $officePath = $manifest.Office.SourcePath
    }
    if ($manifest.Office.Enabled) {
        if ([string]::IsNullOrWhiteSpace($officePath)) {
            throw 'Office 365 is enabled, but -OfficeSourcePath was not provided. Supply a folder containing setup.exe and configuration.xml.'
        }
        $officeSetup = Join-Path $officePath 'setup.exe'
        $officeConfig = Join-Path $officePath 'configuration.xml'
        if (-not (Test-Path -LiteralPath $officeSetup -PathType Leaf)) {
            throw "Office Deployment Tool setup.exe was not found: $officeSetup"
        }
        if (-not (Test-Path -LiteralPath $officeConfig -PathType Leaf)) {
            throw "Office configuration.xml was not found: $officeConfig"
        }
        Write-Output 'Installing Office 365 Business through the Office Deployment Tool.'
        & $officeSetup /configure $officeConfig
        if ($LASTEXITCODE -ne 0) {
            throw "Office Deployment Tool failed with exit code $LASTEXITCODE."
        }
    }

    Write-Output 'Chrome PDF viewer remains enabled. No McAfee package is included in this profile.'
}
finally {
    Stop-Transcript | Out-Null
}