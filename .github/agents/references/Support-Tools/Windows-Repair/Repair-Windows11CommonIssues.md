# Repair-Windows11CommonIssues.ps1

## Purpose

Run a standard first-response workflow for Windows 11 systems that are crashing, reporting system-file corruption, or showing possible driver problems. The script must be run as an administrator and creates a timestamped transcript and problem-device report.

It performs read-only triage and conservative repairs. It does not automatically install, remove, or roll back drivers.

## Usage

Run the default workflow:

```powershell
.\Repair-Windows11CommonIssues.ps1
```

The default output directory is `C:\WindowsRepairLogs`.

Write results somewhere else, including a UNC path:

```powershell
.\Repair-Windows11CommonIssues.ps1 `
    -OutputPath '\\FileServer\SupportShare\PC01'
```

Include a device rescan:

```powershell
.\Repair-Windows11CommonIssues.ps1 -ScanDevices
```

Schedule offline repair of the system drive for the next restart:

```powershell
.\Repair-Windows11CommonIssues.ps1 -ScheduleDiskRepair
```

Restart automatically after the selected operations complete:

```powershell
.\Repair-Windows11CommonIssues.ps1 `
    -ScheduleDiskRepair `
    -RestartWhenComplete
```

Only use `-RestartWhenComplete` when the user and maintenance window explicitly permit a forced restart.

## Automated workflow

The script:

1. Collects recent Critical and Error counts from the System and Application logs.
2. Runs `DISM /Online /Cleanup-Image /CheckHealth`.
3. Runs `DISM /Online /Cleanup-Image /ScanHealth`.
4. Runs `DISM /Online /Cleanup-Image /RestoreHealth`.
5. Runs `sfc /scannow`.
6. Runs an online `chkdsk` scan of the system drive.
7. Optionally schedules an offline `chkdsk /f` repair.
8. Optionally runs `pnputil /scan-devices`.
9. Saves currently present non-OK Plug and Play devices.

## Output

Each run creates:

- `WindowsRepair-yyyyMMdd-HHmmss.log`: transcript of the run and command output.
- `ProblemDevices-yyyyMMdd-HHmmss.txt`: devices whose current status is not `OK`.

The final result includes native command exit codes. A non-zero code should be investigated in the transcript rather than treated as proof of a particular failure.

## Top ten recommendations

1. **Protect data first.** Confirm backups or capture an image before disk repairs, driver changes, or System Restore.
2. **Capture evidence.** Review the Reliability Monitor, Event Viewer, recent minidumps, and the script's event summary before changing the machine.
3. **Install or roll back known-good drivers.** Use the hardware vendor, Windows Update, or Device Manager. For a crash that began immediately after a driver update, roll back that specific driver.
4. **Repair the component store.** Run DISM `CheckHealth`, `ScanHealth`, and `RestoreHealth` in that order when corruption is suspected.
5. **Repair protected system files.** Run `sfc /scannow` after DISM completes.
6. **Check the file system.** Start with `chkdsk /scan`; schedule `/f` only when a restart and offline repair are approved. Use `/r` only for a justified disk or bad-sector investigation because it can take a long time.
7. **Test memory.** Run Windows Memory Diagnostic or a vendor-approved memory test when crashes are random, hardware-related, or show memory/stop-code symptoms.
8. **Use Safe Mode or a clean boot.** Determine whether a third-party driver, service, or startup application causes the failure.
9. **Use System Restore or recovery media.** Roll back to a known-good restore point, uninstall a recent update, or use Windows recovery options when normal repairs do not resolve the issue.
10. **Check hardware health and replace failing components.** Review SMART/storage diagnostics, temperatures, firmware, power, and vendor hardware tests before repeatedly repairing the OS.

## Safety and scope

- `DISM /RestoreHealth` may use Windows Update as a repair source unless an alternate source or policy is configured.
- `chkdsk /f` can require a restart and locks or repairs the volume offline.
- Driver installation and rollback are deliberately manual because the correct package depends on the exact hardware, OS build, and crash evidence.
- The script does not run `chkdsk /r` automatically.
- The script does not run memory diagnostics automatically.
- Do not use `-RestartWhenComplete` on servers or unattended systems without an approved maintenance window.

## Microsoft references

- [Repair a Windows Image with DISM](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/repair-a-windows-image?view=windows-11)
- [chkdsk command reference](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/chkdsk)
- [Windows driver troubleshooting](https://support.microsoft.com/en-us/windows/update-drivers-manually-in-windows-ec62f46c-ff14-c91d-eead-d7126dc1f7b6)
