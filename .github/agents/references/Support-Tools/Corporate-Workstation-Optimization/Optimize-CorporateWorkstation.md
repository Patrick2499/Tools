# Optimize-CorporateWorkstation.ps1

## Purpose

Audit and selectively optimize a Windows 11 corporate workstation without disabling services required for location, time synchronization, DNS, domain authentication, networking, or WinRM.

The tool is audit-only by default. It checks startup entries, protected service state, and browser profile presence. Changes require `-Apply`.

## Audit first

```powershell
.\Optimize-CorporateWorkstation.ps1 -OutputPath '\\FileServer\Support\Optimization\PC1'
```

The report contains startup inventory, protected service inventory, browser inventory, a manifest, and a changes file.

## Apply controlled changes

Remove detected Edge automatic startup entries and apply Chromium efficiency policies:

```powershell
.\Optimize-CorporateWorkstation.ps1 `
    -Apply `
    -ConfigureBrowsers `
    -OutputPath '\\FileServer\Support\Optimization\PC1'
```

Apply the lab corporate profile, which disables Fax and Xbox services when present while preserving Defender, Teams, OneDrive, domain, time, location, DNS, network, and WinRM services:

```powershell
.\Optimize-CorporateWorkstation.ps1 `
    -Apply `
    -ApplyCorporateProfile
```

Use `-WhatIf` to preview changes:

```powershell
.\Optimize-CorporateWorkstation.ps1 `
    -Apply `
    -ConfigureBrowsers `
    -WhatIf
```

## Changes made by apply mode

- Removes only current-user Edge auto-launch entries that match known Edge automatic-start patterns.
- Chrome: enables High Efficiency Mode and disables background mode through current-user policy values.
- Edge: disables Startup Boost and background mode, and enables Sleeping Tabs with a five-minute timeout.
- Brave: enables High Efficiency Mode and disables background mode.
- Firefox: is inventoried but not changed because it has no directly equivalent generic Memory Saver policy that is safe to impose across profiles.
- Fax and Xbox services: disabled only when `-ApplyCorporateProfile` is supplied and the services exist.
- Exports the current-user startup registry key before changes when possible.

## Services intentionally preserved

The tool does not disable services. It records the state of services needed for:

- Location: `lfsvc`
- Time: `W32Time`
- DNS: `Dnscache`
- Domain authentication: `Netlogon`
- Network identification: `NlaSvc`
- Remote management: `WinRM`

The corporate profile also preserves Microsoft Defender Antivirus, Microsoft Teams, and OneDrive. Teams remains available and its startup/sign-in behavior is not removed; reducing Teams memory use is primarily an application-policy and workload decision, not a safe service-disable operation.

## Notes and limitations

- Close browsers before applying browser policy changes; restart them afterward for policies to take effect.
- Browser policies may be visible as organization-managed settings and can be overridden by domain Group Policy.
- Startup applications can be managed by multiple mechanisms. This tool targets Edge auto-start entries and reports the rest for review; it does not indiscriminately disable applications.
- Windows boot time depends on drivers, services, storage, updates, and hardware. No script can guarantee a fixed boot-time improvement.
- Test in the `BCS.local` lab before wider deployment.
- Do not assume that disabling optional services creates a large memory gain; trigger-start services often consume no memory until used.
- Review the registry backup and report before reversing or extending any changes.
