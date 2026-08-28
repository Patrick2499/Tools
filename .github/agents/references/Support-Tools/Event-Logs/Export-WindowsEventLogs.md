# Export-WindowsEventLogs.ps1

## Purpose

Collect event data from all event logs discoverable on the local workstation for the previous 30 days, export each log to an `.evtx` file, and create a CSV summary of Critical and Error events.

The summary groups events by log, severity, and provider. For example, it can show entries such as `System, Critical, Kernel, 12` and `System, Error, Outlook.exe, 10`, followed by a total for the log and a total for all logs.

## Usage

Run with the default 30-day window and output directory:

```powershell
.\Export-WindowsEventLogs.ps1
```

The default output location is:

```text
C:\LogExports\EventLogs-yyyyMMdd-HHmmss\
```

Specify a different number of days and a local output path:

```powershell
.\Export-WindowsEventLogs.ps1 -Days 30 -OutputPath 'D:\IncidentData'
```

Write the collection to a UNC path:

```powershell
.\Export-WindowsEventLogs.ps1 -OutputPath '\\FileServer\IncidentShare\PC01'
```

## Output

Each run creates a timestamped directory containing:

- One `.evtx` file for each discovered event log. File names include a numeric prefix and a sanitized log name.
- `ErrorSummary.csv`, containing `LogName`, `Level`, `ProviderName`, and `Count` columns.
- Per-log `Total` rows and one `ALL LOGS` total row for Critical and Error events.

The script also prints the export directory, discovered log count, successful and failed export counts, total Critical/Error count, and summary path.

## Prerequisites and notes

- Requires Windows PowerShell 5.1 and an administrator session. The script requests UAC elevation automatically when needed.
- The local Windows Event Log service and `wevtutil.exe` must be available.
- A UNC destination must be writable by the elevated account. Mapped drives may not be available after UAC elevation, so use the UNC path directly.
- The `.evtx` export includes events within the requested time window, including informational and warning events. The CSV counts only Critical and Error events.
- `-Days` accepts values from 1 through 3650.
- Logs that cannot be exported are reported as warnings; the script continues and records the failed export count.
- Large or busy logs can take time to export and may require substantial disk space.
