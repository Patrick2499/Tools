# Ensure-RunningAsAdministrator.ps1

## Purpose

Use this reference at the beginning of a Windows PowerShell 5.1 script that requires administrator privileges. If the script is not already elevated, it requests UAC approval, starts a new elevated PowerShell process, passes the original arguments, and exits the unelevated process.

The elevated process continues with the script code that follows this reference block.

## Usage

Copy the contents of `Ensure-RunningAsAdministrator.ps1` to the start of the script that needs elevation. Keep it before any operation that requires administrator privileges.

Run the target script normally:

```powershell
.\Manage-LocalComputer.ps1 -ComputerName PC01
```

Windows displays a UAC prompt when elevation is required. If the user cancels the prompt, the original process exits and the script returns exit code `1`.

## Notes

- Requires Windows PowerShell 5.1 or later.
- The elevated process runs under the same Windows account that approved the UAC prompt.
- The original non-elevated process exits automatically after launching the elevated process.
- The reference uses `-ExecutionPolicy Bypass` for the relaunched process. Use the organization-approved execution policy for production scripts if that policy does not permit this behavior.
- This reference elevates a local process. Use `Invoke-RemoteScriptWithCredential.ps1` when the work must run on another computer under supplied credentials.
