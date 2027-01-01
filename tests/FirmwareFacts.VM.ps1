#Requires -Version 5.1
param([switch]$ConfirmDisposable,[ValidateSet('de','en')][string]$Language='de')
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
$root=Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Web.Extensions
$null=[Reflection.Assembly]::LoadFrom((Join-Path $root 'TGF5.exe'))
[TgfLanguage]::Override($Language)
[TgfLanguage]::Attach()
. (Join-Path $root 'src\gui\HardwareDoctorView.ps1')
$global:TgfHwApp=[Windows.Application]::new()
$global:TgfHwApp.ShutdownMode='OnExplicitShutdown'
$global:TgfHwTest=@{Error='';Count=0;End=(Get-Date).AddSeconds(130)}
$global:TgfHwTimer=[Windows.Threading.DispatcherTimer]::new()
$global:TgfHwTimer.Interval=[TimeSpan]::FromMilliseconds(320)
$global:TgfHwTimer.Add_Tick({
 $w=@($global:TgfHwApp.Windows|Where-Object {$_.FindName('Firmware')})[0]
 if(!$w){return}
 try{
    if((Get-Date) -gt $global:TgfHwTest.End){throw 'Firmware window timeout'}
    $grid=$w.FindName('Items')
    if(!$w.FindName('Refresh').IsEnabled -or !$grid.Items.Count){
        if($w.FindName('Status').Text -match 'nicht vollständig|could not|failed'){throw $w.FindName('Status').Text}
        return
    }
    if(!$w.FindName('Firmware').IsChecked -or $grid.Items.Count -ne 15 -or $grid.SelectedItem.Id -cne 'TGF-BIOS-006'){throw 'Firmware navigation failed'}
    if($grid.SelectedItem.Value -notin 'UEFI','BIOS'){throw ('Missing actual boot mode '+$grid.SelectedItem.Value)}
    $global:TgfHwTest.Mode=$grid.SelectedItem.Value
    if($grid.Items[0].Status -ne 'Info'){throw 'Missing SMBIOS in this VM'}
    foreach($row in @($grid.Items)){
        $grid.SelectedItem=$row
        if(!$row.Value -or !$row.Detail -or !$w.FindName('Details').Text.Contains($row.Value)){throw ('Missing detail for '+$row.Id)}
        if($row.Status -eq 'Info'){$global:TgfHwTest.Count++}
    }
    $global:TgfHwTest.Values=@($grid.Items|ForEach-Object {$_.Id.Substring(9)+'.'+$_.Status})
 }catch{$global:TgfHwTest.Error=$_.Exception.Message}
 $global:TgfHwTimer.Stop()
 $w.Close()
})
$global:TgfHwTimer.Start()
try{Show-TGFHardwareDoctor -FirmwareId TGF-BIOS-006}finally{$global:TgfHwTimer.Stop()}
if($global:TgfHwTest.Error -or !$global:TgfHwTest.Count){throw ("Could not inspect the firmware window "+$global:TgfHwTest.Error)}
"PASS $Language BIOS UI 15 rows, $($global:TgfHwTest.Count) with real observations, boot $($global:TgfHwTest.Mode) · $($global:TgfHwTest.Values -join ' ')"
