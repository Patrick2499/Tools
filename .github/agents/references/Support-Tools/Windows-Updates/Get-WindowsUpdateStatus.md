# Get-WindowsUpdateStatus.ps1

Reports installed hotfixes and whether Windows has flagged a pending reboot.

```powershell
.\Get-WindowsUpdateStatus.ps1 -OutputPath 'C:\SupportReports'
```

Writes a timestamped JSON file. It does not install updates or restart the machine.