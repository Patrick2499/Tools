#requires -Version 5.1
# See Optimize-CorporateWorkstation.md for purpose, safety, and usage examples.

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string] $OutputPath = 'C:\SupportReports',

    [Parameter()]
    [switch] $Apply,

    [Parameter()]
    [switch] $ConfigureBrowsers,

    [Parameter()]
    [switch] $ApplyCorporateProfile
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-IsAdministrator)) {
    $elevatedArguments = @(
        '-NoProfile'
        '-ExecutionPolicy'
        'Bypass'
        '-File'
        ('"{0}"' -f $PSCommandPath)
        '-OutputPath'
        ('"{0}"' -f $OutputPath)
    )
    if ($Apply) { $elevatedArguments += '-Apply' }
    if ($ConfigureBrowsers) { $elevatedArguments += '-ConfigureBrowsers' }
    if ($ApplyCorporateProfile) { $elevatedArguments += '-ApplyCorporateProfile' }

    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $elevatedArguments | Out-Null
    }
    catch {
        Write-Error "Elevation was cancelled or failed: $($_.Exception.Message)"
        exit 1
    }
    exit
}

if (-not (Test-Path -LiteralPath $OutputPath)) {
    New-Item -Path $OutputPath -ItemType Directory -Force | Out-Null
}
$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$reportRoot = Join-Path -Path (Resolve-Path -LiteralPath $OutputPath).Path -ChildPath "WorkstationOptimization-$timestamp"
New-Item -Path $reportRoot -ItemType Directory -Force | Out-Null

$startupEntries = @(Get-CimInstance -ClassName Win32_StartupCommand -ErrorAction SilentlyContinue |
    Select-Object Name, Command, Location, User)
$services = @(Get-CimInstance -ClassName Win32_Service -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -in @('W32Time', 'Dnscache', 'Netlogon', 'NlaSvc', 'NetworkLocationWizard', 'lfsvc', 'WinRM') } |
    Select-Object Name, DisplayName, State, StartMode)
$browserPaths = [ordered]@{
    Chrome  = Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data'
    Edge    = Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data'
    Brave   = Join-Path $env:LOCALAPPDATA 'BraveSoftware\Brave-Browser\User Data'
    Firefox = Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles'
}

$changes = New-Object System.Collections.Generic.List[object]
$registryBackupPath = $null

$optionalServiceProfile = [ordered]@{
    Fax = 'Disabled'
    XblAuthManager = 'Disabled'
    XblGameSave = 'Disabled'
    XboxGipSvc = 'Disabled'
    XboxNetApiSvc = 'Disabled'
}

if ($Apply) {
    $registryBackupPath = Join-Path $reportRoot 'UserSettingsBackup.reg'
    & reg.exe export 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run' $registryBackupPath /y | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Warning 'Could not export the current-user startup registry key.'
    }

    $edgeRunKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    if (Test-Path -LiteralPath $edgeRunKey) {
        $edgeEntries = Get-ItemProperty -Path $edgeRunKey
        foreach ($property in $edgeEntries.PSObject.Properties) {
            if ($property.Name -match 'MicrosoftEdgeAutoLaunch' -or ([string]$property.Value -match 'msedge\.exe.*(--no-startup-window|--startup)')) {
                if ($PSCmdlet.ShouldProcess($property.Name, 'Remove Edge automatic startup entry')) {
                    Remove-ItemProperty -Path $edgeRunKey -Name $property.Name -Force
                    $changes.Add([pscustomobject]@{ Area = 'Startup'; Setting = $property.Name; Action = 'Removed Edge auto-start entry' })
                }
            }
        }
    }
}

if ($Apply -and $ConfigureBrowsers) {
    $browserPolicies = @(
        @{ Browser = 'Chrome'; Path = 'HKCU:\Software\Policies\Google\Chrome'; Values = @{ HighEfficiencyModeEnabled = 1; BackgroundModeEnabled = 0 } }
        @{ Browser = 'Edge'; Path = 'HKCU:\Software\Policies\Microsoft\Edge'; Values = @{ StartupBoostEnabled = 0; BackgroundModeEnabled = 0; SleepingTabsEnabled = 1; SleepingTabsTimeout = 300000 } }
        @{ Browser = 'Brave'; Path = 'HKCU:\Software\Policies\BraveSoftware\Brave'; Values = @{ HighEfficiencyModeEnabled = 1; BackgroundModeEnabled = 0 } }
    )

    foreach ($policy in $browserPolicies) {
        if (-not (Test-Path -LiteralPath $policy.Path)) {
            New-Item -Path $policy.Path -Force | Out-Null
        }
        foreach ($setting in $policy.Values.Keys) {
            if ($PSCmdlet.ShouldProcess("$($policy.Browser) $setting", 'Set browser efficiency policy')) {
                New-ItemProperty -Path $policy.Path -Name $setting -PropertyType DWord -Value $policy.Values[$setting] -Force | Out-Null
                $changes.Add([pscustomobject]@{ Area = 'Browser'; Setting = "$($policy.Browser)\$setting"; Action = "Set to $($policy.Values[$setting])" })
            }
        }
    }
}

if ($Apply -and $ApplyCorporateProfile) {
    foreach ($serviceName in $optionalServiceProfile.Keys) {
        $service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
        if ($service -and $PSCmdlet.ShouldProcess($serviceName, 'Disable optional service')) {
            Set-Service -Name $serviceName -StartupType Disabled
            if ($service.Status -eq 'Running') {
                Stop-Service -Name $serviceName -Force -ErrorAction SilentlyContinue
            }
            $changes.Add([pscustomobject]@{ Area = 'Service'; Setting = $serviceName; Action = 'Disabled' })
        }
    }
}

$browserStatus = foreach ($browser in $browserPaths.Keys) {
    [pscustomobject]@{ Browser = $browser; ProfilePath = $browserPaths[$browser]; ProfileDetected = Test-Path -LiteralPath $browserPaths[$browser] ; ConfigurationAction = if ($browser -eq 'Firefox') { 'No policy change applied; use Firefox settings or enterprise policies.' } elseif ($ConfigureBrowsers -and $Apply) { 'Efficiency policy configured' } else { 'Audit only' } }
}

$startupPath = Join-Path $reportRoot 'StartupInventory.csv'
$servicePath = Join-Path $reportRoot 'ProtectedServiceInventory.csv'
$browserPath = Join-Path $reportRoot 'BrowserInventory.csv'
$changesPath = Join-Path $reportRoot 'Changes.csv'
$startupEntries | Export-Csv -LiteralPath $startupPath -NoTypeInformation -Encoding UTF8
$services | Export-Csv -LiteralPath $servicePath -NoTypeInformation -Encoding UTF8
$browserStatus | Export-Csv -LiteralPath $browserPath -NoTypeInformation -Encoding UTF8
$changes | Export-Csv -LiteralPath $changesPath -NoTypeInformation -Encoding UTF8

$manifest = [ordered]@{
    SchemaVersion = 1
    ComputerName = $env:COMPUTERNAME
    CollectedUtc = (Get-Date).ToUniversalTime().ToString('o')
    Apply = [bool]$Apply
    ConfigureBrowsers = [bool]$ConfigureBrowsers
    ApplyCorporateProfile = [bool]$ApplyCorporateProfile
    StartupInventory = $startupPath
    ProtectedServiceInventory = $servicePath
    BrowserInventory = $browserPath
    Changes = $changesPath
    RegistryBackup = $registryBackupPath
    PreservedServices = @('lfsvc (Location)', 'W32Time (Windows Time)', 'Dnscache (DNS Client)', 'Netlogon (domain authentication)', 'NlaSvc (Network Location Awareness)', 'WinRM')
    PreservedApplications = @('Microsoft Defender Antivirus', 'Microsoft Teams', 'OneDrive')
    DisabledOptionalServices = if ($Apply -and $ApplyCorporateProfile) { @($optionalServiceProfile.Keys) } else { @() }
    FirefoxNote = 'Firefox was inventoried but not changed because it has no direct equivalent to Chromium Memory Saver that is safe to impose generically.'
}
$manifestPath = Join-Path $reportRoot 'OptimizationManifest.json'
$manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

Write-Output "Optimization report: $reportRoot"
Write-Output "Startup entries found: $($startupEntries.Count)"
Write-Output "Protected services checked: $($services.Count)"
Write-Output "Changes applied: $($changes.Count)"
Write-Output "Corporate optional service profile applied: $([bool]($Apply -and $ApplyCorporateProfile))"
Write-Output 'Microsoft Defender Antivirus, Microsoft Teams, and OneDrive were preserved.'
