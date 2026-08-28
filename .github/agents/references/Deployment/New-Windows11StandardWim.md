# New-Windows11StandardWim.ps1

Stages the Standard Build installer into a Windows 11 WIM and runs it through `SetupComplete.cmd` during deployment. This is a first-boot deployment inside the WIM; WinGet and Office installers are not injected offline by DISM.

The payload folder must contain `Install-StandardBuildApplications.ps1`, `StandardBuildApplications.json`, and an `Office` folder containing the Office Deployment Tool files and `configuration.xml`.

Review the WIM index and payload before committing. The default run mounts and discards changes. Add `-Commit` only after review.

```powershell
.\New-Windows11StandardWim.ps1 `
    -WimPath C:\Build\install.wim `
    -Index 1 `
    -PayloadPath C:\Build\StandardBuildPayload `
    -MountPath C:\WimMount\StandardBuild `
    -Commit
```

Run as Administrator with DISM available. Keep the WIM and Office payload in protected storage, and test the resulting image in a VM before production deployment.