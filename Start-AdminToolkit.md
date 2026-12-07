# Start-AdminToolkit.ps1

## Purpose

Provide one discoverable entry point for the reviewed local administration tools. The launcher does not download or execute remote code. Each selected tool keeps its own parameters, elevation behavior, confirmations, and safety controls.

## List tools

```powershell
.\Start-AdminToolkit.ps1 -List
```

Running without a tool name also lists the available tools.

## Launch a tool

Pass the selected tool's arguments through `-Arguments`:

```powershell
.\Start-AdminToolkit.ps1 `
    -ToolName NetworkDiagnostics `
    -Arguments '-ComputerName', 'PC1', 'PC2'
```

```powershell
.\Start-AdminToolkit.ps1 `
    -ToolName ApplicationMaintenance `
    -Arguments '-InstallEssential'
```

```powershell
.\Start-AdminToolkit.ps1 `
    -ToolName WorkstationOptimization `
    -Arguments '-Apply', '-ConfigureBrowsers', '-ApplyCorporateProfile'
```

Review the selected tool's Markdown guide before passing mutating switches such as `-Apply`, `-Repair`, `-UpgradeAll`, or `-ConfirmRestore`.

VMware test VM event review and catalog-approved registry diagnostics:

```powershell
.\Start-AdminToolkit.ps1 -ToolName VMwareCleanup -Arguments '-Days', '14'
.\Start-AdminToolkit.ps1 -ToolName VMwareCleanup -Arguments '-Apply', '-IssueId', 'VMWARE-DISPLAY-4101', '-Confirm'
```

The canonical tool name is `Clean-VM`; `VMwareCleanup` remains an alias:

```powershell
.\Start-AdminToolkit.ps1 -ToolName Clean-VM -Arguments '-Days', '14'
.\Start-AdminToolkit.ps1 -ToolName Clean-VM -Arguments '-Apply', '-IssueId', 'VMWARE-DISPLAY-4101', '-Confirm'
```

## Notes

- The launcher uses repository-relative paths and requires the repository layout to remain intact.
- Child scripts perform administrator elevation when required.
- Each launched tool writes a completion event (ID 2499) to the Windows Application log using the `AdminToolkit` source. If the source is not registered, run the launcher elevated once to create it. The account running the launcher must also have permission to write to the Application log.
- This is a local reviewed launcher, not a replacement for change control or testing in the `BCS.local` lab.
