# Restore-UserProfile.ps1

## Purpose

Restore user data from a `Backup-UserProfile.ps1` backup into a profile that has already been created on the destination PC. The restore copies data and inherited destination permissions, but does not restore Windows registry hives or cached credentials.

## Usage

First sign in to the new PC as the target user once so Windows creates the destination profile. Sign out of that user and close applications using the profile. Then run PowerShell as an administrator:

```powershell
.\Restore-UserProfile.ps1 `
    -BackupPath 'D:\ProfileBackups\UserProfile-jdoe-yyyyMMdd-HHmmss' `
    -DestinationProfilePath 'C:\Users\jdoe' `
    -ConfirmRestore
```

A backup on a UNC path can be restored directly:

```powershell
.\Restore-UserProfile.ps1 `
    -BackupPath '\\FileServer\MigrationShare\PC01\UserProfile-jdoe-yyyyMMdd-HHmmss' `
    -DestinationProfilePath 'C:\Users\jdoe' `
    -ConfirmRestore
```

## Safety

`-ConfirmRestore` is mandatory. Verify the manifest, source backup, and destination path before using it. The script does not use `/MIR`, so files outside the backup are not deleted, but existing files with matching names can be overwritten.

The script validates `BackupManifest.json` and only supports schema version `1`.

## After restore

1. Sign in as the target user.
2. Confirm Documents, Desktop, Pictures, Downloads, and OneDrive data.
3. Start OneDrive and sign in again. Allow synchronization to finish.
4. Sign in to Office 365 applications again; cached tokens were intentionally excluded.
5. Start Outlook and allow the mailbox cache to rebuild. Reattach PST files if needed.
6. Recreate browser sign-ins, extensions, and passwords using the browser's supported sync or export/import process.
7. Confirm application licenses and other software-specific settings.

The restore script never recreates the old Windows profile registry hive or device-bound credential stores.
