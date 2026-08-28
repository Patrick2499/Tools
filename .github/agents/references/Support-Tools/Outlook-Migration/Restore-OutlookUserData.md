# Restore-OutlookUserData.ps1

## Purpose

Restore portable Outlook data into a newly created Windows user profile on a replacement PC. It places PSTs, signatures, templates, and autocomplete data in their expected locations while leaving Exchange cache and credentials to Outlook's normal setup process.

## Usage

1. Create the destination Windows profile by signing in as the user once.
2. Sign out and close Outlook and other applications using that profile.
3. Run PowerShell as an administrator:

```powershell
.\Restore-OutlookUserData.ps1 `
    -BackupPath '\\FileServer\MigrationShare\PC01\Outlook-jdoe-yyyyMMdd-HHmmss' `
    -DestinationProfilePath 'C:\Users\jdoe' `
    -ConfirmRestore
```

`-ConfirmRestore` is mandatory. The script validates `OutlookBackupManifest.json` before copying data and writes `Restore-Robocopy.log`.

## After restore

1. Open Outlook and create or select a new Outlook profile.
2. Provide the user's Exchange 2013 mailbox credentials when prompted.
3. Allow Outlook to create and synchronize a new `.ost` file.
4. Add restored PST files through Outlook and verify their folders.
5. Verify signatures and set the default new-message and reply/forward signatures.
6. Confirm autocomplete behavior. Import or use the restored data only if supported by the Outlook version.
7. Use `Rules\RuleInventory.csv` to recreate and test rules manually. Server-side rules may already be present in the mailbox; client-only rules may require recreation.
8. Verify Outlook profile, send/receive, address book access, shared mailboxes, and delegated permissions.

## Safety

- OST files and cached credentials are not restored.
- The script does not edit the Windows registry or recreate the old Outlook profile.
- Existing matching destination files can be overwritten. Files outside the backup are not deleted.
- Keep the old PC or original backup until the mailbox, PSTs, signatures, autocomplete, and rules have been verified.
