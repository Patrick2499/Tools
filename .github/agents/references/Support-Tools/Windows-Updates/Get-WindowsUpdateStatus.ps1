#requires -Version 5.1
# See Get-WindowsUpdateStatus.md for purpose and usage examples.

[CmdletBinding()]
param(
	[string] $OutputPath = 'C:\SupportReports'
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\Toolkit-Logging.ps1')
$logPath = Initialize-ToolkitLog -Directory $OutputPath -ScriptName 'WindowsUpdateStatus'

try {
	$updates = @(Get-HotFix -ErrorAction Stop | Sort-Object InstalledOn -Descending | Select-Object HotFixID, Description, InstalledBy, InstalledOn)
	$pendingReboot = Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
	$result = [pscustomobject]@{
		ComputerName  = $env:COMPUTERNAME
		CollectedUtc  = (Get-Date).ToUniversalTime().ToString('o')
		PendingReboot = $pendingReboot
		UpdateCount   = $updates.Count
		Updates       = $updates
	}
	$file = Join-Path $OutputPath "WindowsUpdateStatus-$(Get-Date -Format yyyyMMdd-HHmmss).json"
	$result | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $file -Encoding UTF8 -ErrorAction Stop
	Write-ToolkitLog -LogPath $logPath -Level 'INFO' -Message "Report written to $file" -ScriptName 'WindowsUpdateStatus'
	$result | Select-Object ComputerName, CollectedUtc, PendingReboot, UpdateCount
	Write-Output "Report: $file"
}
catch {
	Write-ToolkitFailure -LogPath $logPath -ErrorRecord $_ -Message 'Windows update status collection failed.' -ScriptName 'WindowsUpdateStatus'
}
