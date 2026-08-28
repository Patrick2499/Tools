#requires -Version 5.1
# See Setup-LabDomainController.md for purpose, prerequisites, and usage examples.

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $ComputerName = 'DC1',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $DomainName = 'BCS.local',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $NetBIOSName = 'BCS',

    [Parameter()]
    [System.Security.SecureString] $SafeModeAdministratorPassword
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

if (-not $SafeModeAdministratorPassword) {
    $SafeModeAdministratorPassword = Read-Host -Prompt 'Enter the DSRM administrator password' -AsSecureString
}

if ($env:COMPUTERNAME -ne $ComputerName) {
    Rename-Computer -NewName $ComputerName -Force
    Write-Output "Computer renamed to $ComputerName. Restart the VM, then run this script again."
    exit 0
}

$adFeature = Get-WindowsFeature -Name AD-Domain-Services
if (-not $adFeature.Installed) {
    Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools | Out-Null
}

Import-Module ActiveDirectory -ErrorAction Stop
$forest = Get-ADForest -ErrorAction SilentlyContinue
if ($forest) {
    if ($forest.RootDomain -ne $DomainName) {
        throw "This server is already a domain controller for '$($forest.RootDomain)', not '$DomainName'."
    }

    Write-Output "Domain controller setup is already complete for $DomainName."
    exit 0
}

Install-ADDSForest `
    -DomainName $DomainName `
    -DomainNetbiosName $NetBIOSName `
    -InstallDns `
    -SafeModeAdministratorPassword $SafeModeAdministratorPassword `
    -Force
