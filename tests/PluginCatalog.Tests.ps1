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
 if($catalog.source -cne 'bundled' -or @($catalog.plugins).Count -ne 12){throw 'Offline catalog missing'}
 if((Get-AvailablePlugins -Search 'QoS' -Category 'network').plugins.id -notcontains 'tgf-network-pro'){throw 'QoS not discoverable'}
 if((Get-AvailablePlugins -Search '[*').totalCount -ne 0){throw 'Plugin search evaluated a wildcard'}
 if((Get-AvailablePlugins -Category 'input').totalCount -ne 1){throw 'Input filter failed'}
 $index=Get-Content (Join-Path $PSScriptRoot '..\src\data\plugins\index.json') -Raw -Encoding UTF8|ConvertFrom-Json
 if((@($index.plugins.id|Sort-Object) -join ',') -cne (@($catalog.plugins|Where-Object {$_.id -in @('tgf-gaming-check','tgf-network-check','tgf-streaming-check')}|ForEach-Object id|Sort-Object) -join ',')){throw 'Bundled index drift'}
 function Get-TGFPluginCatalogBytes {return ,[IO.File]::ReadAllBytes((Join-Path $PSScriptRoot '..\src\plugins\catalog-v1.json'))}
 $online=Get-AvailablePlugins -Online;if($online.source -cne 'github-verified' -or @($online.plugins).Count -ne 12){throw 'Verified online fixture failed'}
 function Get-TGFPluginCatalogBytes {return ,[Text.Encoding]::UTF8.GetBytes('tampered')}
 $fallback=Get-AvailablePlugins -Online;if($fallback.source -cne 'bundled-fallback' -or @($fallback.plugins).Count -ne 12){throw 'Tampered catalog did not fall back'}
 if((Install-TGFPlugin -PluginId 'unknown' -Online).Success){throw 'Unknown online code accepted'}
 function Get-TGFPluginDriveMetrics {return @{Root='C:\';Total=100GB;Free=25GB}}
 function Get-CimInstance {param($ClassName,$ErrorAction) @([pscustomobject]@{Name='Fixture Device';DriverVersion='1.2';Status='OK';CurrentHorizontalResolution=1920;CurrentVerticalResolution=1080;CurrentRefreshRate=60})}
 function Get-DnsClientServerAddress {param($ErrorAction) @([pscustomobject]@{InterfaceAlias='Fixture';AddressFamily=2;ServerAddresses=@('192.0.2.1')})}
 function Get-Process {param($Name,$ErrorAction) @([pscustomobject]@{ProcessName='obs64';Id=99})}
 function Get-WinEvent {param($FilterHashtable,$MaxEvents,$ErrorAction) @([pscustomobject]@{TimeCreated='fixture';ProviderName='Fixture';Id=42})}
 function Get-ItemProperty {param($LiteralPath,$Name,$ErrorAction) @{MouseSpeed='1';MouseSensitivity='10'}}
 function Get-PnpDevice {param([switch]$PresentOnly,$ErrorAction) @([pscustomobject]@{FriendlyName='Fixture RGB';Status='OK'})}
 function Get-NetAdapter {param($ErrorAction) @([pscustomobject]@{Name='Fixture Ethernet';Status='Up';LinkSpeed='1 Gbps'})}
 foreach($item in $catalog.plugins){
  $id=$item.id;$result=Install-TGFPlugin -PluginId $id
  if(-not $result.Success){throw "Install failed: $($result.Message)"}
  $dir=Join-Path $script:PluginConfig.InstalledPath $id
  if(-not (Test-TGFBundledPlugin $dir).Valid){throw 'Bundled verification failed'}
  if((Import-TGFPlugin -PluginId $id -ConfirmExecution).Success){throw 'Disabled plugin loaded'}
  if(-not (Set-TGFPluginState -PluginId $id -Enabled $true).Success){throw 'Enable failed'}
  if(-not (Import-TGFPlugin -PluginId $id -ConfirmExecution).Success){throw 'Data plugin failed to load'}
  $action=Invoke-TGFPluginAction -PluginId $id -Action show
  if(-not $action.Success -or -not $action.Message){throw 'Plugin action failed'}
  if($id -eq 'tgf-adapter-diagnostic' -and $action.Message -notmatch 'Fixture Ethernet.*Up.*1 Gbps'){throw 'Adapter diagnostic did not report fixture'}
  if($id -eq 'tgf-disk-diagnostic' -and $action.Message -notmatch '100 GiB.*25 GiB'){throw 'Disk diagnostic missing capacity'}
  if($id -notin @('tgf-disk-diagnostic','tgf-adapter-diagnostic')){
   $diag=Invoke-TGFPluginAction -PluginId $id -Action diagnose
   if(!$diag.Success -or $diag.Message -notmatch 'Fixture|fixture|OBS|MouseSpeed|GiB'){throw "Diagnostic failed: $id $($diag.Error)"}
  }
  if((Invoke-TGFPluginAction -PluginId $id -Action shell).Success){throw 'Unknown action accepted'}
  if(-not (Uninstall-TGFPlugin -PluginId $id).Success -or (Test-Path -LiteralPath $dir)){throw 'Uninstall failed'}
 }
 Add-Type -TypeDefinition 'public static class TgfLanguage { public static bool English = true; }'
 $id='tgf-network-pro';$null=Install-TGFPlugin -PluginId $id;$null=Set-TGFPluginState -PluginId $id -Enabled $true
 $english=Import-TGFPlugin -PluginId $id -ConfirmExecution
 if(@($english.Actions|Where-Object {$_.Id -ceq 'diagnose' -and $_.Name -ceq 'Read status'}).Count -ne 1){throw 'English diagnostic action missing'}
 $diagnosis=Invoke-TGFPluginAction -PluginId $id -Action diagnose
 if(!$diagnosis.Success -or $diagnosis.Message -notmatch 'Read-only status' -or $diagnosis.Message -notmatch '192.0.2.1'){throw 'English DNS diagnostic failed'}
 if((Invoke-TGFPluginAction -PluginId $id -Action diagnose -Parameters @{Command='evil'}).Success){throw 'Arbitrary parameter accepted'}
 if(!(Uninstall-TGFPlugin -PluginId $id).Success){throw 'English fixture cleanup failed'}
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
