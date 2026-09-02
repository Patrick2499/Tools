# Clean-VM

Reviews only explicitly cataloged VMware guest event signatures in the local
**System** and **Application** logs. It is report-only by default and never
clears events or applies generic registry “fixes”.

```powershell
.\Clean-VM.ps1
.\Clean-VM.ps1 -Days 30 -IssueId VMWARE-DISPLAY-4101
.\Clean-VM.ps1 -Apply -IssueId VMWARE-DISPLAY-4101 -Confirm
```

`-Apply` is restricted to an elevated session and requires confirmation
(`SupportsShouldProcess`). Before each approved registry key is changed, the
whole key is exported with `reg.exe` to a timestamped backup directory under
`C:\SupportReports`. The catalog is the allow-list: no registry path, value, or
reference can be supplied on the command line.

The current catalog contains Display Event 4101 (TDR diagnostic `TdrDelay=10`)
and Storport Event 129 (investigation only). References and rationale are in
[VMwareCleanupCatalog.json](../../../../../config/VMwareCleanupCatalog.json).
The TDR setting is documented by Microsoft but is not asserted to repair VMware
or display-driver faults. Test, reboot if required by the provider, and restore
the exported `.reg` file under change control if the result is unacceptable.
