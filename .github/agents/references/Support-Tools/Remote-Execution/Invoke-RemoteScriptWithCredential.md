# Invoke-RemoteScriptWithCredential.ps1

## Purpose

Prompt for credentials and run a PowerShell script on a remote Windows computer under the supplied account. The password is collected by the standard PowerShell credential prompt and is not placed on the command line.

## Prerequisites

- Windows PowerShell 5.1.
- PowerShell remoting enabled and reachable on the target computer.
- The supplied account has permission to connect to the target computer and run the requested script.
- The local script path exists and is accessible to the launching user.

## Usage

Run the reference from the local computer:

```powershell
.\Invoke-RemoteScriptWithCredential.ps1 `
    -ComputerName SERVER01 `
    -ScriptPath .\Manage-RemoteComputer.ps1
```

The script prompts for the account to use on `SERVER01`, then transfers and runs the target script through PowerShell remoting.

Pass arguments to the remote script with `-ArgumentList`:

```powershell
.\Invoke-RemoteScriptWithCredential.ps1 `
    -ComputerName SERVER01 `
    -ScriptPath .\Manage-RemoteComputer.ps1 `
    -ArgumentList 'PC01', 'Disabled'
```

The target script must define parameters that match the supplied argument order.

## Notes

- `-ComputerName` can be a host name or fully qualified domain name.
- `-ScriptPath` is resolved on the local computer before remoting begins.
- The remote script runs as the supplied credential, not necessarily as the account currently running the local PowerShell window.
- This helper does not create a persistent remote session.
- For domain accounts, use a format such as `CONTOSO\AdminUser` or `AdminUser@contoso.com` in the credential prompt.
- The helper returns exit code `1` when remote execution fails.
