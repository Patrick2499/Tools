# Setup-LabDomainController.ps1

## Purpose

Prepare a fresh Windows Server 2025 VM as the `DC1` domain controller for the `BCS.local` test domain. The script installs Active Directory Domain Services, installs DNS, and promotes the server as a new forest.

## Usage

Run locally on the fresh server as a local administrator:

```powershell
.\Setup-LabDomainController.ps1
```

The script prompts for the Directory Services Restore Mode password. To provide it as a secure value from the current session:

```powershell
$dsrmPassword = Read-Host 'DSRM password' -AsSecureString
.\Setup-LabDomainController.ps1 -SafeModeAdministratorPassword $dsrmPassword
```

If the computer is not named `DC1`, the script renames it and exits. Restart the VM, then run the script again.

## Notes

- Default domain: `BCS.local`.
- Default NetBIOS name: `BCS`.
- The script is intentionally limited to a new forest. It stops if the server is already a domain controller for another forest.
- Domain promotion reboots the server as part of `Install-ADDSForest`.
- Configure a stable IP address and ensure the other VMs use the DC's IP address for DNS before joining them to the domain.
- Do not store the DSRM password in an unattended file or source control.
