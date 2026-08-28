# Unattended VM Installation Notes

Use VMware templates or `autounattend.xml` for repeatable Windows installation settings such as:

- Product edition and locale.
- Disk layout.
- Local administrator creation.
- Computer-name placeholder or per-VM naming.
- VMware Tools installation.
- Initial network configuration.

Keep domain promotion, domain joining, and SQL installation in the post-install PowerShell scripts:

- `Setup-LabDomainController.ps1`
- `Setup-LabWorkstation.ps1`
- `Setup-LabSqlExpress.ps1`

Do not place reusable domain administrator, DSRM, SQL, or service-account passwords in `autounattend.xml`. XML answer files can expose credentials in deployment media, logs, or configuration history. Prompt for secure credentials or retrieve them from an approved secret-management system instead.
