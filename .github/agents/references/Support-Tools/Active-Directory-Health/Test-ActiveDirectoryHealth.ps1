#requires -Version 5.1
# See Test-ActiveDirectoryHealth.md for purpose and usage examples.

[CmdletBinding()]
param(
	[string] $OutputPath = 'C:\SupportReports'
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\Toolkit-Logging.ps1')
$logPath = Initialize-ToolkitLog -Directory $OutputPath -ScriptName 'ActiveDirectoryHealth'

try {
	if (-not (Get-Command dcdiag.exe -ErrorAction SilentlyContinue)) { throw 'dcdiag.exe was not found. Run this on a domain controller or management host with the required tools.' }
	Import-Module ActiveDirectory -ErrorAction Stop
	$stamp = Get-Date -Format yyyyMMdd-HHmmss
	$dcdiagPath = Join-Path $OutputPath "DCDiag-$stamp.txt"
	$repadminPath = Join-Path $OutputPath "RepAdmin-$stamp.txt"
	& dcdiag.exe /v /c | Tee-Object -FilePath $dcdiagPath
	if ($LASTEXITCODE -ne 0) { throw "dcdiag.exe returned exit code $LASTEXITCODE." }
	if (Get-Command repadmin.exe -ErrorAction SilentlyContinue) {
		& repadmin.exe /replsummary | Tee-Object -FilePath $repadminPath
		if ($LASTEXITCODE -ne 0) { throw "repadmin.exe returned exit code $LASTEXITCODE." }
	}
	$forest = Get-ADForest -ErrorAction Stop
	$domain = Get-ADDomain -ErrorAction Stop
	Write-ToolkitLog -LogPath $logPath -Level 'INFO' -Message 'Active Directory health reports completed.' -ScriptName 'ActiveDirectoryHealth'
	[pscustomobject]@{ CollectedUtc = (Get-Date).ToUniversalTime().ToString('o'); Forest = $forest.Name; Domain = $domain.DNSRoot; FSMORoleOwner = $domain.PDCEmulator; DCDiagReport = $dcdiagPath; RepAdminReport = $repadminPath }
}
catch {
	Write-ToolkitFailure -LogPath $logPath -ErrorRecord $_ -Message 'Active Directory health check failed.' -ScriptName 'ActiveDirectoryHealth'
}
