#requires -Version 5.1
# See Invoke-RemoteScriptWithCredential.md for purpose, prerequisites, and usage examples.

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string] $ComputerName,

    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })]
    [string] $ScriptPath,

    [Parameter()]
    [object[]] $ArgumentList
)

$credential = Get-Credential -Message "Enter the account to use on $ComputerName"

$invokeParameters = @{
    ComputerName = $ComputerName
    Credential   = $credential
    FilePath     = (Resolve-Path -LiteralPath $ScriptPath).Path
    ErrorAction  = 'Stop'
}

if ($ArgumentList) {
    $invokeParameters.ArgumentList = $ArgumentList
}

try {
    Invoke-Command @invokeParameters
}
catch {
    Write-Error "Remote script execution failed on '$ComputerName': $($_.Exception.Message)"
    exit 1
}
