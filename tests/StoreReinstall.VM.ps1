#Requires -Version 5.1
param([switch]$ConfirmDisposable,[ValidateSet('de','en')][string]$Language='de')
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
$root=Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Web.Extensions
$null=[Reflection.Assembly]::LoadFrom((Join-Path $root 'TGF5.exe'))
[TgfLanguage]::Override($Language)
[TgfLanguage]::Attach()
. (Join-Path $root 'src\gui\WinUtilActionsView.ps1')
$global:TgfStoreApp=[Windows.Application]::new()
$global:TgfStoreApp.ShutdownMode='OnExplicitShutdown'
$global:TgfStoreCheck=@{phase='preview';error='';end=(Get-Date).AddSeconds(90)}
$global:TgfStoreClock=[Windows.Threading.DispatcherTimer]::new()
$global:TgfStoreClock.Interval=[TimeSpan]::FromMilliseconds(250)
$global:TgfStoreClock.Add_Tick({
 $w=@($global:TgfStoreApp.Windows|Where-Object {$_.FindName('StoreInstall')})[0]
 if(!$w){return}
 try{
  if((Get-Date) -gt $global:TgfStoreCheck.end){throw 'Store view timeout'}
  $button=$w.FindName('StoreInstall')
  $agree=$w.FindName('AcceptStoreSource')
  if($global:TgfStoreCheck.phase -eq 'preview'){
   if($button.IsEnabled -or $agree.IsChecked){throw 'Permission or action offered too early'}
   $global:TgfStoreCheck.phase='result'
   $w.FindName('Preview').RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
   return
  }
  if($w.FindName('Busy').IsVisible){return}
  if(!$button.IsEnabled -or $agree.IsChecked -or $w.FindName('Apply').IsEnabled -or $w.FindName('Undo').IsEnabled){throw ('Wrong recovery options '+$w.FindName('Result').Text)}
  if($Language -eq 'en' -and ([string]$button.Content -notlike 'Reinstall*' -or [string]$agree.Content.Text -notlike 'I accept*')){throw ("Translation missing "+[string]$button.Content+' '+[string]$agree.Content.Text)}
  $agree.IsChecked=$true
  $w.FindName('Option').SelectedIndex=1
  if($agree.IsChecked -or $button.IsEnabled){throw 'Consent was retained after changing scope'}
  $global:TgfStoreCheck.phase='done'
 }catch{$global:TgfStoreCheck.error=$_.Exception.Message}
 $global:TgfStoreClock.Stop();$w.Close()
})
$key=if(Get-AppxPackage -Name Microsoft.StartExperiencesApp -ErrorAction Stop){'WPFAppxMicrosoft_Copilot'}else{'WPFAppxMicrosoft_StartExperiencesApp'}
$global:TgfStoreClock.Start()
try{Show-TGFWinUtilActions -ActionKey $key -InitialOption 'Aktuelles Konto'}finally{$global:TgfStoreClock.Stop();$global:TgfStoreApp.Shutdown()}
if($global:TgfStoreCheck.error -or $global:TgfStoreCheck.phase -ne 'done'){throw ('Store review failed '+$global:TgfStoreCheck.error)}
"PASS $Language Store reinstall gated by preview, source terms off and reset, no installation."
