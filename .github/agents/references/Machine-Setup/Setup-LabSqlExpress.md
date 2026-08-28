# Setup-LabSqlExpress.ps1

## Purpose

Install SQL Server Express Database Engine on the dedicated Windows Server 2025 VM, enable TCP connectivity during setup, configure the SQL Browser service when present, and open the SQL Browser firewall port for the lab network.

## Usage

Place the approved SQL Server Express installer on the SQL VM, then run locally as an administrator:

```powershell
.\Setup-LabSqlExpress.ps1 `
    -InstallerPath 'C:\Install\SQLEXPR_x64.exe'
```

The default instance name is `SQLEXPRESS`. To use another named instance:

```powershell
.\Setup-LabSqlExpress.ps1 `
    -InstallerPath 'C:\Install\SQLEXPR_x64.exe' `
    -InstanceName 'INVENTORY'
```

The current Windows account is added as a SQL sysadmin by default. Specify another Windows account when required:

```powershell
.\Setup-LabSqlExpress.ps1 `
    -InstallerPath 'C:\Install\SQLEXPR_x64.exe' `
    -SqlSysAdminAccount 'BCS\Domain Admins'
```

## Notes

- The installer path must point to an approved SQL Express setup executable already present on the VM.
- The script does not download software or embed SQL passwords.
- Use Windows Integrated Authentication for the inventory importer.
- The instance can later be addressed as `SQL1\SQLEXPRESS`.
- The firewall rule opens UDP 1434 for SQL Browser on the Domain profile. Restrict the rule further if the lab network is shared.
- SQL Server version compatibility with Windows Server 2025 should be confirmed for the selected Express installer before installation.
