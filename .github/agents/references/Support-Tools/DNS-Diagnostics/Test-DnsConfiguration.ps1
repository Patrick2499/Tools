#requires -Version 5.1
# See Test-DnsConfiguration.md for purpose and usage examples.

[CmdletBinding()]
param(
	[string] $DomainName = 'BCS.local',
	[string] $DomainController = 'DC1.BCS.local',
	[string] $OutputPath = 'C:\SupportReports'
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\Toolkit-Logging.ps1')
$logPath = Initialize-ToolkitLog -Directory $OutputPath -ScriptName 'DnsDiagnostics'

try {
	$names = @($DomainName, $DomainController, "_ldap._tcp.$DomainName", "_kerberos._tcp.$DomainName")
	$results = foreach ($name in $names) {
		try {
			[pscustomobject]@{
				Name    = $name
				Success = $true
				Records = @(Resolve-DnsName -Name $name -ErrorAction Stop | Select-Object Name, Type, IPAddress, NameHost, SRV)
				Error   = $null
			}
		}
		catch {
			Write-ToolkitLog -LogPath $logPath -Level 'WARNING' -Message "DNS lookup failed for $name" -ScriptName 'DnsDiagnostics' -ErrorRecord $_
			[pscustomobject]@{ Name = $name; Success = $false; Records = @(); Error = $_.Exception.Message }
		}
	}
	$file = Join-Path $OutputPath "DnsDiagnostics-$(Get-Date -Format yyyyMMdd-HHmmss).json"
	$results | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $file -Encoding UTF8 -ErrorAction Stop
	$results | Select-Object Name, Success, Error
	Write-Output "Report: $file"
}
catch {
	Write-ToolkitFailure -LogPath $logPath -ErrorRecord $_ -Message 'DNS diagnostics report generation failed.' -ScriptName 'DnsDiagnostics'
}
