# Review-WindowsEventNoise.ps1

## Purpose

Reviews the local **System** and **Application** logs for recurring Warning,
Error, and Critical event signatures (log, provider, event ID, and level).
It writes a CSV and a plain-text review plan.

This is intentionally read-only. It never clears or deletes events, disables a
channel/provider, changes retention, edits the registry, or applies a generic
suppression rule. “Noise reduction” is therefore a controlled review workflow,
not blind suppression. Remediation belongs in the provider's supported
configuration or monitoring platform after approval.

## Usage

```powershell
.\Review-WindowsEventNoise.ps1
.\Review-WindowsEventNoise.ps1 -Days 30 -MinimumOccurrences 10 -Top 25
.\Review-WindowsEventNoise.ps1 -LogName System -OutputPath C:\SupportReports
```

The default scope is exactly the local `System` and `Application` logs for the
previous 14 days. It does not search additional logs unless explicitly named.
The default output is `C:\SupportReports`; no administrator elevation is
required for normal local read access.

## Safety and follow-up

Review the report's event IDs and provider details before any action. Confirm
the event represents harmless repetition, check provider documentation, and
make a backed-up configuration/change-control record. Prefer provider-specific
filters or alert tuning over disabling a Windows event channel. Preserve the
original event-log configuration and validate after a small pilot.

Reports can contain hostnames, provider names, event IDs, and operational
metadata. Store them appropriately.
