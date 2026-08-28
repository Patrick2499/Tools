#requires -Version 5.1
# See Test-NetworkDiagnostics.md for purpose and usage examples.

[CmdletBinding()]
param(
    [string[]] $ComputerName = @('localhost'),
    [string] $OutputPath = 'C:\SupportReports'
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\Toolkit-Logging.ps1')
$logPath = Initialize-ToolkitLog -Directory $OutputPath -ScriptName 'NetworkDiagnostics'

try {
    $results = foreach ($computer in $ComputerName) {
        $record = [ordered]@{ ComputerName = $computer; CollectedUtc = (Get-Date).ToUniversalTime().ToString('o'); Ping = $null; WinRM = $null; DNS = $null; DefaultGateway = $null; Errors = @() }
        try { $record.Ping = Test-Connection -ComputerName $computer -Count 2 -Quiet -ErrorAction Stop } catch { $record.Errors += "Ping: $($_.Exception.Message)"; Write-ToolkitLog -LogPath $logPath -Level 'WARNING' -Message "Ping failed for $computer" -ScriptName 'NetworkDiagnostics' -ErrorRecord $_ }
        try { Test-WSMan -ComputerName $computer -ErrorAction Stop | Out-Null; $record.WinRM = $true } catch { $record.WinRM = $false; $record.Errors += "WinRM: $($_.Exception.Message)"; Write-ToolkitLog -LogPath $logPath -Level 'WARNING' -Message "WinRM test failed for $computer" -ScriptName 'NetworkDiagnostics' -ErrorRecord $_ }
        try { $record.DNS = [bool](Resolve-DnsName -Name $computer -ErrorAction Stop) } catch { $record.DNS = $false; $record.Errors += "DNS: $($_.Exception.Message)"; Write-ToolkitLog -LogPath $logPath -Level 'WARNING' -Message "DNS test failed for $computer" -ScriptName 'NetworkDiagnostics' -ErrorRecord $_ }
        if ($computer -in @('localhost', '.', $env:COMPUTERNAME)) { try { $record.DefaultGateway = @(Get-NetIPConfiguration -ErrorAction Stop | Where-Object { $_.IPv4DefaultGateway } | ForEach-Object { $_.IPv4DefaultGateway.NextHop }) } catch { $record.Errors += "Gateway: $($_.Exception.Message)"; Write-ToolkitLog -LogPath $logPath -Level 'WARNING' -Message 'Default gateway discovery failed.' -ScriptName 'NetworkDiagnostics' -ErrorRecord $_ } }
        [pscustomobject] $record
    }
    $file = Join-Path $OutputPath "NetworkDiagnostics-$(Get-Date -Format yyyyMMdd-HHmmss).json"
    $results | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $file -Encoding UTF8 -ErrorAction Stop
    $results
    Write-Output "Report: $file"
}
catch {
    Write-ToolkitFailure -LogPath $logPath -ErrorRecord $_ -Message 'Network diagnostics report generation failed.' -ScriptName 'NetworkDiagnostics'
}
