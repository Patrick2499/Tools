# Windows and Active Directory Administration Toolkit

> Version 2.0: major cleanup and documentation added.

A PowerShell 5.1 toolkit for the `BCS.local` VMware test environment and Windows administration workflows. The tools are organized so an administrator can find setup, inventory, support, and migration utilities quickly.

## Test lab

| Machine | Role |
|---|---|
| `DC1` | Windows Server 2025 Standard domain controller, DNS, and `BCS.local` |
| `PC1`, `PC2` | Windows 11 Pro 25H2 workstations |
| `SQL1` | Windows Server 2025 Standard with SQL Server Express |

Use direct UNC paths for shared reports and snapshots. Do not store passwords in scripts, XML files, or command lines.

## Machine setup

Located in [.github/agents/references/Machine-Setup](.github/agents/references/Machine-Setup):

- [Setup-LabDomainController.ps1](.github/agents/references/Machine-Setup/Setup-LabDomainController.ps1): installs AD DS and promotes `DC1` as the `BCS.local` forest.
- [Setup-LabWorkstation.ps1](.github/agents/references/Machine-Setup/Setup-LabWorkstation.ps1): renames and joins `PC1` or `PC2` to the domain.
- [Setup-LabSqlExpress.ps1](.github/agents/references/Machine-Setup/Setup-LabSqlExpress.ps1): installs SQL Express on `SQL1` from a locally supplied installer.
- [Lab-Setup-Runbook.md](.github/agents/references/Machine-Setup/Lab-Setup-Runbook.md): recommended VMware order and prerequisites.

Example:

```powershell
.\Setup-LabWorkstation.ps1 -ComputerName PC1
```

## Inventory

Located in [.github/agents/references/Inventory-Tools](.github/agents/references/Inventory-Tools):

- [Get-ComputerInventory.ps1](.github/agents/references/Inventory-Tools/Get-ComputerInventory.ps1): collects CIM inventory from local or remote computers and writes versioned JSON.

Example:

```powershell
.\Get-ComputerInventory.ps1 `
    -ComputerName DC1, PC1, PC2, SQL1 `
    -OutputPath '\\FileServer\Inventory\Snapshots'
```

## Support tools

Each support tool has its own folder under [.github/agents/references/Support-Tools](.github/agents/references/Support-Tools). All scripts are PowerShell 5.1 compatible and include a matching guide.

| Tool | Purpose | Example |
|---|---|---|
| [Ensure-RunningAsAdministrator.ps1](.github/agents/references/Support-Tools/Ensure-Administrator/Ensure-RunningAsAdministrator.ps1) | Relaunches a script with UAC elevation. | Copy the block to the start of an administrative script. |
| [Invoke-RemoteScriptWithCredential.ps1](.github/agents/references/Support-Tools/Remote-Execution/Invoke-RemoteScriptWithCredential.ps1) | Runs a local script remotely under prompted credentials. | `-ComputerName PC1 -ScriptPath .\Task.ps1` |
| [Export-WindowsEventLogs.ps1](.github/agents/references/Support-Tools/Event-Logs/Export-WindowsEventLogs.ps1) | Exports all event logs to `.evtx` and summarizes errors. | `-Days 30 -OutputPath '\\FileServer\Logs\PC1'` |
| [Repair-Windows11CommonIssues.ps1](.github/agents/references/Support-Tools/Windows-Repair/Repair-Windows11CommonIssues.ps1) | Runs DISM, SFC, disk scan, and device diagnostics. | `-ScanDevices` |
| [Backup-UserProfile.ps1](.github/agents/references/Support-Tools/User-Profile/Backup-UserProfile.ps1) | Backs up profile data while excluding cloud content and cached credentials. | `-SourceProfilePath C:\Users\jdoe -DestinationPath '\\FileServer\Migration\PC1'` |
| [Restore-UserProfile.ps1](.github/agents/references/Support-Tools/User-Profile/Restore-UserProfile.ps1) | Restores profile data into an existing destination profile. | `-BackupPath ... -DestinationProfilePath C:\Users\jdoe -ConfirmRestore` |
| [Backup-OutlookUserData.ps1](.github/agents/references/Support-Tools/Outlook-Migration/Backup-OutlookUserData.ps1) | Backs up PSTs, signatures, templates, autocomplete data, and rule inventory. | `-SourceProfilePath C:\Users\jdoe -DestinationPath ...` |
| [Restore-OutlookUserData.ps1](.github/agents/references/Support-Tools/Outlook-Migration/Restore-OutlookUserData.ps1) | Restores Outlook portable data and leaves credentials/OST creation to Outlook. | `-BackupPath ... -DestinationProfilePath C:\Users\jdoe -ConfirmRestore` |
| [Test-NetworkDiagnostics.ps1](.github/agents/references/Support-Tools/Network-Diagnostics/Test-NetworkDiagnostics.ps1) | Tests ping, DNS, WinRM, and local gateway visibility. | `-ComputerName PC1, DC1` |
| [Test-ActiveDirectoryHealth.ps1](.github/agents/references/Support-Tools/Active-Directory-Health/Test-ActiveDirectoryHealth.ps1) | Runs DCDiag and RepAdmin health checks. | Run on `DC1`. |
| [Repair-ComputerSecureChannel.ps1](.github/agents/references/Support-Tools/Secure-Channel/Repair-ComputerSecureChannel.ps1) | Tests or explicitly repairs a domain trust relationship. | `-ComputerName PC1 -Repair` |
| [Test-DnsConfiguration.ps1](.github/agents/references/Support-Tools/DNS-Diagnostics/Test-DnsConfiguration.ps1) | Tests domain, LDAP, and Kerberos DNS records. | `-DomainName BCS.local -DomainController DC1.BCS.local` |
| [Get-WindowsUpdateStatus.ps1](.github/agents/references/Support-Tools/Windows-Updates/Get-WindowsUpdateStatus.ps1) | Reports installed hotfixes and pending reboot state. | Run locally. |
| [Manage-WindowsApplications.ps1](.github/agents/references/Support-Tools/Application-Maintenance/Manage-WindowsApplications.ps1) | Inventories applications, checks WinGet upgrades, and optionally installs approved essentials or upgrades all apps. | `-InstallEssential` or `-UpgradeAll` |
| [Optimize-CorporateWorkstation.ps1](.github/agents/references/Support-Tools/Corporate-Workstation-Optimization/Optimize-CorporateWorkstation.ps1) | Audits startup impact, applies browser efficiency settings, and optionally disables Fax/Xbox services while preserving Defender, Teams, and OneDrive. | Audit first, then `-Apply -ConfigureBrowsers -ApplyCorporateProfile` |
| [Test-RequiredServices.ps1](.github/agents/references/Support-Tools/Service-Health/Test-RequiredServices.ps1) | Reports required service status and startup mode. | `-ServiceName WinRM,Netlogon` |
| [Get-LocalAdministratorAudit.ps1](.github/agents/references/Support-Tools/Local-Admin-Audit/Get-LocalAdministratorAudit.ps1) | Audits local Administrators group membership. | `-ComputerName PC1, PC2, SQL1` |
| [Get-CertificateDiagnostics.ps1](.github/agents/references/Support-Tools/Certificate-Diagnostics/Get-CertificateDiagnostics.ps1) | Finds expired or soon-to-expire machine certificates. | `-ExpiringWithinDays 60` |
| [Test-NetworkPorts.ps1](.github/agents/references/Support-Tools/Port-Connectivity/Test-NetworkPorts.ps1) | Tests common TCP ports for DNS, AD, WinRM, SMB, and SQL. | `-ComputerName DC1, SQL1 -Port 53,445,5985,1433` |
| [New-WindowsSupportBundle.ps1](.github/agents/references/Support-Tools/Support-Bundle/New-WindowsSupportBundle.ps1) | Packages system, service, device, event, and network reports. | `-OutputPath '\\FileServer\SupportBundles\PC1'` |
| [Review-WindowsEventNoise.ps1](.github/agents/references/Support-Tools/Event-Logs/Review-WindowsEventNoise.ps1) | Read-only review of recurring System and Application warnings/errors with a conservative follow-up plan. | `-Days 14 -MinimumOccurrences 5` |
| [Clean-VM.ps1](.github/agents/references/Support-Tools/VMware-Cleanup/Clean-VM.ps1) | Reviews cataloged VMware guest issues and optionally applies backed-up, catalog-approved diagnostic registry settings. | `-Days 14` or explicit `-Apply -IssueId ... -Confirm` |

## SQL and reporting direction

The intended pipeline is:

```text
CIM JSON snapshots -> PowerShell importer -> SQL Server Express -> Access views -> IIS reports later
```

Keep raw JSON, `.evtx`, ZIP bundles, and profile backups in protected file storage. Store normalized inventory, collection status, errors, and history in SQL Express. Use Windows Integrated Authentication and Task Scheduler for imports until a service-based design is justified.

## Toolkit launcher and profiles

Use [Start-AdminToolkit.ps1](Start-AdminToolkit.ps1) to list and launch reviewed local tools:

```powershell
.\Start-AdminToolkit.ps1 -List
.\Start-AdminToolkit.ps1 -ToolName NetworkDiagnostics -Arguments '-ComputerName', 'PC1', 'PC2'
```

The application catalog is [ApplicationCatalog.json](config/ApplicationCatalog.json). Corporate optimization profiles are [OptimizationProfiles.json](config/OptimizationProfiles.json). Review configuration changes in version control before applying them to workstations.
The VMware event/remediation allow-list is [VMwareCleanupCatalog.json](config/VMwareCleanupCatalog.json); only its Microsoft-referenced entries can be reported or applied.

## Standard Windows 11 build

The Standard Build profile is defined in [StandardBuildApplications.json](config/StandardBuildApplications.json). It installs Chrome, Adobe Acrobat Reader, 7-Zip, and Office 365 Business. Chrome's built-in PDF viewer is retained and McAfee is excluded from the package list.

Run the online silent installer from an elevated Windows PowerShell 5.1 session:

```powershell
.\Start-AdminToolkit.ps1 -ToolName StandardBuildApplications -Arguments '-OfficeSourcePath', 'C:\Build\Office'
```

For Windows installation media, [New-Windows11StandardWim.ps1](.github/agents/references/Deployment/New-Windows11StandardWim.ps1) stages the installer into a WIM and runs it through `SetupComplete.cmd` during first boot. Review the payload and test in a VM before using `-Commit`.

## Logging and error handling

Toolkit scripts create timestamped logs under `C:\SupportReports` by default. The launcher writes its run log under the repository `Logs` directory. Major failures are recorded with UTC time, computer name, script name, severity, and exception text before being rethrown. Error-level entries also attempt to write to the Windows Application event log under the `AdminToolkit` source; file logging remains the fallback when event-log registration is unavailable.

## Safety

- Review each guide before running a tool against production systems.
- Mutating actions require explicit switches or confirmation where practical.
- `-ScheduleDiskRepair`, `-RestartWhenComplete`, `-Repair`, and `-ConfirmRestore` have operational consequences.
- Cloud content and cached credentials are intentionally excluded from profile migrations.
- Review generated reports before sharing because they may contain usernames, hostnames, IP addresses, serial numbers, event data, and business content.
