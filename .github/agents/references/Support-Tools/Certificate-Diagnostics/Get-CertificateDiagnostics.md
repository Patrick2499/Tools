# Get-CertificateDiagnostics.ps1

Lists LocalMachine certificates that are expired or will expire within the selected window.

```powershell
.\Get-CertificateDiagnostics.ps1 -ExpiringWithinDays 60
```

Writes a timestamped CSV containing store, subject, issuer, thumbprint, validity, and private-key presence. Private keys are never exported.