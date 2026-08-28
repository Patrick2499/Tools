#requires -Version 5.1
# See Backup-OutlookUserData.md for purpose, Exchange limitations, and usage examples.

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $SourceProfilePath,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $DestinationPath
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
        '-SourceProfilePath'
        ('"{0}"' -f $SourceProfilePath)
        '-DestinationPath'
        ('"{0}"' -f $DestinationPath)
    )

    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $elevatedArguments | Out-Null
    }
    catch {
        Write-Error "Elevation was cancelled or failed: $($_.Exception.Message)"
        exit 1
    }

    exit
}

$sourceProfile = (Resolve-Path -LiteralPath $SourceProfilePath).Path
if (-not (Test-Path -LiteralPath $DestinationPath)) {
    New-Item -Path $DestinationPath -ItemType Directory -Force | Out-Null
}

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$profileName = Split-Path -Path $sourceProfile -Leaf
$backupRoot = Join-Path -Path (Resolve-Path -LiteralPath $DestinationPath).Path -ChildPath "Outlook-$profileName-$timestamp"
New-Item -Path $backupRoot -ItemType Directory -Force | Out-Null

$pstDirectory = Join-Path $backupRoot 'PST'
$signaturesDirectory = Join-Path $backupRoot 'Signatures'
$templatesDirectory = Join-Path $backupRoot 'Templates'
$autocompleteDirectory = Join-Path $backupRoot 'AutoComplete'
$rulesDirectory = Join-Path $backupRoot 'Rules'
foreach ($directory in @($pstDirectory, $signaturesDirectory, $templatesDirectory, $autocompleteDirectory, $rulesDirectory)) {
    New-Item -Path $directory -ItemType Directory -Force | Out-Null
}

function Copy-MatchingFiles {
    param(
        [Parameter(Mandatory = $true)] [string] $Source,
        [Parameter(Mandatory = $true)] [string] $Destination,
        [Parameter(Mandatory = $true)] [string[]] $Patterns
    )

    if (-not (Test-Path -LiteralPath $Source -PathType Container)) {
        return @()
    }

    $copied = New-Object System.Collections.Generic.List[string]
    foreach ($pattern in $Patterns) {
        Get-ChildItem -LiteralPath $Source -Filter $pattern -File -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
            $target = Join-Path $Destination $_.Name
            Copy-Item -LiteralPath $_.FullName -Destination $target -Force
            $copied.Add($_.FullName)
        }
    }
    return @($copied)
}

$pstFiles = @(Copy-MatchingFiles -Source (Join-Path $sourceProfile 'Documents') -Destination $pstDirectory -Patterns @('*.pst'))
$pstFiles += @(Copy-MatchingFiles -Source (Join-Path $sourceProfile 'AppData\Local\Microsoft\Outlook') -Destination $pstDirectory -Patterns @('*.pst'))
$pstFiles += @(Copy-MatchingFiles -Source (Join-Path $sourceProfile 'AppData\Roaming\Microsoft\Outlook') -Destination $pstDirectory -Patterns @('*.pst'))

$signatureSource = Join-Path $sourceProfile 'AppData\Roaming\Microsoft\Signatures'
if (Test-Path -LiteralPath $signatureSource -PathType Container) {
    Copy-Item -LiteralPath $signatureSource -Destination $backupRoot -Recurse -Force
}

$templateSource = Join-Path $sourceProfile 'AppData\Roaming\Microsoft\Templates'
if (Test-Path -LiteralPath $templateSource -PathType Container) {
    Copy-Item -LiteralPath $templateSource -Destination $backupRoot -Recurse -Force
}

$autocompleteFiles = @(Copy-MatchingFiles -Source (Join-Path $sourceProfile 'AppData\Local\Microsoft\Outlook') -Destination $autocompleteDirectory -Patterns @('*.nk2', 'Stream_Autocomplete_*.dat'))
$autocompleteFiles += @(Copy-MatchingFiles -Source (Join-Path $sourceProfile 'AppData\Roaming\Microsoft\Outlook') -Destination $autocompleteDirectory -Patterns @('*.nk2', 'Stream_Autocomplete_*.dat'))

$ruleInventory = New-Object System.Collections.Generic.List[object]
$outlook = $null
try {
    $outlook = New-Object -ComObject Outlook.Application
    $namespace = $outlook.GetNamespace('MAPI')
    foreach ($store in @($namespace.Stores)) {
        $rules = $store.GetRules()
        foreach ($rule in @($rules)) {
            $ruleInventory.Add([pscustomobject]@{
                    StoreDisplayName = $store.DisplayName
                    RuleName         = $rule.Name
                    Enabled          = $rule.Enabled
                    ExecutionOrder   = $rule.ExecutionOrder
                    RuleType         = $rule.RuleType
                })
        }
    }
}
catch {
    Write-Warning "Outlook rules could not be inventoried. Open Outlook and ensure the mailbox profile is available: $($_.Exception.Message)"
}
$rulesPath = Join-Path $rulesDirectory 'RuleInventory.csv'
$ruleInventory | Export-Csv -LiteralPath $rulesPath -NoTypeInformation -Encoding UTF8
finally {
    if ($outlook) {
        try { $outlook.Quit() } catch { }
        [System.Runtime.InteropServices.Marshal]::ReleaseComObject($outlook) | Out-Null
    }
}

$manifest = [ordered]@{
    SchemaVersion      = 1
    CreatedUtc         = (Get-Date).ToUniversalTime().ToString('o')
    SourceComputerName = $env:COMPUTERNAME
    SourceProfilePath  = $sourceProfile
    BackupPath         = $backupRoot
    PSTFiles           = @($pstFiles)
    AutoCompleteFiles  = @($autocompleteFiles)
    RuleInventoryPath  = $rulesPath
    RuleCount          = $ruleInventory.Count
    OSTIncluded        = $false
    OSTReason          = 'OST files are Exchange cached mailbox data tied to the old Outlook profile and machine context. Create a new profile and resynchronize instead.'
    CredentialData     = 'Excluded. Office and Windows credentials must be recreated through normal sign-in.'
    ExcludedPaths      = @(
        'AppData\Local\Microsoft\Outlook\*.ost'
        'AppData\Local\Microsoft\OneAuth'
        'AppData\Local\Microsoft\TokenBroker'
        'AppData\Local\Microsoft\IdentityCache'
        'AppData\Roaming\Microsoft\Credentials'
        'AppData\Roaming\Microsoft\Protect'
    )
}
$manifestPath = Join-Path $backupRoot 'OutlookBackupManifest.json'
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

Write-Output "Outlook backup completed: $backupRoot"
Write-Output "PST files copied: $($pstFiles.Count)"
Write-Output "AutoComplete files copied: $($autocompleteFiles.Count)"
Write-Output "Rules inventoried: $($ruleInventory.Count)"
Write-Output 'OST and cached credentials were intentionally excluded.'
Write-Output "Manifest: $manifestPath"
