# Get-LocalAdministratorAudit.ps1

Audits members of the local Administrators group on one or more computers.

```powershell
.\Get-LocalAdministratorAudit.ps1 `
    -ComputerName PC1, PC2, SQL1 `
    -OutputPath '\\FileServer\Support\AdminAudits'
```

Writes a timestamped CSV. Remote CIM access and local administrator permissions are required. This tool does not change group membership.