# Repair-ComputerSecureChannel.ps1

Tests a workstation's trust relationship with `BCS.local`. It only repairs when `-Repair` is explicitly supplied and supports PowerShell confirmation behavior.

```powershell
.\Repair-ComputerSecureChannel.ps1 -ComputerName PC1
.\Repair-ComputerSecureChannel.ps1 -ComputerName PC1 -Repair -Credential (Get-Credential)
```

Run as an administrator. A repair requires domain connectivity and an account authorized to repair the computer trust.