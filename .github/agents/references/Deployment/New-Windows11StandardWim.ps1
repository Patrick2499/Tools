#requires -Version 5.1

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })]
    [string] $WimPath,

    [Parameter()]
    [ValidateRange(1, 99)]
    [int] $Index = 1,

    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
    [string] $PayloadPath,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $MountPath = 'C:\WimMount\StandardBuild',

    [Parameter()]
    [switch] $Commit
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Invoke-Dism {
    param([string[]] $Arguments)
    & dism.exe @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "DISM failed with exit code ${LASTEXITCODE}: $($Arguments -join ' ')"
    }
}

if (-not ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run WIM customization as Administrator.'
}

$payload = (Resolve-Path -LiteralPath $PayloadPath).Path
$mount = [System.IO.Path]::GetFullPath($MountPath)
New-Item -Path $mount -ItemType Directory -Force | Out-Null
$setupScripts = Join-Path $mount 'Windows\Setup\Scripts'
$stagedPath = Join-Path $mount 'ProgramData\AdminToolkit\StandardBuild'

try {
    Invoke-Dism @('/Mount-Image', "/ImageFile:$WimPath", "/Index:$Index", "/MountDir:$mount")
    New-Item -Path $setupScripts -ItemType Directory -Force | Out-Null
    New-Item -Path $stagedPath -ItemType Directory -Force | Out-Null
    Get-ChildItem -LiteralPath $payload -Force | Copy-Item -Destination $stagedPath -Recurse -Force
    $bootstrap = @(
        '@echo off'
        'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\ProgramData\AdminToolkit\StandardBuild\Install-StandardBuildApplications.ps1" -ManifestPath "C:\ProgramData\AdminToolkit\StandardBuild\StandardBuildApplications.json" -OfficeSourcePath "C:\ProgramData\AdminToolkit\StandardBuild\Office" -LogPath "C:\ProgramData\AdminToolkit\StandardBuild\Logs"'
        'exit /b %errorlevel%'
    )
    Set-Content -LiteralPath (Join-Path $setupScripts 'SetupComplete.cmd') -Value $bootstrap -Encoding ASCII
    if ($Commit) {
        Invoke-Dism @('/Unmount-Image', "/MountDir:$mount", '/Commit')
        Write-Output "Committed standard build customization to $WimPath"
    }
    else {
        Invoke-Dism @('/Unmount-Image', "/MountDir:$mount", '/Discard')
        Write-Output 'WIM changes were discarded. Re-run with -Commit after reviewing the payload.'
    }
}
catch {
    if (Test-Path -LiteralPath (Join-Path $mount 'Windows')) {
        Invoke-Dism @('/Unmount-Image', "/MountDir:$mount", '/Discard')
    }
    throw
}