#requires -Version 5.1
# See Test-NetworkPorts.md for purpose and usage examples.

[CmdletBinding()]
param(
	[Parameter(Mandatory = $true)] [string[]] $ComputerName,
	[int[]] $Port = @(53, 88, 135, 139, 389, 445, 5985, 1433),
	[string] $OutputPath = 'C:\SupportReports'
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\Toolkit-Logging.ps1')
$logPath = Initialize-ToolkitLog -Directory $OutputPath -ScriptName 'PortConnectivity'

try {
	$results = foreach ($computer in $ComputerName) {
		foreach ($portNumber in $Port) {
			$test = Test-NetConnection -ComputerName $computer -Port $portNumber -InformationLevel Quiet -WarningAction SilentlyContinue -ErrorAction Stop
			[pscustomobject]@{
				ComputerName     = $computer
				Port             = $portNumber
				TcpTestSucceeded = $test
				TestedUtc        = (Get-Date).ToUniversalTime().ToString('o')
			}
		}
	}
	$file = Join-Path $OutputPath "PortConnectivity-$(Get-Date -Format yyyyMMdd-HHmmss).csv"
	$results | Export-Csv -LiteralPath $file -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
	Write-ToolkitLog -LogPath $logPath -Level 'INFO' -Message "Report written to $file" -ScriptName 'PortConnectivity'
	$results
	Write-Output "Report: $file"
}
catch {
	Write-ToolkitFailure -LogPath $logPath -ErrorRecord $_ -Message 'Network port testing failed.' -ScriptName 'PortConnectivity'
}
