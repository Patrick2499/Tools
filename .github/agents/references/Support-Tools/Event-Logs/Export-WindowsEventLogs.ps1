#requires -Version 5.1
# See Export-WindowsEventLogs.md for purpose, prerequisites, and usage examples.

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateRange(1, 3650)]
    [int] $Days = 30,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $OutputPath = 'C:\LogExports'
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
        '-Days'
        $Days
        '-OutputPath'
        ('"{0}"' -f $OutputPath)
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

$startTime = (Get-Date).AddDays(-$Days)
$runStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$exportDirectory = Join-Path -Path $OutputPath -ChildPath "EventLogs-$runStamp"

New-Item -Path $exportDirectory -ItemType Directory -Force | Out-Null

function Get-SafeFileName {
    param(
        [Parameter(Mandatory = $true)]
        [string] $Name
    )

    $invalidCharacters = [System.IO.Path]::GetInvalidFileNameChars()
    $safeName = $Name
    foreach ($character in $invalidCharacters) {
        $safeName = $safeName.Replace([string]$character, '_')
    }

    return $safeName
}

$summaryRows = New-Object System.Collections.Generic.List[object]
$logIndex = 0
$exportedCount = 0
$failedCount = 0

$logs = @(Get-WinEvent -ListLog * | Sort-Object LogName)
foreach ($log in $logs) {
    $logIndex++
    $safeLogName = Get-SafeFileName -Name $log.LogName
    $evtxPath = Join-Path -Path $exportDirectory -ChildPath ('{0:D4}-{1}.evtx' -f $logIndex, $safeLogName)
    $query = "*[System[TimeCreated[timediff(@SystemTime) <= $([int64]$Days * 86400000)]]]"

    try {
        & wevtutil.exe epl $log.LogName $evtxPath "/q:$query" /ow:true 2>$null
        if ($LASTEXITCODE -eq 0) {
            $exportedCount++
        }
        else {
            $failedCount++
            Write-Warning "Could not export log '$($log.LogName)' (wevtutil exit code $LASTEXITCODE)."
        }
    }
    catch {
        $failedCount++
        Write-Warning "Could not export log '$($log.LogName)': $($_.Exception.Message)"
    }

    try {
        $errorEvents = @(Get-WinEvent -FilterHashtable @{
                LogName   = $log.LogName
                StartTime = $startTime
                Level     = 1, 2
            } -ErrorAction SilentlyContinue)
    }
    catch {
        $errorEvents = @()
    }

    if ($errorEvents.Count -gt 0) {
        $groupedEvents = $errorEvents | Group-Object -Property @(
            @{ Expression = {
                    if ($_.Level -eq 1) { 'Critical' } else { 'Error' }
                }
            }
            @{ Expression = {
                    if ([string]::IsNullOrWhiteSpace($_.ProviderName)) {
                        'Unknown'
                    }
                    else {
                        $_.ProviderName
                    }
                }
            }
        )

        foreach ($group in $groupedEvents) {
            $summaryRows.Add([pscustomobject]@{
                    LogName       = $log.LogName
                    Level         = $group.Group[0].LevelDisplayName
                    ProviderName  = if ([string]::IsNullOrWhiteSpace($group.Group[0].ProviderName)) { 'Unknown' } else { $group.Group[0].ProviderName }
                    Count         = $group.Count
                })
        }

        $summaryRows.Add([pscustomobject]@{
                LogName      = $log.LogName
                Level        = 'Total'
                ProviderName = 'All Providers'
                Count        = $errorEvents.Count
            })
    }
}

$totalErrorCount = ($summaryRows | Where-Object { $_.Level -eq 'Total' } | Measure-Object -Property Count -Sum).Sum
if ($null -eq $totalErrorCount) {
    $totalErrorCount = 0
}

$summaryRows.Add([pscustomobject]@{
        LogName      = 'ALL LOGS'
        Level        = 'Total'
        ProviderName = 'All Providers'
        Count        = $totalErrorCount
    })

$summaryPath = Join-Path -Path $exportDirectory -ChildPath 'ErrorSummary.csv'
$summaryRows | Export-Csv -Path $summaryPath -NoTypeInformation -Encoding UTF8

Write-Output "Export directory: $exportDirectory"
Write-Output "Logs discovered: $($logs.Count)"
Write-Output "Logs exported: $exportedCount"
Write-Output "Logs not exported: $failedCount"
Write-Output "Errors and critical events: $totalErrorCount"
Write-Output "Summary CSV: $summaryPath"
