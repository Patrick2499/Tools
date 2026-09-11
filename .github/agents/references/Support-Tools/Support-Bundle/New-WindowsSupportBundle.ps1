# requires -Version 5.1
# See New-WindowsSupportBundle.md for purpose and usage examples.

[CmdletBinding()]
param(
  [string] $OutputPath = 'C:\SupportReports'
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\Toolkit-Logging.ps1')
$logPath = Initialize-ToolkitLog -Directory $OutputPath -ScriptName 'SupportBundle'

try {
  $stamp  = Get-Date -Format yyyyMMdd-HHmmss
  $bundle = Join-Path $OutputPath "SupportBundle-$env:COMPUTERNAME-$stamp"
  New-Item -Path $bundle -ItemType Directory -Force -ErrorAction Stop | Out-Null
  Get-ComputerInfo -ErrorAction Stop | Out-File -FilePath (Join-Path $bundle 'ComputerInfo.txt')
  Get-Service -ErrorAction Stop | Sort-Object Status, Name | Format-Table -AutoSize | Out-File -FilePath (Join-Path $bundle 'Services.txt')
  Get-PnpDevice -ErrorAction Stop | Format-Table -AutoSize | Out-File -FilePath (Join-Path $bundle 'Devices.txt')
  Get-WinEvent -FilterHashtable @{ LogName = 'System', 'Application'; StartTime = (Get-Date).AddDays(-7) } -MaxEvents 500 -ErrorAction Stop | Format-List * | Out-File -FilePath (Join-Path $bundle 'RecentEvents.txt')
  Get-NetIPConfiguration -ErrorAction Stop | Format-List * | Out-File -FilePath (Join-Path $bundle 'Network.txt')
  $archivePath = "$bundle.zip"
  Compress-Archive -Path (Join-Path $bundle '*') -DestinationPath $archivePath -Force -ErrorAction Stop
  Write-ToolkitLog -LogPath $logPath -Level 'INFO' -Message "Support bundle created at $archivePath" -ScriptName 'SupportBundle'
  Write-Output "Support bundle: $archivePath"
}
catch {
  Write-ToolkitFailure -LogPath $logPath -ErrorRecord $_ -Message 'Support bundle creation failed.' -ScriptName 'SupportBundle'
}
