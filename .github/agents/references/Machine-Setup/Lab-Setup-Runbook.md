# BCS.local VMware Lab Runbook

## Target topology

| VM | Operating system | Role | Name |
|---|---|---|---|
| 1 | Windows Server 2025 Standard | Domain controller and DNS | `DC1` |
| 2 | Windows 11 Pro 25H2 | Domain workstation | `PC1` |
| 3 | Windows 11 Pro 25H2 | Domain workstation | `PC2` |
| 4 | Windows Server 2025 Standard | SQL Server Express | `SQL1` |

Domain: `BCS.local`

## Recommended network order

1. Put all VMs on the same VMware virtual network.
2. Assign `DC1` a stable IP address.
3. Configure `PC1`, `PC2`, and `SQL1` to use the `DC1` IP address for DNS.
4. Install and promote `DC1` with `Setup-LabDomainController.ps1`.
5. Restart the DC when promotion completes and verify DNS and Active Directory.
6. Join `PC1` and `PC2` with `Setup-LabWorkstation.ps1`.
7. Install SQL Express on `SQL1` with `Setup-LabSqlExpress.ps1`.
8. Run the CIM inventory collector against `DC1`, `PC1`, `PC2`, and `SQL1`.
9. Import the JSON into SQL Express after the schema and importer are created.

## Script execution

Run the DC setup locally on the fresh `DC1` VM as a local administrator:

```powershell
.\Setup-LabDomainController.ps1
```

Run the workstation setup locally on each workstation:

```powershell
.\Setup-LabWorkstation.ps1 -ComputerName PC1
.\Setup-LabWorkstation.ps1 -ComputerName PC2
```

Run SQL setup locally on `SQL1` after placing the approved SQL Express installer on the VM:

```powershell
.\Setup-LabSqlExpress.ps1 -InstallerPath 'C:\Install\SQLEXPR_x64.exe'
```

The scripts prompt for credentials where needed. Passwords are intentionally not stored in scripts or unattended files.

## Validation target

The lab is sufficient to test:

- Local and remote CIM sessions.
- Credential prompting and domain authentication.
- JSON inventory collection from multiple computers.
- UNC snapshot storage.
- SQL Express import and historical inventory.
- Access-linked reporting views.
- Later IIS-based reporting.

## Important boundary

The setup scripts are post-install configuration scripts. An `autounattend.xml` file can automate Windows image setup, but it should not contain reusable domain or SQL passwords. Add it later for VM installation settings, then run these scripts for role configuration.
