# Test-NetworkPorts.ps1

Tests TCP connectivity to common DNS, Kerberos, LDAP, SMB, WinRM, and SQL ports.

```powershell
.\Test-NetworkPorts.ps1 `
    -ComputerName DC1.BCS.local, SQL1.BCS.local `
    -Port 53, 88, 389, 445, 5985, 1433
```

Writes a timestamped CSV with pass/fail results. It does not alter firewall rules or services.