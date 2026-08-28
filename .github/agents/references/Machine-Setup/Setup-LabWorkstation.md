# Setup-LabWorkstation.ps1

## Purpose

Rename a fresh Windows 11 Pro VM and join it to the `BCS.local` test domain. Use it separately for `PC1` and `PC2`.

## Usage

Run locally as an administrator on the first workstation:

```powershell
.\Setup-LabWorkstation.ps1 -ComputerName PC1
```

Run on the second workstation:

```powershell
.\Setup-LabWorkstation.ps1 -ComputerName PC2
```

The script prompts for an account permitted to join computers to the domain. To provide a credential explicitly:

```powershell
$credential = Get-Credential
.\Setup-LabWorkstation.ps1 -ComputerName PC1 -DomainCredential $credential
```

## Notes

- Default domain: `BCS.local`.
- Default domain controller: `DC1.BCS.local`.
- If the VM has another name, the script renames it and exits. Restart the VM and run the script again.
- The computer must use `DC1` for DNS and be able to resolve `BCS.local` before domain joining.
- The join restarts the workstation automatically.
- An optional distinguished name can be supplied with `-OUPath`.
- Passwords are collected securely and are not written to disk.
