#Requires -Version 5.1
param([switch]$ConfirmDisposable,[ValidateSet('de','en')][string]$Language='de')
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
$root=Split-Path -Parent $PSScriptRoot
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Web.Extensions
$null=[Reflection.Assembly]::LoadFrom((Join-Path $root 'TGF5.exe'))
[TgfLanguage]::Override($Language)
[TgfLanguage]::Attach()
$global:TgfWorkflowApp=[Windows.Application]::new()
$global:TgfWorkflowApp.ShutdownMode='OnExplicitShutdown'
$global:TgfWorkflowTest=@{phase='add';parent=$null;error='';end=(Get-Date).AddSeconds(72)}
$global:TgfWorkflowClock=[Windows.Threading.DispatcherTimer]::new()
$global:TgfWorkflowClock.Interval=[TimeSpan]::FromMilliseconds(300)
function global:Click-TestButton($window,$name){
 $b=$window.FindName($name);if(!$b -or !$b.IsEnabled){throw "Missing or disabled $name."}
 $b.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
}
$global:TgfWorkflowClock.Add_Tick({
 try{
  if((Get-Date) -gt $global:TgfWorkflowTest.end){throw ('Timeout '+$global:TgfWorkflowTest.phase+' '+$global:TgfWorkflowTest.parent.FindName('Feedback').Text)}
  if(!$global:TgfWorkflowTest.parent){$global:TgfWorkflowTest.parent=@($global:TgfWorkflowApp.Windows|Where-Object {$_.FindName('Available')})[0]}
  $w=$global:TgfWorkflowTest.parent;if(!$w){return}
  switch($global:TgfWorkflowTest.phase){
   'add' {
    $a=$w.FindName('Available')
    $a.SelectedItem=@($a.Items|Where-Object Key -CEQ 'WPFToggleShowExt')[0]
    Click-TestButton $w 'Add'
    if($w.FindName('Steps').Items.Count -ne 1){throw 'Action not added.'}
    $global:TgfWorkflowTest.phase='item'
    $global:TgfWorkflowNested=[Windows.Threading.DispatcherTimer]::new()
    $global:TgfWorkflowNested.Interval=[TimeSpan]::FromMilliseconds(400)
    $global:TgfWorkflowNested.Add_Tick({
     try{
      $dialog=@($global:TgfWorkflowApp.Windows|Where-Object {$_.FindName('Choices')})[0]
      if((Get-Date) -gt $global:TgfWorkflowTest.end){throw 'Nested dialog did not finish.'}
      if(!$dialog){return}
      if($global:TgfWorkflowTest.phase -eq 'item'){
       if($dialog.FindName('Choices').SelectedItem.Key -cne 'WPFToggleShowExt'){throw 'Wrong target.'}
       if($dialog.FindName('Apply').IsEnabled){throw 'Missing consent.'}
       $dialog.FindName('Option').SelectedIndex=1
       $global:TgfWorkflowTest.phase='preview'
       Click-TestButton $dialog 'Preview'
      }elseif($global:TgfWorkflowTest.phase -eq 'preview' -and !$dialog.FindName('Busy').IsVisible){
       if(!$dialog.FindName('Result').Text -or !$dialog.FindName('Apply').IsEnabled){throw ('Preview failed '+$dialog.FindName('Result').Text)}
       $global:TgfWorkflowTest.phase='return';$global:TgfWorkflowNested.Stop();$dialog.Close()
      }
     }catch{$global:TgfWorkflowTest.error=$_.Exception.Message+' line '+$_.InvocationInfo.ScriptLineNumber;$global:TgfWorkflowNested.Stop();if($dialog){$dialog.Close()}}
    })
    $global:TgfWorkflowNested.Start()
    try{Click-TestButton $w 'Review'}finally{$global:TgfWorkflowNested.Stop()}
    if($global:TgfWorkflowTest.error){throw $global:TgfWorkflowTest.error}
    $step=$w.FindName('Steps').SelectedItem.Row
    if($step.Option -cne 'Aus' -or $step.State -ne 'Preview'){throw ('Review state missing '+$w.FindName('Feedback').Text)}
    Click-TestButton $w 'Remove'
    $w.FindName('Preset').SelectedIndex=1;Click-TestButton $w 'Use'
    if($w.FindName('Steps').Items.Count -ne 4){throw ('Preset steps missing '+$w.FindName('Feedback').Text)}
    $global:TgfWorkflowTest.phase='ok';$global:TgfWorkflowClock.Stop();$w.Close()
   }
  }
 }catch{$global:TgfWorkflowTest.error=$_.Exception.Message+' line '+$_.InvocationInfo.ScriptLineNumber;$global:TgfWorkflowClock.Stop();foreach($win in @($global:TgfWorkflowApp.Windows)){try{$win.Close()}catch{}}}
})
$global:TgfWorkflowClock.Start()
# Mirror AppShell.InvokeModule's single tool runspace and root dot-sourcing.
try{. (Join-Path $root 'src\gui\OpenModule.ps1') -Tool ActionWorkflow}finally{$global:TgfWorkflowClock.Stop();$global:TgfWorkflowApp.Shutdown()}
if($global:TgfWorkflowTest.error -or $global:TgfWorkflowTest.phase -ne 'ok'){throw ('UI test failed: '+$global:TgfWorkflowTest.error)}
"PASS $Language real workflow dialog, selection, nested review, preview only, option transfer, preset"
