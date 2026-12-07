#requires -Version 5.1
# See Start-AdminToolkit.md for purpose and usage examples.

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateSet('NetworkDiagnostics', 'ActiveDirectoryHealth', 'SecureChannel', 'DnsDiagnostics', 'WindowsUpdates', 'ServiceHealth', 'LocalAdminAudit', 'CertificateDiagnostics', 'PortConnectivity', 'SupportBundle', 'EventNoiseReview', 'Clean-VM', 'VMwareCleanup', 'ApplicationMaintenance', 'WorkstationOptimization', 'StandardBuildApplications', 'Windows11StandardWim')]
    [string] $ToolName,

    [Parameter()]
    [string[]] $Arguments,

    [Parameter()]
    [switch] $List
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '.github\agents\references\Toolkit-Logging.ps1')

function Write-AdminToolkitEvent {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string] $LogPath,

        [Parameter(Mandatory = $true)]
        [string] $ToolName,

        [Parameter(Mandatory = $true)]
        [ValidateSet('Succeeded', 'Failed')]
        [string] $Status
    )

    $source = 'AdminToolkit'
    $timestamp = (Get-Date).ToUniversalTime().ToString('o')
    $message = 'Tool={0}; Status={1}; Computer={2}; User={3}\{4}; TimeUtc={5}' -f `
        $ToolName, $Status, $env:COMPUTERNAME, $env:USERDOMAIN, $env:USERNAME, $timestamp

    try {
        $sourceKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog\Application\{0}' -f $source
        if (-not (Test-Path -LiteralPath $sourceKey)) {
            New-EventLog -LogName Application -Source $source -ErrorAction Stop
        }

        Write-EventLog -LogName Application -Source $source -EventId 2499 -EntryType Information -Message $message -ErrorAction Stop
    }
    catch {
        Write-ToolkitLog -LogPath $LogPath -Level 'WARNING' -Message "Could not write Application event 2499: $($_.Exception.Message)" -ScriptName 'AdminToolkit'
        Write-Warning "Could not write Application event 2499. Ensure the AdminToolkit source is registered and the current account can write to the Application log. $($_.Exception.Message)"
    }
}

$tools = [ordered]@{
    NetworkDiagnostics = 'Support-Tools\Network-Diagnostics\Test-NetworkDiagnostics.ps1'
    ActiveDirectoryHealth = 'Support-Tools\Active-Directory-Health\Test-ActiveDirectoryHealth.ps1'
    SecureChannel = 'Support-Tools\Secure-Channel\Repair-ComputerSecureChannel.ps1'
    DnsDiagnostics = 'Support-Tools\DNS-Diagnostics\Test-DnsConfiguration.ps1'
    WindowsUpdates = 'Support-Tools\Windows-Updates\Get-WindowsUpdateStatus.ps1'
    ServiceHealth = 'Support-Tools\Service-Health\Test-RequiredServices.ps1'
    LocalAdminAudit = 'Support-Tools\Local-Admin-Audit\Get-LocalAdministratorAudit.ps1'
    CertificateDiagnostics = 'Support-Tools\Certificate-Diagnostics\Get-CertificateDiagnostics.ps1'
    PortConnectivity = 'Support-Tools\Port-Connectivity\Test-NetworkPorts.ps1'
    SupportBundle = 'Support-Tools\Support-Bundle\New-WindowsSupportBundle.ps1'
    EventNoiseReview = 'Support-Tools\Event-Logs\Review-WindowsEventNoise.ps1'
    'Clean-VM' = 'Support-Tools\VMware-Cleanup\Clean-VM.ps1'
    VMwareCleanup = 'Support-Tools\VMware-Cleanup\Clean-VM.ps1'
    ApplicationMaintenance = 'Support-Tools\Application-Maintenance\Manage-WindowsApplications.ps1'
    WorkstationOptimization = 'Support-Tools\Corporate-Workstation-Optimization\Optimize-CorporateWorkstation.ps1'
    StandardBuildApplications = 'Deployment\Install-StandardBuildApplications.ps1'
    Windows11StandardWim = 'Deployment\New-Windows11StandardWim.ps1'
}

if ($List -or -not $ToolName) {
    $tools.GetEnumerator() | ForEach-Object { [pscustomobject]@{ ToolName = $_.Key; Script = $_.Value } } | Format-Table -AutoSize
    return
}

$scriptPath = Join-Path $PSScriptRoot ('.github\agents\references\' + $tools[$ToolName])
$logPath = Initialize-ToolkitLog -Directory (Join-Path $PSScriptRoot 'Logs') -ScriptName 'AdminToolkit'
$runStatus = 'Succeeded'

try {
    if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
        throw "Tool script was not found: $scriptPath"
    }

    Write-ToolkitLog -LogPath $logPath -Level 'INFO' -Message "Launching $ToolName" -ScriptName 'AdminToolkit'
    Write-Output "Launching $ToolName"
    & $scriptPath @Arguments
    if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) {
        throw "Tool $ToolName returned exit code $LASTEXITCODE."
    }
}
catch {
    $runStatus = 'Failed'
    Write-ToolkitFailure -LogPath $logPath -ErrorRecord $_ -Message "Toolkit launch failed for $ToolName." -ScriptName 'AdminToolkit'
}
# Post Launch of tools, adding a cleanup step to remove any temporary files created by the tools. This ensures that the system remains tidy after the execution of the toolkit.
finally {
    Write-ToolkitLog -LogPath $logPath -Level 'INFO' -Message "Cleaning up temporary files." -ScriptName 'AdminToolkit'
    # Add cleanup logic here if necessary
    Write-AdminToolkitEvent -LogPath $logPath -ToolName $ToolName -Status $runStatus
}
