#requires -Version 5.1
# See Repair-Windows11CommonIssues.md for purpose, recommendations, and usage examples.

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $OutputPath = 'C:\WindowsRepairLogs',

    [Parameter()]
    [switch] $ScheduleDiskRepair,

    [Parameter()]
    [switch] $ScanDevices,

    [Parameter()]
    [switch] $RestartWhenComplete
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

    if ($ScheduleDiskRepair) {
        $elevatedArguments += '-ScheduleDiskRepair'
    }

    if ($ScanDevices) {
        $elevatedArguments += '-ScanDevices'
    }

    if ($RestartWhenComplete) {
        $elevatedArguments += '-RestartWhenComplete'
    }

    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $elevatedArguments | Out-Null
    }
    catch {
        Write-Error "Elevation was cancelled or failed: $($_.Exception.Message)"
        exit 1
    }

    exit
}

if (-not (Test-Path -LiteralPath $OutputPath)) {
    New-Item -Path $OutputPath -ItemType Directory -Force | Out-Null
}

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$logPath = Join-Path -Path $OutputPath -ChildPath "WindowsRepair-$timestamp.log"
$problemDevicePath = Join-Path -Path $OutputPath -ChildPath "ProblemDevices-$timestamp.txt"
$transcriptStarted = $false

try {
    Start-Transcript -Path $logPath -Force | Out-Null
    $transcriptStarted = $true

    Write-Output "Windows 11 repair started: $(Get-Date -Format o)"
    Write-Output "Computer: $env:COMPUTERNAME"
    Write-Output "Repair log: $logPath"

    Write-Output 'Collecting recent critical and error event counts.'
    $recentEvents = @(Get-WinEvent -FilterHashtable @{
            LogName   = 'System', 'Application'
            StartTime = (Get-Date).AddDays(-7)
            Level     = 1, 2
        } -ErrorAction SilentlyContinue)
    $recentEvents | Group-Object LogName, LevelDisplayName | Sort-Object Name | Format-Table -AutoSize

    Write-Output 'Checking the Windows component store.'
    & dism.exe /Online /Cleanup-Image /CheckHealth
    $checkHealthExitCode = $LASTEXITCODE

    Write-Output 'Scanning the Windows component store.'
    & dism.exe /Online /Cleanup-Image /ScanHealth
    $scanHealthExitCode = $LASTEXITCODE

    Write-Output 'Repairing the Windows component store.'
    & dism.exe /Online /Cleanup-Image /RestoreHealth
    $restoreHealthExitCode = $LASTEXITCODE

    Write-Output 'Checking and repairing protected Windows system files.'
    & sfc.exe /scannow
    $sfcExitCode = $LASTEXITCODE

    Write-Output "Scanning the system drive with chkdsk $env:SystemDrive /scan."
    & chkdsk.exe $env:SystemDrive /scan
    $chkdskScanExitCode = $LASTEXITCODE

    if ($ScheduleDiskRepair) {
        Write-Output 'Scheduling an offline system-drive repair for the next restart.'
        & chkdsk.exe $env:SystemDrive /f
        $chkdskRepairExitCode = $LASTEXITCODE
    }
    else {
        $chkdskRepairExitCode = $null
        Write-Output 'Offline disk repair was not scheduled. Use -ScheduleDiskRepair when a restart is approved.'
    }

    if ($ScanDevices) {
        Write-Output 'Scanning for hardware changes with pnputil.'
        & pnputil.exe /scan-devices
        $pnputilScanExitCode = $LASTEXITCODE
    }
    else {
        $pnputilScanExitCode = $null
    }

    Write-Output 'Collecting devices currently reporting a problem.'
    Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
        Where-Object { $_.Status -ne 'OK' } |
        Select-Object Status, Class, FriendlyName, InstanceId |
        Format-Table -AutoSize |
        Out-File -FilePath $problemDevicePath -Encoding UTF8

    [pscustomobject]@{
        CheckHealthExitCode   = $checkHealthExitCode
        ScanHealthExitCode    = $scanHealthExitCode
        RestoreHealthExitCode = $restoreHealthExitCode
        SfcExitCode           = $sfcExitCode
        ChkdskScanExitCode    = $chkdskScanExitCode
        ChkdskRepairExitCode  = $chkdskRepairExitCode
        PnpUtilScanExitCode   = $pnputilScanExitCode
        ProblemDeviceReport   = $problemDevicePath
        RepairLog              = $logPath
    } | Format-List
}
finally {
    if ($transcriptStarted) {
        Stop-Transcript | Out-Null
    }
}

if ($RestartWhenComplete) {
    Restart-Computer -Force
}
