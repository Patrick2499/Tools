#requires -Version 5.1
# See Repair-ComputerSecureChannel.md for purpose and usage examples.

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string] $ComputerName = 'localhost',
    [System.Management.Automation.PSCredential] $Credential,
    [switch] $Repair
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\Toolkit-Logging.ps1')
$logPath = Initialize-ToolkitLog -Directory 'C:\SupportReports' -ScriptName 'SecureChannel'

try {
    $params = @{ ComputerName = $ComputerName; ErrorAction = 'Stop' }
    if ($Credential) { $params.Credential = $Credential }
    $healthy = Test-ComputerSecureChannel @params
    [pscustomobject]@{ ComputerName = $ComputerName; SecureChannelHealthy = $healthy; Action = if ($healthy) { 'None' } elseif ($Repair) { 'Repair requested' } else { 'Would repair with -Repair' } }
    if (-not $healthy -and $Repair -and $PSCmdlet.ShouldProcess($ComputerName, 'Repair computer secure channel')) {
        $repairParams = @{ ComputerName = $ComputerName; Repair = $true; Credential = $Credential; ErrorAction = 'Stop' }
        Test-ComputerSecureChannel @repairParams
    }
    Write-ToolkitLog -LogPath $logPath -Level 'INFO' -Message "Secure channel test completed for $ComputerName." -ScriptName 'SecureChannel'
}
catch {
    Write-ToolkitFailure -LogPath $logPath -ErrorRecord $_ -Message "Secure channel operation failed for $ComputerName." -ScriptName 'SecureChannel'
}
