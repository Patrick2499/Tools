#requires -Version 5.1
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$base = $PSScriptRoot
$files = @('Start-USB.cmd','Toolkit-GUI.ps1','USB-START-HERE.txt','README.md','Start-AdminToolkit.ps1','Start-AdminToolkit.md')
$files += Get-ChildItem -LiteralPath "$base\.github\agents\references" -Recurse -File |
    Where-Object Extension -In '.ps1','.md' | ForEach-Object { $_.FullName.Substring($base.Length+1) }
$files += Get-ChildItem -LiteralPath "$base\config" -Filter *.json -File | ForEach-Object { "config\$($_.Name)" }
$zip = Join-Path $base 'AdminToolkit-USB.zip'
$temp = "$zip.$([guid]::NewGuid()).tmp"
$archive = [IO.Compression.ZipFile]::Open($temp,'Create')
try {
    foreach ($relative in $files) {
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,(Join-Path $base $relative),$relative.Replace('\','/'))
    }
} finally { $archive.Dispose() }
Move-Item -LiteralPath $temp -Destination $zip -Force
Get-Item -LiteralPath $zip
