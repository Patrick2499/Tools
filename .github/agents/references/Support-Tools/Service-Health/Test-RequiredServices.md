# Test-RequiredServices.ps1

Checks required service existence, status, and startup mode. Defaults include WinRM, Event Log, Windows Update, BITS, DNS Client, Workstation, and Netlogon.

```powershell
.\Test-RequiredServices.ps1 -OutputPath '\\FileServer\Support\Services'
```

Override the list with `-ServiceName WinRM,Netlogon`. Writes a timestamped CSV and makes no service changes.