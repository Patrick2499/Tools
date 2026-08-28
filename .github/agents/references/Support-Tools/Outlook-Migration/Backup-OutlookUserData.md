# Backup-OutlookUserData.ps1

## Purpose

Prepare Outlook user data for migration to another Windows PC in an Exchange 2013 environment. The tool backs up PST files, signatures, templates, autocomplete/NK2 data, and a readable rule inventory while excluding OST files and cached credentials.

## Usage

Close Outlook and OneDrive, then run PowerShell as an administrator:

```powershell
.\Backup-OutlookUserData.ps1 `
    -SourceProfilePath 'C:\Users\jdoe' `
    -DestinationPath '\\FileServer\MigrationShare\PC01'
```

The backup creates a timestamped `Outlook-jdoe-yyyyMMdd-HHmmss` directory containing `PST`, `Signatures`, `Templates`, `AutoComplete`, `Rules`, `OutlookBackupManifest.json`, and `RuleInventory.csv`.

## Included

- `.pst` files found in common Documents and Outlook locations.
- Outlook signatures, including HTML, TXT, and RTF assets.
- Outlook templates.
- Legacy `.nk2` files and newer `Stream_Autocomplete_*.dat` files when present.
- A rule inventory containing store name, rule name, enabled state, execution order, and rule type.

## Deliberately excluded

- `.ost` files. An Exchange OST is a local cache tied to the old Outlook profile and machine context. Copying it is not a reliable migration method.
- Office 365, Exchange, Entra ID, OneAuth, TokenBroker, Credential Manager, and DPAPI credentials.

The user must authenticate again on the destination PC. These exclusions avoid stale credentials and profile bindings that can interfere with Office 365 or Exchange sign-in.

## Important notes

- This script does not export a portable Outlook rules file. Outlook's rules object model does not provide a dependable general `.rwz` export method; `RuleInventory.csv` is provided as a reconstruction checklist.
- For the best copy, close Outlook before running the script. PST files should not be copied while Outlook has them open.
- If OneDrive, Dropbox, or Google Drive stores PST files, move or copy those PSTs to a local non-synced location first, or ensure the sync agent has made them available.
- A copied `.nk2` file is mainly relevant to older Outlook versions. Newer Outlook uses autocomplete stream data and mailbox/profile state.
- Protect the backup because PSTs and profile data may contain sensitive business information.
