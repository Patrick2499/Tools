# Test-DnsConfiguration.ps1

Checks the domain, domain controller, LDAP SRV, and Kerberos SRV records needed by `BCS.local`.

```powershell
.\Test-DnsConfiguration.ps1 `
    -DomainName 'BCS.local' `
    -DomainController 'DC1.BCS.local' `
    -OutputPath '\\FileServer\Support\DNS'
```

Writes a timestamped JSON report and is read-only. Ensure clients use the domain controller's DNS service.