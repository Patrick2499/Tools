# Test-NetworkDiagnostics.ps1

Tests ping, WinRM, DNS resolution, and local default-gateway visibility for one or more computers.

```powershell
.\Test-NetworkDiagnostics.ps1 -ComputerName PC1, PC2, DC1.BCS.local -OutputPath '\\FileServer\Support\Network'
```

Writes a timestamped JSON report. This is read-only and is useful before CIM, remoting, or domain troubleshooting.