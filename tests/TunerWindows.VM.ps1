#Requires -Version 5.1
param([switch]$ConfirmDisposable,[ValidateSet('de','en')][string]$Language='de')
$ErrorActionPreference='Stop'
if(-not $ConfirmDisposable -or $env:COMPUTERNAME -ne 'TGF5-LAB' -or $env:USERNAME -ne 'TGFTest'){throw 'Disposable TGF VM required'}
$baseDir=Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Web.Extensions
$null=[Reflection.Assembly]::LoadFrom((Join-Path $baseDir 'TGF5.exe'))
[TgfLanguage]::Override($Language)
$click=[Windows.Controls.Button]::ClickEvent
function Invoke-Control($Button){
    if(-not $Button.IsEnabled){throw "Disabled: $($Button.Name)"}
    $Button.RaiseEvent([Windows.RoutedEventArgs]::new($click))
}
function Get-TestWindow {
    foreach($source in [Windows.PresentationSource]::CurrentSources){
        if($source.RootVisual -is [Windows.Window] -and $source.RootVisual.IsVisible){return $source.RootVisual}
    }
}
foreach($toolId in 'Configurator','Power','Experiment','Startup','FileSurvey'){
    $watch=@{Phase=0;Done=$false;Message='';Time=[Diagnostics.Stopwatch]::StartNew()}
    $checkTimer=[Windows.Threading.DispatcherTimer]::new()
    $checkTimer.Interval=[TimeSpan]::FromMilliseconds(350)
    $checkTimer.Add_Tick({
        $screen=Get-TestWindow
        if(!$screen){return}
        try{
            if($watch.Time.Elapsed.TotalSeconds -gt 75){throw 'Window timeout'}
            $status=$screen.FindName('Status').Text
            switch($toolId){
             'Configurator' {
                $windowList=$screen.FindName('Catalog')
                if(!$windowList.Items.Count){
                    if($screen.FindName('Busy').Visibility -eq 'Collapsed'){throw "No catalog: $status"}
                    return
                }
                $picker=$screen.FindName('Section')
                $windows=$screen.FindName('Platform')
                $windows.SelectedIndex=2
                $windowList.SelectedItem=@($windowList.Items|Where-Object Id -eq 'EasyArchive')[0]
                $expected=if($Language -eq 'en'){'Archives and media'}else{'Archiv und Medien'}
                if($screen.FindName('Title').Text -cne $expected){throw "Editor locale $($screen.FindName('Title').Text)"}
                Invoke-Control $screen.FindName('ToggleAll')
                Invoke-Control $screen.FindName('Select')
                if(!$screen.FindName('Save').IsEnabled){throw "Home blocked: $status"}
                Invoke-Control $screen.FindName('Text')
                Invoke-Control $screen.FindName('ToText')
                $jsonBox=$screen.FindName('Json')
                $archived=$jsonBox.Text
                $data=$archived|ConvertFrom-Json
                if($data.format -ne 'tgf-setup-v1' -or $data.tweaks.Count -ne 4){throw 'Invalid native JSON'}
                $jsonBox.Text=$archived.Replace('TGF-52-TYPES','unknown')
                Invoke-Control $screen.FindName('FromText')
                if($screen.FindName('Transfer').Visibility -ne 'Visible'){throw 'Invalid import accepted'}
                $jsonBox.Text=$archived
                Invoke-Control $screen.FindName('FromText')
                if($windowList.Items.Count -ne 4){throw 'Failed JSON roundtrip'}
                $picker.SelectedIndex=1
                $camera=@($windowList.Items|Where-Object Id -eq 'TGF-50-APP-CAMERA')[0]
                if($camera.Allowed){throw 'Home edition accepted'}
                $windows.SelectedIndex=3
                if(!$camera.Allowed){throw 'Pro edition refused'}
                $windowList.SelectedItem=$camera
                Invoke-Control $screen.FindName('Select')
                $windows.SelectedIndex=2
                if($screen.FindName('Save').IsEnabled){throw 'Incompatible selection retained for export'}
                Invoke-Control $screen.FindName('Select')
                if(!$screen.FindName('Save').IsEnabled){throw 'Could not resolve version conflict'}
                Invoke-Control $screen.FindName('Clear')
                if($screen.FindName('Save').IsEnabled){throw 'Empty plan accepted'}
             }
             'Power' {
                if(!$watch.Phase){
                    $screen.FindName('Minutes').Text='1'
                    Invoke-Control $screen.FindName('Hold')
                    $watch.Phase=1;return
                }
                if($watch.Time.Elapsed.TotalSeconds -lt 3){return}
                if(!$screen.FindName('Release').IsEnabled){throw "Request failed $($screen.FindName('Message').Text)"}
                Invoke-Control $screen.FindName('Release')
                if(!$screen.FindName('Hold').IsEnabled){throw 'UI request not released'}
             }
             'Experiment' {
                $picker=$screen.FindName('Setting')
                if($picker.Items.Count -ne 10 -or !$screen.FindName('Begin').IsEnabled){throw "Trial unavailable $($screen.FindName('Note').Text)"}
                $picker.SelectedIndex=6
                if($screen.FindName('Begin').IsEnabled){throw 'No-op trial enabled'}
                $picker.SelectedIndex=2
                $screen.FindName('Power').SelectedIndex=1
                if($screen.FindName('Begin').IsEnabled -or !$screen.FindName('Apply').IsEnabled){throw 'Inactive power source accepted'}
                $picker.SelectedIndex=7
                if(!$screen.FindName('Begin').IsEnabled){throw 'Single value trial lost'}
             }
             'Startup' {
                if(!$screen.FindName('Metrics').Text){throw "Empty startup report $status"}
                $screen.FindName('SampleCount').SelectedIndex=0
                $screen.FindName('Filter').SelectedIndex=1
                if(!$screen.FindName('Trend').Text){throw 'Missing startup result'}
             }
             'FileSurvey' {
                if(!$watch.Phase){
                    $screen.FindName('Folder').Text=Join-Path $baseDir 'src\profiles'
                    Invoke-Control $screen.FindName('Scan')
                    $watch.Phase=1;return
                }
                if($screen.FindName('Cancel').IsEnabled){return}
                if($screen.FindName('Largest').Items.Count -ne 42 -or !$screen.FindName('Save').IsEnabled){throw "Wrong file total $status"}
             }
            }
            $watch.Done=$true
        }catch{$watch.Message=$_.Exception.Message+' '+$_.ScriptStackTrace}
        $checkTimer.Stop()
        $screen.Close()
    })
    $checkTimer.Start()
    try{& (Join-Path $baseDir 'src\gui\OpenModule.ps1') -Tool $toolId}finally{$checkTimer.Stop()}
    if(!$watch.Done){throw "$toolId $($watch.Message)"}
    "OK $toolId"
}
"PASS $Language native UI editor, plan guard, power session, trial selectors, startup filters and file scan"
