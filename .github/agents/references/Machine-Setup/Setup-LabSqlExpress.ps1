#requires -Version 5.1
# See Setup-LabSqlExpress.md for purpose, prerequisites, and usage examples.

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })]
    [string] $InstallerPath,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $InstanceName = 'SQLEXPRESS',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $SqlSysAdminAccount = "$env:USERDOMAIN\$env:USERNAME"
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$arguments = @(
    '/Q'
    '/ACTION=Install'
    '/FEATURES=SQLENGINE'
    "/INSTANCENAME=$InstanceName"
    '/SQLSVCSTARTUPTYPE=Automatic'
    '/SQLSVCACCOUNT="NT AUTHORITY\NETWORK SERVICE"'
    "/SQLSYSADMINACCOUNTS=$SqlSysAdminAccount"
    '/TCPENABLED=1'
    '/IACCEPTSQLSERVERLICENSETERMS'
)

Write-Output "Installing SQL Server Express instance '$InstanceName'."
$process = Start-Process -FilePath $InstallerPath -ArgumentList $arguments -Wait -PassThru
if ($process.ExitCode -ne 0) {
    throw "SQL Server Express setup failed with exit code $($process.ExitCode)."
}

$browserService = Get-Service -Name 'SQLBrowser' -ErrorAction SilentlyContinue
if ($browserService) {
    Set-Service -Name 'SQLBrowser' -StartupType Automatic
    if ($browserService.Status -ne 'Running') {
        Start-Service -Name 'SQLBrowser'
    }
}

$firewallRule = Get-NetFirewallRule -DisplayName 'SQL Server Express Browser' -ErrorAction SilentlyContinue
if (-not $firewallRule) {
    New-NetFirewallRule `
        -DisplayName 'SQL Server Express Browser' `
        -Direction Inbound `
        -Protocol UDP `
        -LocalPort 1434 `
        -Action Allow `
        -Profile Domain | Out-Null
}

Write-Output "SQL Server Express setup completed. Connect using $env:COMPUTERNAME\$InstanceName."
