#Requires -Version 5.1
$ErrorActionPreference='Stop'
$oldLocal=$env:LOCALAPPDATA
$fixture=Join-Path ([IO.Path]::GetTempPath()) ('tgf-plugin-test-'+[guid]::NewGuid().ToString('N'))
try{
 $env:LOCALAPPDATA=$fixture
 . (Join-Path $PSScriptRoot '..\src\plugins\PluginManager.ps1')
 function Invoke-WebRequest {throw 'Network not allowed in offline test'}
 function Get-TGFPluginStoreAPI {throw 'Network not allowed in offline test'}
 $catalog=Get-AvailablePlugins
 if($catalog.source -cne 'bundled' -or @($catalog.plugins).Count -ne 3){throw 'Offline catalog missing'}
 $index=Get-Content (Join-Path $PSScriptRoot '..\src\data\plugins\index.json') -Raw -Encoding UTF8|ConvertFrom-Json
 if((@($index.plugins.id|Sort-Object) -join ',') -cne (@($catalog.plugins.id|Sort-Object) -join ',')){throw 'Bundled index drift'}
 foreach($item in $catalog.plugins){
  $id=$item.id;$result=Install-TGFPlugin -PluginId $id
  if(-not $result.Success){throw "Install failed: $($result.Message)"}
  $dir=Join-Path $script:PluginConfig.InstalledPath $id
  if(-not (Test-TGFBundledPlugin $dir).Valid){throw 'Bundled verification failed'}
  if((Import-TGFPlugin -PluginId $id -ConfirmExecution).Success){throw 'Disabled plugin loaded'}
  if(-not (Set-TGFPluginState -PluginId $id -Enabled $true).Success){throw 'Enable failed'}
  if(-not (Import-TGFPlugin -PluginId $id -ConfirmExecution).Success){throw 'Data plugin failed to load'}
  $action=Invoke-TGFPluginAction -PluginId $id -Action show
  if(-not $action.Success -or -not $action.Message){throw 'Checklist failed'}
  if((Invoke-TGFPluginAction -PluginId $id -Action shell).Success){throw 'Unknown action accepted'}
  if(-not (Uninstall-TGFPlugin -PluginId $id).Success -or (Test-Path -LiteralPath $dir)){throw 'Uninstall failed'}
 }
 $id='tgf-gaming-check';$null=Install-TGFPlugin -PluginId $id;$dir=Join-Path $script:PluginConfig.InstalledPath $id
 $null=Set-TGFPluginState -PluginId $id -Enabled $true;$null=Import-TGFPlugin -PluginId $id -ConfirmExecution
 [IO.File]::WriteAllText((Join-Path $dir 'main.ps1'),'throw "must not execute"')
 if((Test-TGFBundledPlugin $dir).Valid -or (Set-TGFPluginState -PluginId $id -Enabled $true).Success -or (Import-TGFPlugin -PluginId $id -ConfirmExecution).Success -or (Invoke-TGFPluginAction -PluginId $id -Action show).Success -or (Uninstall-TGFPlugin -PluginId $id).Success){throw 'Tampered data accepted or removed'}
 $tokens=$null;$errors=$null;$gui=Join-Path $PSScriptRoot '..\src\gui\MainWindow.ps1'
 $null=[Management.Automation.Language.Parser]::ParseFile($gui,[ref]$tokens,[ref]$errors);if($errors.Count){throw 'GUI parser errors'}
 $text=[IO.File]::ReadAllText((Resolve-Path $gui));if($text -match '\$docContent\s*\|\s*Set-Content'){throw 'Guide is overwritten'}
 'PASS offline catalog, all installs and actions, tamper rejection, uninstall, GUI parser and guide preservation'
}finally{
 $env:LOCALAPPDATA=$oldLocal
 if((Split-Path -Parent $fixture) -eq [IO.Path]::GetTempPath().TrimEnd('\') -and (Split-Path -Leaf $fixture) -match '^tgf-plugin-test-[0-9a-f]{32}$' -and (Test-Path -LiteralPath $fixture)){Remove-Item -LiteralPath $fixture -Recurse -Force}
}
