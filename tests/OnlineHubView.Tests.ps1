#Requires -Version 5.1
# Actual GUI + HubWorkflow with in-memory fixtures. No external traffic or writes.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot;$gui=Join-Path $root 'src\gui'
$source=Get-Content (Join-Path $gui 'OnlineHubView.ps1') -Raw -Encoding UTF8
$source=$source.Replace('$PSScriptRoot',("'"+$gui+"'"))
$line=". (Join-Path "+[char]36+"base 'HubWorkflow.ps1')"
$fixtures=@'
function Get-TGFTweakCatalog {
 $x=[pscustomobject]@{Id='TGF-FPS-001';NameDE='Spielmodus';Quality=@{Blocked=$false};Risk='Safe'}
 $x|Add-Member ScriptMethod IsApplicable {return $true};return $x
}
function Get-TGFSystemCompatibility {return @{Success=$true}}
function Test-TGFTweakCompatibility {param($TweakId,$CompatibilityResult) return @{Safe=$true}}
function Get-TGFAppliedTweaks {return @()}
function Get-TGFHubBuild {return '26100'}
function Get-TGFHubMeasurement {
 param($Kind)
 if($Kind -eq 'dns'){return @{Score=15;Provider='TestDNS';Runs=10;WindowsBuild='26100';CpuClass='';GpuClass='';Ids=@();When='test'}}
 return @{Score=700;Provider='';Runs=3;WindowsBuild='26100';CpuClass='AMD';GpuClass='NVIDIA';Ids=@('TGF-FPS-001');When='test'}
}
function Read-TGFHubFile {param($Path,$Max) return [pscustomobject]@{formatVersion=2;name='Test';tweaks=@('TGF-FPS-001')}}
function Save-TGFHubProfile {param($Profile,$Path) if($Path -cne 'C:\Mock\profile.json' -or $Profile.formatVersion -ne 2 -or $Profile.tweaks.Count -ne 1 -or $Profile.tweaks[0] -cne 'TGF-FPS-001'){throw 'Ungültiges Profil'}}
function Open-TGFHubProfile {param($Profile) if($Profile.tweaks.Count -ne 1){throw 'Ungültiges Profil'}}
function Save-TGFOnlineToken {param($Id,$Token,$Payload) if($Id -cne (Get-TGFOnlineSha256Hex ('tgf5-id:'+(Get-TGFOnlineSha256Hex $Token))).Substring(0,32)){throw 'Ungültige Test-ID'}}
function Get-TGFOnlineOwnEntries {[pscustomobject]@{id=('a'*32);kind='dns';alias='Mock'}}
function Read-TGFOnlineToken {param($Id) return @{id=$Id;kind='dns';alias='Mock';token=('b'*64)}}
function Get-TGFOnlineTokenPath {param($Id) return 'C:\Mock\token.dat'}
function Remove-Item {param($LiteralPath,$ErrorAction) if($LiteralPath -cne 'C:\Mock\token.dat'){throw 'Unerwarteter Pfad'}}
function Invoke-TGFOnlineTransport {
 param($Method,$Path,$Body)
 if($Method -eq 'POST' -and $Path -eq '/share'){return [pscustomobject]@{ok=$true;id=(Get-TGFOnlineSha256Hex ('tgf5-id:'+$Body.deleteHash)).Substring(0,32)}}
 if($Method -eq 'POST' -and $Path -eq '/remove'){return [pscustomobject]@{ok=$true}}
 if($Path -like '/boards/profile*' -and [bool][AppDomain]::CurrentDomain.GetData('TGF.Test.SimulateOffline')){throw (Get-TGFOnlineFailure ([Net.WebException]::new('timeout',[Net.WebExceptionStatus]::Timeout)))}
 if($Method -ne 'GET' -or $Path -notmatch '^/boards/(system|cpu|dns|profile)\?period=(week|month|all)&limit=100$'){throw 'Unerwartete Netzwerkanfrage im Test'}
 $kind=$Matches[1];$shared=($kind -in 'cpu','profile')
 $row=[pscustomobject][ordered]@{
  id=('c'*32);kind=$kind;alias='Mock';date='2026-12-28T10:00:00Z';rank=switch($kind){'cpu'{2} 'dns'{3} default{1}}
  score=switch($kind){'dns'{20} 'profile'{0} 'system'{2100} default{700}}
  profileName=if($shared){'Muster'}else{''};profileShared=$shared
  tweakIds=@(if($shared){'TGF-FPS-001'})
  cpuClass=if($shared){'AMD'}else{''};gpuClass=if($shared){'NVIDIA'}else{''}
  windowsBuild='26100';runs=if($shared){3}else{10};provider=if($shared){''}else{'TestDNS'}
 }
 return [pscustomobject]@{ok=$true;rows=@($row)}
}
'@
if(!$source.Contains($line)){throw 'HubWorkflow-Ladestelle fehlt.'}
$source=$source.Replace($line,$line+[Environment]::NewLine+$fixtures)
$source=$source.Replace('function Show-TGFHubConsent {','function Original-TGFHubConsent {')
$fakeConsent=@'
function Show-TGFHubConsent {
 param($Owner,$Title,$Message,$AcceptText)
 $global:hubConsentMessage=$Message
 return $true
}
'@
$injection=@'
 $w.Width=780;$w.Height=540;$w.Opacity=0;$w.ShowActivated=$false;$w.ShowInTaskbar=$false
 $global:hubTest='';$global:hubConsentMessage=''
 $test=[Windows.Threading.DispatcherTimer]::new();$test.Interval=[timespan]::FromMilliseconds(100)
 $check=@{Step=0;Count=0}
 $test.Add_Tick({
  $check.Count++
  try{
   if($check.Count -gt 300){throw "Zeitlimit Schritt $($check.Step): $($u.Status.Text) / $($u.Result.Text)"}
   $click=[Windows.Controls.Primitives.ButtonBase]::ClickEvent
   if($check.Step -eq 0){
    if($s.Worker -or $s.Rows.Count -or $u.Submit.IsEnabled){throw 'Automatischer Abruf'}
    $u.Cpu.RaiseEvent([Windows.RoutedEventArgs]::new($click));$u.Period.SelectedIndex=0
    $u.Load.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=1;return
   }
   if($check.Step -eq 1 -and !$s.Worker){
    if($u.Rows.Items.Count -ne 1 -or $u.Rows.Items[0].ScoreText -notmatch 'CPU-Pkt'){throw "CPU-Wertung $($u.Status.Text): $($u.Result.Text)"}
    if($u.Rows.Items[0].MedalText -cne 'Silber' -or $u.Rows.Items[0].MedalColor -cne '#D7DFEA' -or $u.Rows.Items[0].MedalVisibility -cne 'Visible'){throw 'CPU Silber fehlt'}
    $u.Rows.UpdateLayout();$container=$u.Rows.ItemContainerGenerator.ContainerFromIndex(0)
    $findText={param($node,$target) if($node -is [Windows.Controls.TextBlock] -and $node.Text -ceq $target){return $node};for($i=0;$i -lt [Windows.Media.VisualTreeHelper]::GetChildrenCount($node);$i++){ $found=& $findText ([Windows.Media.VisualTreeHelper]::GetChild($node,$i)) $target;if($found){return $found} }}
    $visual=& $findText $container 'Silber';if(!$visual -or $visual.Visibility -ne 'Visible' -or $visual.Foreground.ToString() -cne '#FFD7DFEA'){throw 'Silber ist im WPF-Element nicht sichtbar'}
    $u.Rows.SelectedIndex=0
    if(!$u.ProfileReview.IsEnabled -or $u.Open.IsEnabled){throw 'Freigabe/Vorschau-Sperre'}
    $u.ProfileReview.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=2;return
   }
   if($check.Step -eq 2 -and !$s.Worker){
    if(!$s.Ticket -or !$u.Open.IsEnabled -or $u.Result.Text -notmatch 'TGF-FPS-001'){throw "Profilvergleich: $($u.Status.Text) / $($u.Result.Text)"}
    & $s.Run 'Save' 'C:\Mock\profile.json';$check.Step=3;return
   }
   if($check.Step -eq 3 -and !$s.Worker){
    if($u.Result.Text -notmatch 'lokal gespeichert'){throw "ID-Profil: $($u.Result.Text)"}
    $u.Dns.RaiseEvent([Windows.RoutedEventArgs]::new($click));$u.Load.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=4;return
   }
   if($check.Step -eq 4 -and !$s.Worker){
    if($u.Rows.Items.Count -ne 1 -or $u.Rows.Items[0].ScoreText -notmatch 'ms' -or $u.ListTitle.Text -notmatch 'kleiner ist besser'){throw "DNS-Anzeige: $($u.Status.Text) / $($u.Result.Text)"}
    if($u.Rows.Items[0].MedalText -cne 'Bronze' -or $u.Rows.Items[0].MedalColor -cne '#E6A875'){throw 'DNS Bronze fehlt'}
    $u.Rows.SelectedIndex=0
    if($u.ProfileReview.Visibility -ne 'Collapsed' -or $u.Detail.Text -notmatch 'langsameren Servers'){throw 'DNS-Profil oder p95'}
    $u.Compare.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=5;return
   }
   if($check.Step -eq 5 -and !$s.Worker){
    if($u.Result.Text -notmatch 'p95, weniger ist besser' -or $u.Open.IsEnabled){throw "DNS-Vergleich $($u.Result.Text)"}
    $u.Profiles.RaiseEvent([Windows.RoutedEventArgs]::new($click));$u.Alias.Text='MockUser';$u.ProfileName.Text='Test';$s.Path='C:\Mock\profile.json'
    if($u.ShareProfile.IsChecked){throw 'Profilfreigabe vorher an'}
    $u.Share.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=6;return
   }
   if($check.Step -eq 6 -and !$s.Worker){
    if(!$s.ShareTicket -or !$u.Submit.IsEnabled -or $u.Result.Text -notmatch 'TGF-FPS-001'){throw "Profil-Payload: $($u.Status.Text) / $($u.Result.Text)"}
    $u.Submit.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=7;return
   }
   if($check.Step -eq 7 -and !$s.Worker){
    if($u.Result.Text -notmatch 'veröffentlicht' -or $global:hubConsentMessage -notmatch 'TGF-FPS-001'){throw "Freigabe: $($u.Result.Text)"}
    $u.Own.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=8;return
   }
   if($check.Step -eq 8 -and !$s.Worker){
    if($u.Rows.Items.Count -ne 1){throw 'Eigene Liste leer'}
    if($u.Rows.Items[0].MedalVisibility -cne 'Collapsed'){throw 'Eigener Eintrag erhielt eine Medaille'}
    $u.Rows.SelectedIndex=0;if(!$u.Remove.IsEnabled){throw 'Löschen gesperrt'}
    $u.Remove.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=9;return
   }
   if($check.Step -eq 9 -and !$s.Worker){
    if($u.Result.Text -notmatch 'gelöscht' -or $global:hubConsentMessage -notmatch 'dns'){throw "Eigene Löschung: $($u.Result.Text)"}
    $u.System.RaiseEvent([Windows.RoutedEventArgs]::new($click));$u.Period.SelectedIndex=1
    $u.Load.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=10;return
   }
   if($check.Step -eq 10 -and !$s.Worker){
    if($u.Rows.Items.Count -ne 1 -or $u.Rows.Items[0].ScoreText -notmatch 'Pkt' -or $u.Rows.Items[0].ScoreText -match 'CPU'){throw 'System-Punkte fehlerhaft'}
    if($u.Rows.Items[0].MedalText -cne 'Gold' -or $u.Rows.Items[0].MedalColor -cne '#FFD369'){throw 'System Gold fehlt'}
    $u.Profiles.RaiseEvent([Windows.RoutedEventArgs]::new($click));$u.Load.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=11;return
   }
   if($check.Step -eq 11 -and !$s.Worker){
    if($u.Rows.Items.Count -ne 1 -or $u.Rows.Items[0].ScoreText -or $u.Rows.Items[0].Heading -notmatch 'Muster' -or $u.Rows.Items[0].HardwareText -notmatch 'Mock'){throw 'Profilname, Alias oder Punkteanzeige fehlerhaft'}
    if($u.Rows.Items[0].MedalVisibility -cne 'Collapsed' -or $u.Rows.Items[0].Heading -match '^#'){throw 'Profil erhielt eine Platzierung'}
    $u.Rows.SelectedIndex=0;if(!$u.ProfileReview.IsEnabled){throw 'Freies Profil nicht prüfbar'}
    $u.ProfileReview.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=12;return
   }
   if($check.Step -eq 12 -and !$s.Worker){
    if(!$u.Open.IsEnabled -or $u.Result.Text -notmatch 'TGF-FPS-001'){throw 'Profilprüfung fehlgeschlagen'}
    [AppDomain]::CurrentDomain.SetData('TGF.Test.SimulateOffline',$true)
    $u.Load.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=13;return
   }
   if($check.Step -eq 13 -and !$s.Worker){
    [AppDomain]::CurrentDomain.SetData('TGF.Test.SimulateOffline',$false)
    if(!$s.Stale -or $u.Rows.Items.Count -ne 1 -or $u.Count.Text -notmatch 'Offline' -or $u.Result.Text -notmatch 'nicht erreichbar'){throw "Stale list mislabeled: $($u.Result.Text)"}
    $u.Rows.SelectedIndex=0
    if($u.Compare.IsEnabled -or $u.Open.IsEnabled -or $u.ProfileReview.IsEnabled -or $u.Save.IsEnabled){throw 'Stale list permitted profile import'}
    $u.Load.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=14;return
   }
   if($check.Step -eq 14 -and !$s.Worker){
    if($s.Stale -or $u.Rows.Items.Count -ne 1 -or $u.Count.Text -match 'Offline'){throw 'Refreshing did not clear the stale flag'}
    $s.Path='C:\Mock\profile.json';& $s.SetButtons
    if(!$u.Local.IsEnabled){throw 'Local review unavailable'}
    $u.Local.RaiseEvent([Windows.RoutedEventArgs]::new($click));$check.Step=15;return
   }
   if($check.Step -eq 15 -and !$s.Worker){
    if(!$s.Row.LocalFile -or !$u.Open.IsEnabled -or !$u.Save.IsEnabled -or $u.Submit.IsEnabled -or $u.Result.Text -notmatch 'Nur lokal geprüft'){throw "Offline review failed: $($u.Result.Text)"}
    $u.Period.SelectedIndex=0
    if($s.Row -or $s.Ticket -or $s.LoadedAt -or $s.Rows.Count){throw 'State leaked across periods'}
    $global:hubTest='PASS actual HubWorkflow, mock transport, all 4 lists, profiles, publication, removal, stale list and local review'
    $test.Stop();$w.Close()
   }
  }catch{$global:hubTest='FAIL '+$_.Exception.Message;$test.Stop();if(!$s.Worker){$w.Close()}}
 }.GetNewClosure());$test.Start()
'@
$source=$source.Replace(' $null=$w.ShowDialog()', $injection+[Environment]::NewLine+' $null=$w.ShowDialog()')
. ([scriptblock]::Create($fakeConsent+[Environment]::NewLine+$source))
foreach($kind in @('system','cpu','dns')) {
 foreach($rank in @(0,4,-1,1.5,'1.0','invalid',$null)) {if((Get-TGFHubRankBadge -Kind $kind -Rank $rank -Score 100 -Own $false).Visibility -ne 'Collapsed'){throw "Ungültiger Rang $rank"}}
 if((Get-TGFHubRankBadge -Kind $kind -Rank 1 -Score $null -Own $false).Visibility -ne 'Collapsed'){throw 'Wertung fehlt'}
 if((Get-TGFHubRankBadge -Kind $kind -Rank 1 -Score 100 -Own $true).Visibility -ne 'Collapsed'){throw 'Eigene Medaille'}
}
if((Get-TGFHubRankBadge -Kind 'profile' -Rank 1 -Score 100 -Own $false).Visibility -ne 'Collapsed'){throw 'Profilmedaille'}
Show-TGFOnlineHub
if($global:hubTest -notlike 'PASS*'){throw $global:hubTest}
$global:hubTest