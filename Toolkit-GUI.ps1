#requires -Version 5.1
param([switch]$TestForms)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework,System.Windows.Forms
$root = Join-Path $PSScriptRoot '.github\agents\references'
$catalog = @{}
foreach ($file in Get-ChildItem -LiteralPath $root -Recurse -Filter *.ps1) {
    if ($file.BaseName -in 'Toolkit-Logging','Ensure-RunningAsAdministrator') { continue }
    $catalog.Add($file.BaseName,$file)
}
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrator')
[xml]$layout = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Title="Windows administration toolkit" Width="1020" Height="720" MinWidth="760" MinHeight="490" WindowStartupLocation="CenterScreen" FontSize="14" Background="#F2F5F9">
<Window.Resources>
 <Style TargetType="Button"><Setter Property="Padding" Value="14,6"/><Setter Property="Margin" Value="6,0,0,0"/><Setter Property="Cursor" Value="Hand"/></Style>
 <Style TargetType="TextBox"><Setter Property="Padding" Value="5"/></Style>
</Window.Resources>
<Grid>
 <Grid.ColumnDefinitions><ColumnDefinition Width="320"/><ColumnDefinition/></Grid.ColumnDefinitions>
 <DockPanel Background="#15324B">
  <TextBlock DockPanel.Dock="Top" Text="ADMIN TOOLKIT" Foreground="#80E1CA" FontWeight="Bold" Margin="16,20,0,8"/>
  <TextBlock DockPanel.Dock="Top" Text="Search tools and categories" Foreground="White" Margin="16,0,0,0"/>
  <TextBox DockPanel.Dock="Top" Name="Search" Margin="12,4,12,12" ToolTip="Filter by tool name or category"/>
  <TextBlock DockPanel.Dock="Bottom" Name="Status" Foreground="White" Margin="16,12"/>
  <ListBox Name="Tools" Background="#15324B" Foreground="White" BorderThickness="0" Padding="8" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
   <ListBox.ItemContainerStyle><Style TargetType="ListBoxItem"><Setter Property="Padding" Value="6,7"/></Style></ListBox.ItemContainerStyle>
  </ListBox>
 </DockPanel>
 <DockPanel Grid.Column="1" Margin="22">
  <StackPanel DockPanel.Dock="Top">
   <TextBlock Name="TitleText" FontSize="21" FontWeight="SemiBold" Foreground="#15324B" TextWrapping="Wrap"/>
   <TextBlock Text="* Required    /    Leave optional fields blank for script defaults" Margin="0,8,0,12" Foreground="#425974" TextWrapping="Wrap"/>
  </StackPanel>
  <StackPanel DockPanel.Dock="Bottom" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,14,0,0">
   <Button Name="Reset" Content="Reset"/>
   <Button Name="Run" Content="Review and run..." Background="#086657" Foreground="White"/>
  </StackPanel>
  <TabControl>
   <TabItem Header=" Parameters " Name="Options"><ScrollViewer VerticalScrollBarVisibility="Auto" Name="Scroll"><StackPanel Name="Fields" Margin="16,4,16,20"/></ScrollViewer></TabItem>
   <TabItem Header=" Tool guide "><TextBox Name="Guide" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" BorderThickness="0" Padding="14"/></TabItem>
  </TabControl>
 </DockPanel>
</Grid>
</Window>
"@
$window = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($layout))
foreach ($id in 'Search','Tools','Status','TitleText','Reset','Run','Options','Scroll','Fields','Guide') {
    Set-Variable -Name $id -Value $window.FindName($id)
}
$mode = if ($admin) {'Administrator'} else {'Standard session'}
$Search.Text = ""
function Add-FieldLabel($text) {
    $label = New-Object Windows.Controls.TextBlock
    $label.Text = $text
    $label.TextWrapping = 'Wrap'
    $label.Margin = '0,12,0,4'
    $label.Foreground = '#254564'
    [void]$Fields.Children.Add($label)
}
function Select-ToolkitPath {
    $box = $this.Tag
    $filter = switch ($box.Tag) {
        InstallerPath {'Installer|*.exe;*.msi'}
        ScriptPath {'PowerShell|*.ps1'}
        WimPath {'Windows image|*.wim'}
        {$_ -in 'ManifestPath','CatalogPath'} {'Configuration|*.json'}
    }
    if ($filter) {
        $dialog = New-Object Microsoft.Win32.OpenFileDialog
        $dialog.Filter = "$filter|All files|*.*"
        if ($dialog.ShowDialog($window)) { $box.Text = $dialog.FileName }
    } else {
        $dialog = New-Object Windows.Forms.FolderBrowserDialog
        try {
            $dialog.Description = $box.Tag
            if ($box.Text) { $dialog.SelectedPath = $box.Text }
            if ($dialog.ShowDialog() -eq 'OK') { $box.Text = $dialog.SelectedPath }
        } finally { $dialog.Dispose() }
    }
}
function Show-ToolFields {
    $Fields.Children.Clear()
    $Scroll.ScrollToTop()
    $Options.IsSelected = $true
    $script:inputs = [ordered]@{}
    $name = $Tools.SelectedItem
    $Run.IsEnabled = $Reset.IsEnabled = ($null -ne $name)
    $Guide.Text = ''
    $TitleText.Text = 'No matching tools'
    if (!$name) { return }
    $script:filePath = $catalog[$name].FullName
    $Guide.Text = Get-Content -LiteralPath ([IO.Path]::ChangeExtension($filePath,'md')) -Raw
    $Guide.ScrollToHome()
    $TitleText.Text = $name
    $ast = [Management.Automation.Language.Parser]::ParseFile($filePath,[ref]$null,[ref]$null)
    $params = @($ast.ParamBlock.Parameters)
    $script:needsAdmin = $ast.Extent.Text -match "RunAs"
    if ($needsAdmin -and !$admin) { Add-FieldLabel "Right-click Start-USB.cmd and choose Run as administrator for this tool." }
    foreach ($p in $params) {
        $key = $p.Name.VariablePath.UserPath
        $type = $p.StaticType
        $required = [bool]($p.Attributes.Extent.Text -match 'Mandatory')
        $caption = $key
        if ($required) { $caption += ' *' }
        $hint = $p.DefaultValue.Extent.Text -replace '\s+',' '
        if ($hint -like '(Join-Path*') { $hint = 'bundled config file' }
        if ($hint) { $caption += "    Default $hint" }
        if ($type.IsArray) { $caption += '    (comma separated)' }
        if ($key -eq 'ArgumentList') { $caption = 'ArgumentList    (one per line, no passwords)' }
        if ($key -eq 'OUPath') { $caption += '    e.g. OU=PCs,DC=BCS,DC=local' }
        if ($key -eq 'SqlSysAdminAccount') { $caption += '    DOMAIN\user' }
        if ($key -eq 'OfficeSourcePath') { $caption += '    Required with bundled manifest' }
        $range = $p.Attributes | Where-Object TypeName -Match 'ValidateRange'
        if ($range) { $caption += "    $($range.Extent.Text)" }
        if ($type -in [switch],[pscredential],[securestring]) {
            $control = New-Object Windows.Controls.CheckBox
            if ($type -ne [switch]) { $caption = "Prompt for $key at run time" }
            $control.Content = $caption
            $control.Margin = '0,16,0,4'
            [void]$Fields.Children.Add($control)
        } else {
            Add-FieldLabel $caption
            $row = New-Object Windows.Controls.DockPanel
            $control = New-Object Windows.Controls.TextBox
            if ($key -eq 'ArgumentList') { $control.AcceptsReturn = $true; $control.MinLines = 3 }
            if ($key -like '*Path' -and $key -ne 'OUPath') {
                $control.Tag = $key
                $button = New-Object Windows.Controls.Button
                $button.Tag = $control
                $button.Content = 'Browse...'
                $button.Add_Click(${function:Select-ToolkitPath})
                [Windows.Controls.DockPanel]::SetDock($button,'Right')
                [void]$row.Children.Add($button)
            }
            [void]$row.Children.Add($control)
            [void]$Fields.Children.Add($row)
        }
        $inputs[$key] = @{Control=$control; Type=$type; Required=$required; Range=$range}
    }
}
function Read-ToolFields {
    $values = @{}
    foreach ($key in $inputs.Keys) {
        $item = $inputs[$key]
        if ($item.Control -is [Windows.Controls.CheckBox]) {
            if ($item.Control.IsChecked) { $values[$key] = $true }
            elseif ($item.Required) { throw "Check $key to proceed." }
            continue
        }
        $value = $item.Control.Text.Trim()
        if (!$value) {
            if ($item.Required) { throw "$key is required." }
            continue
        }
        if ($item.Type.IsArray) {
            $separator = if ($key -eq 'ArgumentList') {'\r?\n'} else {'\s*,\s*'}
            $value = $value -split $separator
            if ($value -contains '') { throw "Empty entry in $key." }
        }
        try { $value = $value -as $item.Type } catch { throw "Invalid $key." }
        if ($null -eq $value) { throw "Invalid $key. Expected $($item.Type.Name)." }
        if ($item.Range) {
            $limits = $item.Range.Arguments.Value
            if ($value -lt $limits[0] -or $value -gt $limits[1]) { throw "$key must be between $($limits -join ' and ')." }
        }
        if ($key -eq 'LogName' -and ($value | Where-Object {$_ -notin 'System','Application'})) { throw 'Choose System, Application or both.' }
        $values[$key] = $value
    }
    if ($inputs.Contains('OfficeSourcePath') -and !$values.ManifestPath -and !$values.OfficeSourcePath) {
        $manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'config\StandardBuildApplications.json') -Raw | ConvertFrom-Json
        if ($manifest.Office.Enabled -and !$manifest.Office.SourcePath) { throw 'Enter the Office source folder.' }
    }
    return $values
}
function Update-ToolList {
    $Tools.Items.Clear()
    foreach ($entry in $catalog.Keys | Sort-Object) {
        if ($catalog[$entry].FullName.Substring($root.Length).IndexOf($Search.Text,[StringComparison]::OrdinalIgnoreCase) -ge 0) {
            [void]$Tools.Items.Add($entry)
        }
    }
    $Status.Text = "$mode   /   $($Tools.Items.Count) tools"
    if ($Tools.Items.Count) { $Tools.SelectedIndex = 0 }
}
$Tools.Add_SelectionChanged({ Show-ToolFields })
$Search.Add_TextChanged({ Update-ToolList })
$Reset.Add_Click({ Show-ToolFields })
$Run.Add_Click({
    try {
        if ($needsAdmin -and !$admin) { throw "Restart Start-USB.cmd as administrator to preserve all options." }
        $script:chosen = Read-ToolFields
        $summary = foreach ($key in $chosen.Keys | Sort-Object) {
            "$key = $($chosen[$key] -join ', ')"
        }
        $message = "Run $($Tools.SelectedItem) on/from $env:COMPUTERNAME as $env:USERNAME?`n`n$($summary -join "`n")`n`nOther settings use script defaults. Review the guide first. Some tools change settings, overwrite data or restart Windows."
        if ([Windows.MessageBox]::Show($window,$message,'Confirm execution','YesNo','Warning','No') -eq 'Yes') { $window.Hide() }
    } catch { [void][Windows.MessageBox]::Show($window,$_.Exception.Message,'Check parameters') }
})
Update-ToolList
if ($TestForms) {
    foreach ($entry in $catalog.Keys) {
        $Tools.SelectedItem = $entry
        if (!$Guide.Text -or !$inputs.Count -or $TitleText.Text -ne $entry) { throw $entry }
        foreach ($key in $inputs.Keys) {
            $field = $inputs[$key]
            if ($field.Required) {
                if ($field.Type -eq [switch]) { $field.Control.IsChecked = $true }
                else { $field.Control.Text = 'test' }
            }
        }
        if ($inputs.Contains('OfficeSourcePath')) { $inputs.OfficeSourcePath.Control.Text = 'test' }
        if ($inputs.Contains('Port')) { $inputs.Port.Control.Text = '80, 443' }
        $sample = Read-ToolFields
        if ($inputs.Contains('Port') -and $sample.Port[1] -ne 443) { throw 'Array conversion failed' }
    }
    "Validated $($catalog.Count) forms and guides"
    return
}
$script:closed = $false
$window.Add_Closed({ $script:closed = $true })
while (!$closed) {
    [void]$window.ShowDialog()
    if ($closed) { break }
    try {
        foreach ($key in @($chosen.Keys)) {
            if ($inputs[$key].Type -eq [pscredential]) {
                $chosen[$key] = Get-Credential -Message "Enter $key for $($Tools.SelectedItem)"
                if (!$chosen[$key]) { throw 'Cancelled.' }
            } elseif ($inputs[$key].Type -eq [securestring]) {
                $chosen[$key] = Read-Host $key -AsSecureString
                if (!$chosen[$key].Length) { throw 'Empty password.' }
            }
        }
        Write-Host "Running $filePath" -ForegroundColor Cyan
        & { $ErrorActionPreference = 'Continue'; & $filePath @chosen } | Out-Host
    } catch { Write-Host $_ -ForegroundColor Red }
    finally { $chosen.Clear() }
    [void](Read-Host 'Review output above. Press Enter to return to the menu')
}

