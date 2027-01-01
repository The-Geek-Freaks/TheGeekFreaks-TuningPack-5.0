#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$path=Join-Path $root 'src\gui\NetworkProPlugin.ps1'
$script:calls=@()
function Invoke-TGFQoSPlugin {
 param($Mode,$AppPath,$Dscp,$Stamp,[switch]$Confirmed,$Language)
 $script:calls+=@("$Mode|$AppPath|$Dscp|$Language")
 return [pscustomobject]@{Success=$true;Message='fixture';Stamp='mockstamp';HasBackup=($AppPath -like '*deleted.exe');OriginalDscp=$(if($AppPath -like '*deleted.exe'){46}else{$null})}
}
$source=Get-Content -LiteralPath $path -Raw -Encoding UTF8
$needle=' if($SelfTest){try{'
$insert=@'
 if($SelfTest){
  $u.Path.Text='C:\Mock\game.exe'
  $u.Preview.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent))
  if(!$u.Apply.IsEnabled -or $u.Undo.IsEnabled -or $state.Stamp -cne 'mockstamp'){throw 'Apply preview failed'}
  $u.Path.Text='C:\Mock\deleted.exe'
  if($u.Apply.IsEnabled -or $state.Stamp){throw 'Changed path retained preview'}
  $u.Preview.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent))
  if(!$u.Undo.IsEnabled -or $u.Apply.IsEnabled -or $u.Output.Text -notmatch '46'){throw 'Undo receipt preview failed'}
  $u.Profile.SelectedIndex=4;$u.Custom.Text='64'
  $count=$script:calls.Count
  $u.Preview.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent))
  if($script:calls.Count -ne $count -or $u.Undo.IsEnabled){throw 'Invalid custom DSCP accepted'}
  $u.Custom.Text='12'
  $u.Preview.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent))
  if($state.Dscp -ne 12 -or !$u.Undo.IsEnabled){throw 'Custom DSCP failed'}
  $w.Close();return @{Success=$true}
 }
'@
if(!$source.Contains($needle)){throw 'SelfTest injection point missing'}
$source=$source.Replace($needle,$insert+[Environment]::NewLine+$needle)
. ([scriptblock]::Create($source))
foreach($language in 'de','en'){
 $result=Show-TGFNetworkProPlugin -Language $language -SelfTest
 if(!$result.Success){throw "SelfTest failed: $language"}
}
if(@($script:calls|Where-Object {$_ -notlike 'Preview|*'}).Count){throw 'Unexpected mutation'}
'PASS WPF de/en, preview, deleted path, saved DSCP, input invalidation and custom bounds; mock only'
