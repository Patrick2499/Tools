# Backup-UserProfile.ps1

## Purpose

Back up a Windows user profile for migration to a new PC while retaining normal user data and OneDrive files, and excluding rebuildable caches and device-bound authentication material.

Run this from an elevated PowerShell 5.1 window. The script uses Robocopy, creates a timestamped backup folder, and writes `BackupManifest.json` and `Robocopy.log` beside the copied profile data.

## Usage

Back up a profile to a local disk:

```powershell
.\Backup-UserProfile.ps1 `
    -SourceProfilePath 'C:\Users\jdoe' `
    -DestinationPath 'D:\ProfileBackups'
```

Back up to a UNC share:

```powershell
.\Backup-UserProfile.ps1 `
    -SourceProfilePath 'C:\Users\jdoe' `
    -DestinationPath '\\FileServer\MigrationShare\PC01'
```

The destination receives a folder similar to:

```text
D:\ProfileBackups\UserProfile-jdoe-yyyyMMdd-HHmmss\
```

## Included data

Normal profile data is copied, including Documents, Desktop, Pictures, Downloads, and application settings. PST files in the profile are retained.

## Excluded data

The backup excludes:

- Browser caches for Chrome, Edge, and Firefox.
- Windows and user temporary/cache directories.
- OneDrive and OneDrive for Business folders.
- Dropbox folders and local sync caches.
- Google Drive folders and local sync caches.
- Office cache directories.
- Outlook `.ost` files, which are synchronized caches and should be rebuilt.
- Microsoft Office, Entra ID, OneAuth, TokenBroker, Credential Manager, and DPAPI directories.
- `NTUSER.DAT` and `UsrClass.dat` registry hives and their logs.

These exclusions prevent stale Office 365 and Windows credentials from being copied to the new computer. The user must sign in again to Office 365 on the destination PC. Cloud files are intentionally left for OneDrive, OneDrive for Business, Dropbox, or Google Drive to synchronize after the user signs in on the destination PC.

## Important notes

- Close the user's applications, browsers, Outlook, and OneDrive before starting for the cleanest backup.
- Cloud content is not copied by this tool, including files that are physically available offline. Use each provider's supported sign-in and synchronization process on the destination PC.
- The script does not modify the source profile.
- Robocopy exit codes below `8` indicate completion or completion with conditions; review `Robocopy.log` for skipped or locked files.
- Protect the backup because it may contain personal and business data.
- Do not back up or restore the profile while the user is actively changing files.
