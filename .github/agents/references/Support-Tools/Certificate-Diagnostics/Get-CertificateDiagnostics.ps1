#requires -Version 5.1
# See Get-CertificateDiagnostics.md for purpose and usage examples.
[CmdletBinding()]
param([int]$ExpiringWithinDays = 30, [string]$OutputPath = 'C:\SupportReports')
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$cutoff = (Get-Date).AddDays($ExpiringWithinDays)
$stores = Get-ChildItem Cert:\LocalMachine -ErrorAction Stop | Where-Object { $_.PSIsContainer }
$results = foreach ($store in $stores) { Get-ChildItem $store.PSPath -ErrorAction SilentlyContinue | Where-Object { $_.NotAfter -le $cutoff } | Select-Object @{n='Store';e={$store.PSChildName}}, Subject, Issuer, Thumbprint, NotBefore, NotAfter, HasPrivateKey }
if (-not (Test-Path $OutputPath)) { New-Item $OutputPath -ItemType Directory -Force | Out-Null }
$file = Join-Path $OutputPath "CertificateDiagnostics-$(Get-Date -Format yyyyMMdd-HHmmss).csv"
$results | Export-Csv $file -NoTypeInformation -Encoding UTF8
$results; Write-Output "Report: $file"
