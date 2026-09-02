#requires -Version 5.1

<#
.SYNOPSIS
    Reviews explicitly cataloged VMware/Windows events and optionally applies
    catalog-approved registry diagnostic settings.

.DESCRIPTION
    This tool is report-only unless -Apply is supplied. It intentionally reads
    only the local System and Application logs and only matches signatures in
    VMwareCleanupCatalog.json. It does not clear logs or invent remediation.
#>

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [ValidateRange(1, 3650)]
    [int] $Days = 14,

    [ValidateNotNullOrEmpty()]
    [string] $OutputPath = 'C:\SupportReports',

    [ValidateNotNullOrEmpty()]
    [string] $CatalogPath = (Join-Path $PSScriptRoot '..\..\..\..\..\config\VMwareCleanupCatalog.json'),

    [string[]] $IssueId,

    [switch] $Apply
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\Toolkit-Logging.ps1')

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function ConvertTo-RegistryProviderPath {
    param([Parameter(Mandatory = $true)][string] $Path)
    if ($Path -notmatch '^HKLM\\') { throw "Catalog registry path is not an HKLM path: $Path" }
    return 'HKLM:\' + $Path.Substring(5).Replace('\', '\')
}

function Backup-RegistryKey {
    param(
        [Parameter(Mandatory = $true)][string] $RegistryPath,
        [Parameter(Mandatory = $true)][string] $BackupDirectory
    )
    $safeName = ($RegistryPath -replace '[\\/: ]', '_')
    $backupPath = Join-Path $BackupDirectory ($safeName + '.reg')
    & reg.exe export $RegistryPath $backupPath /y 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $backupPath -PathType Leaf)) {
        throw "Registry backup failed for $RegistryPath (reg.exe exit code $LASTEXITCODE)."
    }
    return $backupPath
}

if ($Apply -and -not (Test-IsAdministrator)) {
    throw 'The -Apply operation requires an elevated Windows PowerShell session.'
}

$logPath = Initialize-ToolkitLog -Directory $OutputPath -ScriptName 'Clean-VM'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$reportPath = Join-Path $OutputPath "Clean-VM-$stamp.csv"
$solutionPath = Join-Path $OutputPath "Clean-VM-Solutions-$stamp.csv"
$backupDirectory = Join-Path $OutputPath "Clean-VM-RegistryBackup-$stamp"

try {
    if (-not (Test-Path -LiteralPath $CatalogPath -PathType Leaf)) {
        throw "Catalog was not found: $CatalogPath"
    }
    $catalog = Get-Content -LiteralPath $CatalogPath -Raw | ConvertFrom-Json
    if ($catalog.SchemaVersion -ne 1 -or -not $catalog.Issues) {
        throw 'Catalog schema is unsupported or contains no issues.'
    }
    foreach ($catalogIssue in @($catalog.Issues)) {
        if ([string]::IsNullOrWhiteSpace($catalogIssue.Id) -or
            $catalogIssue.Reference -notmatch '^https://(learn|support)\.microsoft\.com/') {
            throw "Catalog entry '$($catalogIssue.Id)' has no approved Microsoft reference."
        }
        foreach ($catalogChange in @($catalogIssue.RegistryChanges)) {
            if ($catalogChange.Path -notmatch '^HKLM\\' -or
                $catalogChange.ValueType -ne 'DWord' -or
                -not $catalogChange.ApprovedForApply) {
                throw "Catalog entry '$($catalogIssue.Id)' contains an unapproved registry change."
            }
        }
    }

    $computer = Get-CimInstance -ClassName Win32_ComputerSystem
    if ($computer.Manufacturer -notmatch 'VMware') {
        throw "This tool is restricted to VMware guests. Detected manufacturer: $($computer.Manufacturer)"
    }

    $issues = @($catalog.Issues)
    if ($IssueId) {
        $issues = @($issues | Where-Object { $IssueId -contains $_.Id })
        if (-not $issues) { throw "No catalog entries matched -IssueId: $($IssueId -join ', ')" }
    }

    $events = New-Object System.Collections.Generic.List[object]
    $startTime = (Get-Date).AddDays(-$Days)
    foreach ($logName in @('System', 'Application')) {
        $query = @{ LogName = $logName; StartTime = $startTime; Level = 1, 2, 3 }
        try {
            foreach ($event in @(Get-WinEvent -FilterHashtable $query -ErrorAction Stop)) {
                $events.Add($event)
            }
        }
        catch [System.Diagnostics.Eventing.Reader.EventLogNotFoundException] {
            Write-Warning "Exact log '$logName' was not found; no substitute was searched."
        }
    }

    $matches = New-Object System.Collections.Generic.List[object]
    foreach ($issue in $issues) {
        $found = @($events | Where-Object {
                $_.LogName -eq $issue.LogName -and
                $_.ProviderName -eq $issue.ProviderName -and
                [int]$_.Id -eq [int]$issue.EventId -and
                @($issue.Levels) -contains [int]$_.Level
            })
        if ($found.Count -gt 0) {
            $sample = $found | Sort-Object TimeCreated | Select-Object -Last 1
            $matches.Add([pscustomobject]@{
                    IssueId = $issue.Id; Description = $issue.Description
                    LogName = $issue.LogName; ProviderName = $issue.ProviderName
                    EventId = $issue.EventId; Occurrences = $found.Count
                    LastSeen = $sample.TimeCreated; Solution = $issue.Solution
                    Reference = $issue.Reference
                })
        }
    }

    if ($matches.Count -gt 0) { $matches | Export-Csv -LiteralPath $reportPath -NoTypeInformation -Encoding UTF8 }
    else { 'No cataloged signatures were found.' | Set-Content -LiteralPath $reportPath -Encoding UTF8 }

    $solutions = foreach ($match in $matches) {
        $issue = $issues | Where-Object { $_.Id -eq $match.IssueId } | Select-Object -First 1
        if (@($issue.RegistryChanges).Count -eq 0) {
            [pscustomobject]@{ IssueId = $issue.Id; RegistryPath = ''; ValueName = ''; ValueType = ''; Value = ''; ApprovedForApply = $false; Reference = $issue.Reference; Solution = $issue.Solution }
        }
        else {
            foreach ($change in @($issue.RegistryChanges)) {
                [pscustomobject]@{ IssueId = $issue.Id; RegistryPath = $change.Path; ValueName = $change.ValueName; ValueType = $change.ValueType; Value = $change.Value; ApprovedForApply = $change.ApprovedForApply; Reference = $issue.Reference; Solution = $issue.Solution }
            }
        }
    }
    if ($solutions) { @($solutions) | Export-Csv -LiteralPath $solutionPath -NoTypeInformation -Encoding UTF8 }
    else { 'No solutions because no cataloged signatures were found.' | Set-Content -LiteralPath $solutionPath -Encoding UTF8 }

    if ($Apply -and $solutions) {
        New-Item -Path $backupDirectory -ItemType Directory -Force | Out-Null
        $backedUp = @{}
        foreach ($solution in @($solutions | Where-Object { $_.ApprovedForApply })) {
            if (-not $PSCmdlet.ShouldProcess("$($solution.RegistryPath)\$($solution.ValueName)", "Back up and set $($solution.ValueType) $($solution.Value)")) { continue }
            if (-not $backedUp.ContainsKey($solution.RegistryPath)) {
                $backedUp[$solution.RegistryPath] = Backup-RegistryKey -RegistryPath $solution.RegistryPath -BackupDirectory $backupDirectory
                Write-ToolkitLog -LogPath $logPath -Level INFO -Message "Registry backup: $($backedUp[$solution.RegistryPath])" -ScriptName 'Clean-VM'
            }
            $providerPath = ConvertTo-RegistryProviderPath -Path $solution.RegistryPath
            New-Item -Path $providerPath -Force | Out-Null
            New-ItemProperty -LiteralPath $providerPath -Name $solution.ValueName -Value ([int]$solution.Value) -PropertyType DWord -Force | Out-Null
            Write-ToolkitLog -LogPath $logPath -Level INFO -Message "Applied catalog change $($solution.RegistryPath)\$($solution.ValueName)=$($solution.Value)" -ScriptName 'Clean-VM'
        }
    }

    Write-ToolkitLog -LogPath $logPath -Level INFO -Message "Reviewed exact local System/Application logs; matches=$($matches.Count); apply=$Apply" -ScriptName 'Clean-VM'
    $matches
    Write-Output "Report: $reportPath"
    Write-Output "Solutions: $solutionPath"
    if ($Apply) { Write-Output "Registry backups: $backupDirectory" }
}
catch {
    Write-ToolkitFailure -LogPath $logPath -ErrorRecord $_ -Message 'Clean-VM failed.' -ScriptName 'Clean-VM'
    throw
}
