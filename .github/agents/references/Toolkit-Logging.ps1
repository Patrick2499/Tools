#requires -Version 5.1

<##
.SYNOPSIS
    Provides consistent file and Windows event logging for toolkit scripts.
#>

function Initialize-ToolkitLog {
    <#
    .SYNOPSIS
        Creates a timestamped log file and writes the run header.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string] $Directory,

        [Parameter(Mandatory = $true)]
        [string] $ScriptName
    )

    if (-not (Test-Path -LiteralPath $Directory -PathType Container)) {
        New-Item -Path $Directory -ItemType Directory -Force -ErrorAction Stop | Out-Null
    }

    $fileName = '{0}-{1}.log' -f $ScriptName, (Get-Date -Format 'yyyyMMdd-HHmmss')
    $logPath = Join-Path -Path $Directory -ChildPath $fileName
    Write-ToolkitLog -LogPath $logPath -Level 'INFO' -Message 'Script started.' -ScriptName $ScriptName
    return $logPath
}

function Write-ToolkitLog {
    <#
    .SYNOPSIS
        Writes a structured entry to a toolkit log file and, for errors, to the Application event log.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string] $LogPath,

        [Parameter(Mandatory = $true)]
        [ValidateSet('INFO', 'WARNING', 'ERROR')]
        [string] $Level,

        [Parameter(Mandatory = $true)]
        [string] $Message,

        [string] $ScriptName = $([System.IO.Path]::GetFileNameWithoutExtension($MyInvocation.ScriptName)),

        [System.Management.Automation.ErrorRecord] $ErrorRecord
    )

    $timestamp = (Get-Date).ToUniversalTime().ToString('o')
    $exceptionText = if ($ErrorRecord) { $ErrorRecord.Exception.Message } else { '' }
    $entry = '{0}`t{1}`t{2}`t{3}`t{4}' -f $timestamp, $env:COMPUTERNAME, $Level, $ScriptName, ($Message -replace "`r?`n", ' ')

    if ($exceptionText) {
        $entry = '{0}`tException: {1}' -f $entry, ($exceptionText -replace "`r?`n", ' ')
    }

    Add-Content -LiteralPath $LogPath -Value $entry -Encoding UTF8 -ErrorAction SilentlyContinue

    if ($Level -eq 'ERROR') {
        try {
            $source = 'AdminToolkit'
            if (-not [System.Diagnostics.EventLog]::SourceExists($source)) {
                New-EventLog -LogName Application -Source $source -ErrorAction Stop
            }
            Write-EventLog -LogName Application -Source $source -EventId 1001 -EntryType Error -Message $entry -ErrorAction Stop
        }
        catch {
            Add-Content -LiteralPath $LogPath -Value ('{0}`tWARNING`tEvent log write failed: {1}' -f $timestamp, $_.Exception.Message) -Encoding UTF8 -ErrorAction SilentlyContinue
        }
    }
}

function Write-ToolkitFailure {
    <#
    .SYNOPSIS
        Records an error and rethrows it so the caller retains failure semantics.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string] $LogPath,

        [Parameter(Mandatory = $true)]
        [System.Management.Automation.ErrorRecord] $ErrorRecord,

        [Parameter(Mandatory = $true)]
        [string] $Message,

        [string] $ScriptName
    )

    Write-ToolkitLog -LogPath $LogPath -Level 'ERROR' -Message $Message -ScriptName $ScriptName -ErrorRecord $ErrorRecord
    throw $ErrorRecord
}
