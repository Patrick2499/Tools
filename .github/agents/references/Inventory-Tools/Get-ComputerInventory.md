# Get-ComputerInventory.ps1

## Purpose

Collect a read-only configuration snapshot from one or more Windows computers through CIM and write the results to a timestamped JSON file. This is the first-stage data format for a later central SQL Express importer.

The collector records system identity, operating system, BIOS, processors, physical memory, fixed logical disks, enabled network adapters, collection status, and collection errors.

## Usage

Collect the local computer using the default output directory:

```powershell
.\Get-ComputerInventory.ps1
```

The default output directory is:

```text
C:\InventoryExports
```

Collect several computers and save the JSON to a UNC share:

```powershell
.\Get-ComputerInventory.ps1 `
    -ComputerName 'PC01', 'PC02', 'SERVER01' `
    -OutputPath '\\FileServer\InventoryShare\Snapshots'
```

For remote computers, the script prompts once for credentials unless `-Credential` is supplied:

```powershell
$credential = Get-Credential
.\Get-ComputerInventory.ps1 `
    -ComputerName 'PC01', 'PC02' `
    -Credential $credential
```

Adjust the CIM operation timeout when remote systems are slow to answer:

```powershell
.\Get-ComputerInventory.ps1 `
    -ComputerName 'SERVER01' `
    -OperationTimeoutSec 60
```

## JSON output

Each run creates a file similar to:

```text
C:\InventoryExports\ComputerInventory-yyyyMMdd-HHmmss.json
```

The top-level document contains:

- `SchemaVersion`: JSON contract version for future importers.
- `CollectorVersion`: version of this collector.
- `CollectedBy`: account that started collection.
- `CollectedUtc`: UTC timestamp for the run.
- `Snapshots`: one record per requested computer.

Each snapshot includes `ComputerSystem`, `OperatingSystem`, `BIOS`, `Processors`, `MemoryModules`, `LogicalDisks`, and `NetworkAdapters`. `CollectionStatus` is `Succeeded` or `Failed`; failures are recorded in `Errors` for that computer.

## Prerequisites and notes

- Requires Windows PowerShell 5.1 and the CIM cmdlets.
- The local computer is queried without prompting for credentials.
- Remote collection requires CIM remoting access, firewall and WinRM configuration, and an account authorized to query the target.
- Use a direct UNC path for central storage. Mapped drives may not be visible in every administrative context.
- The collector does not change the target computers and does not collect installed software yet.
- Do not pass passwords on the command line. Use `Get-Credential` or an approved credential-management mechanism.
- Keep the JSON files protected because inventory can contain hostnames, serial numbers, IP addresses, and domain information.
- `-OperationTimeoutSec` accepts values from 1 through 100 seconds.
