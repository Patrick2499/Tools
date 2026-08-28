#requires -Version 5.1
# See Get-LocalAdministratorAudit.md for purpose and usage examples.
[CmdletBinding()]
param([string[]]$ComputerName = @('localhost'), [string]$OutputPath = 'C:\SupportReports')
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$results = foreach ($computer in $ComputerName) { try { Get-CimInstance Win32_GroupUser -ComputerName $computer -Filter "GroupComponent LIKE '%Administrators%'" -ErrorAction Stop | ForEach-Object { [pscustomobject]@{ ComputerName = $computer; Group = 'Administrators'; Member = $_.PartComponent; Error = $null } } } catch { [pscustomobject]@{ ComputerName = $computer; Group = 'Administrators'; Member = $null; Error = $_.Exception.Message } } }
if (-not (Test-Path $OutputPath)) { New-Item $OutputPath -ItemType Directory -Force | Out-Null }
$file = Join-Path $OutputPath "LocalAdministrators-$(Get-Date -Format yyyyMMdd-HHmmss).csv"
$results | Export-Csv $file -NoTypeInformation -Encoding UTF8
$results; Write-Output "Report: $file"
