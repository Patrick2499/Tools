# Test-ActiveDirectoryHealth.ps1

Runs `dcdiag`, `repadmin /replsummary`, and reports the current forest, domain, and PDC emulator. Run on `DC1` or a management host with AD tools.

```powershell
.\Test-ActiveDirectoryHealth.ps1 -OutputPath 'C:\SupportReports'
```

Review the generated DCDiag and RepAdmin text reports for replication, DNS, SYSVOL, and NETLOGON failures. This tool is read-only.