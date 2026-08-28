# New-WindowsSupportBundle.ps1

Collects a compact support bundle containing computer information, services, devices, recent System/Application events, and network configuration.

```powershell
.\New-WindowsSupportBundle.ps1 -OutputPath '\\FileServer\SupportBundles\PC1'
```

Creates a timestamped directory and ZIP archive. Review the contents for sensitive host, user, network, and event data before sharing.