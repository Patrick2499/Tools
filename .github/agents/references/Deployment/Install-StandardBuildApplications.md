# Install-StandardBuildApplications.ps1

Installs the Standard Build profile silently on an online Windows 11 installation.

The profile installs Google Chrome, Adobe Acrobat Reader, and 7-Zip through WinGet. Office 365 Business is installed through Microsoft's Office Deployment Tool (ODT).

Chrome's built-in PDF viewer remains enabled. McAfee is explicitly excluded from the profile; this script does not remove software already installed by an OEM image.

## Prerequisites

Run Windows PowerShell 5.1 as Administrator. Ensure `winget.exe` is available. Download the Office Deployment Tool from Microsoft and place its `setup.exe` and a licensed `configuration.xml` in a folder.

Example:

```powershell
.\Install-StandardBuildApplications.ps1 -OfficeSourcePath C:\Build\Office
```

The ODT configuration controls Office licensing, excluded apps, update channel, and source files. Do not place product keys or credentials in this repository.