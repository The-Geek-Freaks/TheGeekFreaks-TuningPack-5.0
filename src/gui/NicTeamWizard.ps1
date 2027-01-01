#Requires -Version 5.1
. (Join-Path $PSScriptRoot '..\core\TGFHyperVSetup.ps1')
function Show-TGFNicTeamWizard {
 param($Owner,[switch]$SelfTest,[string]$Language='')
 Add-Type -AssemblyName PresentationFramework
 $xaml = '<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Title="Hyper-V / SET" Width="760" Height="560" Background="#0D111B" Foreground="#F4F6FF" WindowStartupLocation="CenterOwner"><Grid Margin="20"><Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><ScrollViewer VerticalScrollBarVisibility="Auto"><TextBlock Name="Details" TextWrapping="Wrap"/></ScrollViewer><StackPanel Grid.Row="1" Orientation="Horizontal"><Button Name="Scan" Margin="0,8,8,0" Padding="12,8"/><Button Name="Install" Margin="0,8,8,0" Padding="12,8" IsEnabled="False"/><Button Name="Undo" Margin="0,8,0,0" Padding="12,8" IsEnabled="False"/></StackPanel></Grid></Window>'
 $reader=New-Object System.Xml.XmlNodeReader ([xml]$xaml);$w=[Windows.Markup.XamlReader]::Load($reader)
 if($Owner){$w.Owner=$Owner}
 $en=if($Language){$Language -eq 'en'}else{(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)}
 $scan=$w.FindName('Scan');$install=$w.FindName('Install');$undo=$w.FindName('Undo');$details=$w.FindName('Details')
 $scan.Content=if($en){'Check requirements'}else{'Voraussetzungen prüfen'};$install.Content=if($en){'Install Hyper-V'}else{'Hyper-V installieren'};$undo.Content=if($en){'Undo installation'}else{'Installation zurücknehmen'}
 $details.Text=if($en){'Check this PC first. No network team will be created.'}else{'Zuerst diesen PC prüfen. Es wird kein Netzwerkteam erstellt.'}
 $state=@{Preview=$null;Worker=$null;Handle=$null;Action='';File=(Join-Path $PSScriptRoot '..\core\TGFHyperVSetup.ps1')}
 $timer=[Windows.Threading.DispatcherTimer]::new()
 $timer.Interval=[TimeSpan]::FromMilliseconds(250)
 $run={
    param($Action,[bool]$ApproveImplicit=$false)
    if($state.Worker){return}
    $scan.IsEnabled=$false;$install.IsEnabled=$false;$undo.IsEnabled=$false
    $state.Action=$Action
    $details.Text=if($en){'Windows is processing the request. This may take a few minutes.'}else{'Windows bearbeitet die Anfrage. Das kann einige Minuten dauern.'}
    try{
       $state.Worker=[PowerShell]::Create()
       $null=$state.Worker.AddScript({
            param($file,$action,$previous,$implicit)
            $ErrorActionPreference='Stop'
            . $file
            if($action -eq 'Preview'){return Get-TGFHyperVSetupPreview}
            $result=Invoke-TGFHyperVSetup -Action $action -Stamp $previous.Stamp -Confirmed -ApproveImplicit:$implicit -ExpectedImplicit $previous.Recovery.ImplicitToken
            . (Join-Path (Split-Path -Parent $file) 'JournalSchema.ps1')
            Write-TGFActivity -Type Bonding -Id HyperV -Action $action -Success ([bool]$result.Success) -Count @($result.Details).Count -Message $result.Message
            return $result
       }).AddArgument($state.File).AddArgument($Action).AddArgument($state.Preview).AddArgument($ApproveImplicit)
       $state.Handle=$state.Worker.BeginInvoke()
       $timer.Start()
    }catch{
       if($state.Worker){$state.Worker.Dispose();$state.Worker=$null}
       $details.Text=$_.Exception.Message
       $scan.IsEnabled=$true
    }
 }
 $timer.Add_Tick({
    if(!$state.Handle -or !$state.Handle.IsCompleted){return}
    $timer.Stop()
    $state.Preview=$null
    try{
       $output=@($state.Worker.EndInvoke($state.Handle))
       if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
       if(!$output.Count){throw 'Windows did not return a result.'}
       $p=$output[-1]
       if($state.Action -eq 'Preview'){
          $state.Preview=$p
          $lines=@(
            "$($p.Edition) · Windows $($p.Build) · Hyper-V $($p.State)"
            if($en){"Supported edition = $($p.Supported) · Virtualization checks = $($p.HardwareReady)"}else{"Unterstützte Edition = $($p.Supported) · Virtualisierungsprüfung = $($p.HardwareReady)"}
            ''
            if($en){'Physical adapters'}else{'Physische Adapter'}
            foreach($adapter in $p.Adapters){"$($adapter.Name) · $($adapter.Status) · $($adapter.Description)"}
            ''
            if($en){'Components checked and their current states'}else{'Geprüfte Komponenten und ihre aktuellen Zustände'}
            foreach($feature in $p.Impact){"$($feature.Id) · $($feature.Original)"}
            if($p.Recovery.UndoInfo){$p.Recovery.UndoInfo}
            if(!$p.HasBackup -and !$p.CanInstall){
              if($en){'Installation unavailable. Check the edition, firmware, pending reboot and existing Windows feature backup.'}else{'Installation nicht verfügbar. Prüfe Edition, Firmware, ausstehende Neustarts und bestehende Sicherungen von Windows-Funktionen.'}
            }
            ''
            if($en){'This wizard only manages Hyper-V. SET requires a supported host and switch-independent mode. It does not create teams or restart Windows.'}else{'Dieser Assistent verwaltet Hyper-V. SET benötigt einen unterstützten Host und den switchunabhängigen Modus. Er erstellt kein Netzwerkteam und startet Windows nicht neu.'}
          )
          $details.Text=$lines -join [Environment]::NewLine
          $install.IsEnabled=$p.CanInstall;$undo.IsEnabled=$p.HasBackup
       }else{
          $message=if(!$en -or !$p.Success){$p.Message}elseif($state.Action -eq 'Apply'){'Windows accepted the Hyper-V installation. Check the feature status again.'}else{'Windows accepted the restore operation. Check the feature status again.'}
          if($p.RestartNeeded){$message+=[Environment]::NewLine+$(if($en){'Restart Windows manually before continuing.'}else{'Starte Windows manuell neu, bevor du fortfährst.'})}
          $details.Text=$message
       }
    }catch{$details.Text=$_.Exception.Message}
    finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$scan.IsEnabled=$true}
 })
 $w.Add_Closing({param($sender,$eventArgs)if($state.Worker){$eventArgs.Cancel=$true}})
 $scan.Add_Click({& $run 'Preview'})
 $install.Add_Click({
    if(!$state.Preview.CanInstall){return}
    $question=if($en){'Enable Hyper-V and required components? This can affect virtualization software. Restart Windows manually when requested.'}else{'Hyper-V mit den benötigten Komponenten aktivieren? Das kann andere Virtualisierungssoftware beeinflussen. Bei Bedarf Windows manuell neu starten.'}
    if([Windows.MessageBox]::Show($w,$question,'Hyper-V','YesNo','Warning','No') -eq 'Yes'){& $run 'Apply'}
 })
 $undo.Add_Click({
    $p=$state.Preview
    if(!$p.HasBackup){return}
    $q=if($en){'Undo the installation recorded by this wizard?'}else{'Die von diesem Assistenten gesicherte Installation zurücknehmen?'}
    if([Windows.MessageBox]::Show($w,$q,'Hyper-V','YesNo','Warning','No') -ne 'Yes'){return}
    $implicit=[bool]$p.Recovery.NeedsImplicitApproval
    if($implicit){
       $question=if($en){'Additional components will also be disabled. Review and confirm separately.'}else{'Weitere Komponenten werden deaktiviert. Liste prüfen und separat bestätigen.'}
       if(!$p.Recovery.UndoInfo -or !$p.Recovery.ImplicitToken){return}
       if([Windows.MessageBox]::Show($w,($question+[Environment]::NewLine+$p.Recovery.UndoInfo),'Hyper-V','YesNo','Warning','No') -ne 'Yes'){return}
    }
    & $run 'Undo' $implicit
 })
 if($SelfTest){try{return @{Success=($scan.IsEnabled -and !$install.IsEnabled -and !$undo.IsEnabled -and $details.Text.Length -gt 0)}}finally{$w.Close()}}
 if('TgfToolHost' -as [type]){[void][TgfToolHost]::Show($w)}else{[void]$w.ShowDialog()}
}
