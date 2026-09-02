#requires -Version 5.1
<#
.SYNOPSIS
    Finds recurring Warning, Error, and Critical events in the System and
    Application logs and writes a review plan.

.DESCRIPTION
    This script is deliberately read-only. It does not clear logs, change
    channel settings, disable providers, or write to the registry. The
    resulting plan identifies narrow event signatures for administrator
    review; remediation must be performed through the provider's supported
    configuration and change-control process.
#>

[CmdletBinding()]
param(
    [ValidateRange(1, 3650)]
    [int] $Days = 14,

    [ValidateRange(2, 100000)]
    [int] $MinimumOccurrences = 5,

    [ValidateRange(1, 500)]
    [int] $Top = 50,

    [ValidateSet('System', 'Application')]
    [string[]] $LogName = @('System', 'Application'),

    [ValidateNotNullOrEmpty()]
    [string] $OutputPath = 'C:\SupportReports'
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot '..\..\Toolkit-Logging.ps1')

$logPath = Initialize-ToolkitLog -Directory $OutputPath -ScriptName 'EventNoiseReview'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$reportPath = Join-Path $OutputPath "EventNoiseReview-$stamp.csv"
$planPath = Join-Path $OutputPath "EventNoisePlan-$stamp.txt"
$startTime = (Get-Date).AddDays(-$Days)

try {
    $events = New-Object System.Collections.Generic.List[object]
    foreach ($name in $LogName) {
        $query = @{
            LogName   = $name
            StartTime = $startTime
            Level     = 1, 2, 3
        }

        try {
            foreach ($event in @(Get-WinEvent -FilterHashtable $query -ErrorAction Stop)) {
                $events.Add($event)
            }
        }
        catch [System.Diagnostics.Eventing.Reader.EventLogNotFoundException] {
            Write-Warning "Log '$name' was not found; it was not broadened or substituted."
        }
        catch {
            Write-Warning "Could not read '$name': $($_.Exception.Message)"
        }
    }

    $groups = @(
        $events | Group-Object -Property @(
            @{ Expression = { $_.LogName } }
            @{ Expression = { if ($_.ProviderName) { $_.ProviderName } else { '<Unknown>' } } }
            @{ Expression = { [int]$_.Id } }
            @{ Expression = { [int]$_.Level } }
        ) | Where-Object { $_.Count -ge $MinimumOccurrences } |
            Sort-Object Count -Descending | Select-Object -First $Top
    )

    $rows = foreach ($group in $groups) {
        $sample = $group.Group | Sort-Object TimeCreated | Select-Object -Last 1
        [pscustomobject]@{
            ComputerName       = $env:COMPUTERNAME
            LogName            = $sample.LogName
            ProviderName       = if ($sample.ProviderName) { $sample.ProviderName } else { '<Unknown>' }
            EventId            = [int]$sample.Id
            Level              = $sample.LevelDisplayName
            Occurrences        = $group.Count
            FirstSeen          = ($group.Group | Measure-Object -Property TimeCreated -Minimum).Minimum
            LastSeen           = ($group.Group | Measure-Object -Property TimeCreated -Maximum).Maximum
            RecommendedAction  = 'Review provider documentation and event details; do not suppress blindly.'
            SampleRecordId     = [long]$sample.RecordId
        }
    }

    if ($rows) {
        $rows | Export-Csv -LiteralPath $reportPath -NoTypeInformation -Encoding UTF8
    }
    else {
        'No recurring Warning, Error, or Critical signatures met the threshold.' |
            Set-Content -LiteralPath $reportPath -Encoding UTF8
    }

    @(
        'Windows event noise review (read-only)'
        "Computer: $env:COMPUTERNAME"
        "Window: $startTime through $(Get-Date)"
        "Logs (exact): $($LogName -join ', ')"
        "Minimum occurrences: $MinimumOccurrences; returned signatures: $(@($rows).Count)"
        ''
        'This tool made no changes. It did not clear, delete, disable, suppress,'
        'or reconfigure events and did not use the registry.'
        ''
        'Conservative review workflow:'
        '1. Inspect the matching event details and confirm the provider is trusted.'
        '2. Check whether the condition is actionable (not merely repetitive).'
        '3. Use the provider-supported setting, filtering, or monitoring rule only'
        '   after change approval; preserve the original event-log configuration.'
        "CSV report: $reportPath"
    ) | Set-Content -LiteralPath $planPath -Encoding UTF8

    Write-ToolkitLog -LogPath $logPath -Level 'INFO' -Message "Read-only event noise report written to $reportPath" -ScriptName 'EventNoiseReview'
    $rows
    Write-Output "Report: $reportPath"
    Write-Output "Review plan: $planPath"
}
catch {
    Write-ToolkitFailure -LogPath $logPath -ErrorRecord $_ -Message 'Event noise review failed.' -ScriptName 'EventNoiseReview'
    throw
}
