#requires -Version 5.1
# See Setup-LabWorkstation.md for purpose, prerequisites, and usage examples.

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $ComputerName,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $DomainName = 'BCS.local',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $DomainController = 'DC1.BCS.local',

    [Parameter()]
    [System.Management.Automation.PSCredential] $DomainCredential,

    [Parameter()]
    [string] $OUPath
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

if (-not $DomainCredential) {
    $DomainCredential = Get-Credential -Message "Enter an account permitted to join computers to $DomainName"
}

if ($env:COMPUTERNAME -ne $ComputerName) {
    Rename-Computer -NewName $ComputerName -Force
    Write-Output "Computer renamed to $ComputerName. Restart the VM, then run this script again."
    exit 0
}

$domain = Get-CimInstance -ClassName Win32_ComputerSystem
if ($domain.PartOfDomain) {
    if ($domain.Domain -ieq $DomainName) {
        Write-Output "$ComputerName is already joined to $DomainName."
        exit 0
    }

    throw "$ComputerName is already joined to another domain: $($domain.Domain)."
}

$joinParameters = @{
    DomainName  = $DomainName
    Credential  = $DomainCredential
    Server      = $DomainController
    Force       = $true
    Restart     = $true
    ErrorAction = 'Stop'
}

if ($OUPath) {
    $joinParameters.OUPath = $OUPath
}

Add-Computer @joinParameters
