#requires -Version 5.1
# See Test-RequiredServices.md for purpose and usage examples.

[CmdletBinding()]
param(
	[string[]] $ServiceName = @('WinRM', 'EventLog', 'wuauserv', 'BITS', 'Dnscache', 'LanmanWorkstation', 'Netlogon'),
	[string] $OutputPath = 'C:\SupportReports'
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\Toolkit-Logging.ps1')
$logPath = Initialize-ToolkitLog -Directory $OutputPath -ScriptName 'ServiceHealth'

try {
	$results = foreach ($name in $ServiceName) {
		$service = Get-Service -Name $name -ErrorAction SilentlyContinue
		[pscustomobject]@{
			ComputerName = $env:COMPUTERNAME
			ServiceName  = $name
			Exists       = [bool] $service
			Status       = if ($service) { [string] $service.Status } else { 'Missing' }
			StartType    = if ($service) { (Get-CimInstance Win32_Service -Filter "Name='$name'" -ErrorAction Stop).StartMode } else { $null }
		}
	}
	$file = Join-Path $OutputPath "ServiceHealth-$(Get-Date -Format yyyyMMdd-HHmmss).csv"
	$results | Export-Csv -LiteralPath $file -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
	Write-ToolkitLog -LogPath $logPath -Level 'INFO' -Message "Report written to $file" -ScriptName 'ServiceHealth'
	$results
	Write-Output "Report: $file"
}
catch {
	Write-ToolkitFailure -LogPath $logPath -ErrorRecord $_ -Message 'Required service health collection failed.' -ScriptName 'ServiceHealth'
}
