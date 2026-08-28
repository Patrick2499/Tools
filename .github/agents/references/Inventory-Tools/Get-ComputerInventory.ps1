#requires -Version 5.1
# See Get-ComputerInventory.md for purpose, prerequisites, and usage examples.

[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string[]] $ComputerName = @('localhost'),

    [Parameter()]
    [System.Management.Automation.PSCredential] $Credential,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $OutputPath = 'C:\InventoryExports',

    [Parameter()]
    [ValidateRange(1, 100)]
    [int] $OperationTimeoutSec = 30
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Convert-ToUtcString {
    param(
        [Parameter(ValueFromPipeline = $true)]
        [object] $Value
    )

    if ($null -eq $Value -or [string]::IsNullOrWhiteSpace([string]$Value)) {
        return $null
    }

    try {
        return ([DateTime]$Value).ToUniversalTime().ToString('o')
    }
    catch {
        return [string]$Value
    }
}

function Get-CimRecord {
    param(
        [Parameter(Mandatory = $true)]
        [Microsoft.Management.Infrastructure.CimSession] $CimSession,

        [Parameter(Mandatory = $true)]
        [string] $ClassName,

        [Parameter()]
        [string] $Filter
    )

    $parameters = @{
        ClassName          = $ClassName
        CimSession         = $CimSession
        OperationTimeoutSec = $OperationTimeoutSec
        ErrorAction        = 'Stop'
    }

    if ($Filter) {
        $parameters.Filter = $Filter
    }

    return @(Get-CimInstance @parameters)
}

function Get-InventorySnapshot {
    param(
        [Parameter(Mandatory = $true)]
        [string] $TargetComputerName
    )

    $snapshot = [ordered]@{
        SchemaVersion    = 1
        CollectorVersion = '1.0.0'
        ComputerName     = $TargetComputerName
        CollectedUtc     = (Get-Date).ToUniversalTime().ToString('o')
        CollectionStatus = 'Failed'
        Errors            = @()
        ComputerSystem   = $null
        OperatingSystem  = $null
        BIOS             = $null
        Processors       = @()
        MemoryModules    = @()
        LogicalDisks     = @()
        NetworkAdapters  = @()
    }

    $sessionParameters = @{
        ComputerName = $TargetComputerName
        OperationTimeoutSec = $OperationTimeoutSec
        ErrorAction = 'Stop'
    }

    if ($Credential) {
        $sessionParameters.Credential = $Credential
    }

    $cimSession = $null
    try {
        $cimSession = New-CimSession @sessionParameters

        $computerSystem = Get-CimRecord -CimSession $cimSession -ClassName 'Win32_ComputerSystem' | Select-Object -First 1
        if ($computerSystem) {
            $snapshot.ComputerName = $computerSystem.Name
            $snapshot.ComputerSystem = [ordered]@{
                Manufacturer       = $computerSystem.Manufacturer
                Model              = $computerSystem.Model
                Domain             = $computerSystem.Domain
                PartOfDomain       = $computerSystem.PartOfDomain
                UserName           = $computerSystem.UserName
                TotalPhysicalMemory = $computerSystem.TotalPhysicalMemory
                NumberOfProcessors = $computerSystem.NumberOfProcessors
                NumberOfLogicalProcessors = $computerSystem.NumberOfLogicalProcessors
            }
        }

        $operatingSystem = Get-CimRecord -CimSession $cimSession -ClassName 'Win32_OperatingSystem' | Select-Object -First 1
        if ($operatingSystem) {
            $snapshot.OperatingSystem = [ordered]@{
                Caption        = $operatingSystem.Caption
                Version        = $operatingSystem.Version
                BuildNumber    = $operatingSystem.BuildNumber
                Architecture   = $operatingSystem.OSArchitecture
                InstallDateUtc = Convert-ToUtcString $operatingSystem.InstallDate
                LastBootUtc    = Convert-ToUtcString $operatingSystem.LastBootUpTime
            }
        }

        $bios = Get-CimRecord -CimSession $cimSession -ClassName 'Win32_BIOS' | Select-Object -First 1
        if ($bios) {
            $snapshot.BIOS = [ordered]@{
                Manufacturer = $bios.Manufacturer
                Name         = $bios.Name
                Version      = $bios.SMBIOSBIOSVersion
                SerialNumber = $bios.SerialNumber
                ReleaseDateUtc = Convert-ToUtcString $bios.ReleaseDate
            }
        }

        $snapshot.Processors = @(Get-CimRecord -CimSession $cimSession -ClassName 'Win32_Processor' | ForEach-Object {
            [ordered]@{
                Name                   = $_.Name
                Manufacturer           = $_.Manufacturer
                SocketDesignation      = $_.SocketDesignation
                NumberOfCores          = $_.NumberOfCores
                NumberOfLogicalCores  = $_.NumberOfLogicalCores
                MaxClockSpeedMHz      = $_.MaxClockSpeed
            }
        })

        $snapshot.MemoryModules = @(Get-CimRecord -CimSession $cimSession -ClassName 'Win32_PhysicalMemory' | ForEach-Object {
            [ordered]@{
                CapacityBytes = $_.Capacity
                SpeedMHz      = $_.Speed
                Manufacturer  = $_.Manufacturer
                PartNumber    = $_.PartNumber
                SerialNumber  = $_.SerialNumber
                DeviceLocator = $_.DeviceLocator
            }
        })

        $snapshot.LogicalDisks = @(Get-CimRecord -CimSession $cimSession -ClassName 'Win32_LogicalDisk' -Filter "DriveType = 3" | ForEach-Object {
            [ordered]@{
                DeviceId      = $_.DeviceID
                VolumeName    = $_.VolumeName
                FileSystem    = $_.FileSystem
                SizeBytes     = $_.Size
                FreeSpaceBytes = $_.FreeSpace
            }
        })

        $snapshot.NetworkAdapters = @(Get-CimRecord -CimSession $cimSession -ClassName 'Win32_NetworkAdapterConfiguration' -Filter 'IPEnabled = TRUE' | ForEach-Object {
            [ordered]@{
                Description = $_.Description
                MACAddress  = $_.MACAddress
                IPAddress   = @($_.IPAddress)
                IPSubnet    = @($_.IPSubnet)
                DefaultGateway = @($_.DefaultIPGateway)
                DHCPEnabled = $_.DHCPEnabled
            }
        })

        $snapshot.CollectionStatus = 'Succeeded'
    }
    catch {
        $snapshot.Errors = @($_.Exception.Message)
    }
    finally {
        if ($cimSession) {
            Remove-CimSession -CimSession $cimSession -ErrorAction SilentlyContinue
        }
    }

    return [pscustomobject]$snapshot
}

if (-not (Test-Path -LiteralPath $OutputPath)) {
    New-Item -Path $OutputPath -ItemType Directory -Force | Out-Null
}

$remoteTargets = @($ComputerName | Where-Object { $_ -notin @('.', 'localhost', $env:COMPUTERNAME) })
if ($remoteTargets.Count -gt 0 -and $null -eq $Credential) {
    $Credential = Get-Credential -Message 'Enter credentials for the remote computer(s)'
}

$inventory = [ordered]@{
    SchemaVersion    = 1
    CollectorVersion = '1.0.0'
    CollectedBy      = [Environment]::UserName
    CollectedUtc     = (Get-Date).ToUniversalTime().ToString('o')
    Snapshots        = @($ComputerName | ForEach-Object {
        Write-Verbose "Collecting inventory from $_"
        Get-InventorySnapshot -TargetComputerName $_
    })
}

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$outputFile = Join-Path -Path $OutputPath -ChildPath "ComputerInventory-$timestamp.json"
$inventory | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $outputFile -Encoding UTF8

$inventory.Snapshots | Select-Object ComputerName, CollectionStatus, CollectedUtc, Errors
Write-Output "Inventory file: $outputFile"
