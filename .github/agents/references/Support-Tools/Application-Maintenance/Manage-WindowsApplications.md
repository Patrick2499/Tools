# Manage-WindowsApplications.ps1

## Purpose

Inventory installed applications, check for available WinGet upgrades, optionally install an approved essentials list, and optionally upgrade all WinGet-managed applications. This complements `Get-WindowsUpdateStatus.ps1`, which reports Windows operating-system updates rather than application updates.

The tool is designed for Windows 11 administrator sessions and does not install or upgrade anything unless an action switch is supplied.

## Usage

Inventory installed packages and check for upgrades only:

```powershell
.\Manage-WindowsApplications.ps1
```

Install the default essentials list silently:

```powershell
.\Manage-WindowsApplications.ps1 -InstallEssential
```

The default package IDs are:

- `7zip.7zip`
- `Notepad++.Notepad++`
- `VideoLAN.VLC`

Use an approved custom list:

```powershell
.\Manage-WindowsApplications.ps1 `
    -InstallEssential `
    -EssentialPackageId '7zip.7zip', 'Microsoft.VisualStudioCode'
```

Upgrade all applications managed by WinGet:

```powershell
.\Manage-WindowsApplications.ps1 -UpgradeAll
```

Store reports on a UNC path:

```powershell
.\Manage-WindowsApplications.ps1 `
    -OutputPath '\\FileServer\Support\Applications\PC1'
```

## Output

Each run creates a timestamped directory containing:

- `InstalledPackages.csv`: package records returned by PowerShell PackageManagement.
- `WinGetList.txt`: WinGet application inventory.
- `WinGetUpgrades.txt`: available upgrade results.
- `Actions.csv`: requested installation or upgrade actions and exit codes.
- `ApplicationMaintenanceManifest.json`: collection metadata and selected switches.

## Prerequisites and safety

- Requires Windows 11 and `winget.exe` from Microsoft App Installer for WinGet operations.
- Run as an administrator when installing machine-wide packages or upgrading protected applications.
- Inventory and upgrade-check behavior is read-only.
- `-InstallEssential` uses exact package IDs and silent installation, so review the list before deployment.
- `-UpgradeAll` may upgrade many applications and can change application behavior. Use a maintenance window and test in the lab first.
- WinGet package availability, installer switches, licensing, and reboot behavior are controlled by each package; review the generated logs.
- The tool does not bypass application licensing or security controls and does not store credentials.
