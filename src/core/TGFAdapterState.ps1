#Requires -Version 5.1
# Only a physical adapter and its own TCP key are eligible. No adapter resets.
function Get-TGFNicTcpState([guid]$Guid,[string]$Name) {
    if($Name -cnotin 'TcpAckFrequency','TcpDelAckTicks','TCPNoDelay'){throw 'Unknown TCP value.'}
    $path='HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\'+$Guid.ToString('B')
    if(!(Test-Path -LiteralPath $path -PathType Container)){throw 'The TCP interface key is missing.'}
    $value=Read-TGFRegistryValue @{Path=$path;Name=$Name}
    if($value.Exists -and $value.Kind -ne 'DWord'){throw "Unexpected registry type for $Name."}
    return $value
}

function Get-TGFNicBoundAdapter([guid]$Guid,[string]$Name) {
    $items=@(Get-NetAdapter -Physical -ErrorAction Stop | Where-Object { [guid]$_.InterfaceGuid -eq $Guid })
    if($items.Count -ne 1 -or $items[0].Name -cne $Name -or $Name -match '[\*\?\[\]]'){throw 'Adapter identity changed.'}
    return $items[0]
}

function Get-TGFNicProperty([string]$Name,[string]$Keyword){
    if(!$Keyword -or $Keyword -notmatch '^\*?[a-zA-Z0-9._-]{1,100}$'){throw "Invalid adapter property $Keyword."}
    $properties=@(Get-NetAdapterAdvancedProperty -Name $Name -ErrorAction Stop | Where-Object RegistryKeyword -ceq $Keyword)
    if($properties.Count -ne 1 -or @($properties[0].RegistryValue).Count -ne 1){throw "Missing or ambiguous driver property $Keyword."}
    return $properties[0]
}

function Get-TGFNicTargetValue($Adapter,$Change){
    if($Change.Kind -eq 'TCP'){
        $value=Get-TGFNicTcpState $Adapter.InterfaceGuid $Change.Key
        if(!$value.Exists){return 'absent'}
        return [string]$value.Value
    }
    if($Change.Kind -cne 'Driver'){throw 'Invalid target kind.'}
    $property=Get-TGFNicProperty $Adapter.Name $Change.Key
    return [string]@($property.RegistryValue)[0]
}

function Set-TGFNicTarget($Adapter,$Change,[switch]$Undo) {
    $ErrorActionPreference='Stop'
    $current=Get-TGFNicBoundAdapter $Adapter.InterfaceGuid $Adapter.Name
    $expected=if($Undo){[string]$Change.After}else{[string]$Change.Before}
    $wanted=if($Undo){[string]$Change.Before}else{[string]$Change.After}
    if($Change.Kind -ceq 'TCP'){
        $prior=Get-TGFNicTcpState $current.InterfaceGuid $Change.Key
        $actual=if($prior.Exists){[string]$prior.Value}else{'absent'}
        if($actual -ceq $wanted -and $Undo){return $false}
        if($actual -cne $expected){throw "TCP value changed externally: $($Change.Key)"}
        $target=@{Name=$Change.Key;Path=$prior.Path;Exists=($wanted -cne 'absent');Kind='DWord'}
        if($target.Exists){$target.Value=[int]$wanted}
        Write-TGFRegistryValue -Target $target -Expected $prior
    }elseif($Change.Kind -ceq 'Driver'){
        $property=Get-TGFNicProperty $current.Name $Change.Key
        $actual=[string]@($property.RegistryValue)[0]
        if($actual -ceq $wanted -and $Undo){return $false}
        if($actual -cne $expected){throw "Driver value changed externally: $($Change.Key)"}
        if($wanted -notmatch '^-?\d{1,10}$'){throw 'Non-numeric driver value.'}
        if($property.ValidRegistryValues -and $wanted -notin $property.ValidRegistryValues){throw "Unsupported driver value $wanted."}
        Set-NetAdapterAdvancedProperty -InputObject $property -RegistryValue $wanted -NoRestart -ErrorAction Stop
    }else{throw 'Unsupported target.'}
    $null=Get-TGFNicBoundAdapter $current.InterfaceGuid $current.Name
    if((Get-TGFNicTargetValue $current $Change) -cne $wanted){throw "Readback mismatch: $($Change.Key)"}
    return $true
}

function Get-TGFNicBackupData($Path) {
    $item=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if($item.PSIsContainer -or $item.Length -gt 4MB -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid adapter backup.'}
    $data=Get-Content -LiteralPath $item.FullName -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
    if($data.SchemaVersion -ne 2 -or $data.ComputerName -ine $env:COMPUTERNAME -or @($data.Adapters).Count -ne 1){throw 'Backup format or computer does not match.'}
    return $data
}

function Save-TGFNicTracking([string]$Path,$Data){
    $item=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked adapter backup.'}
    $tmp=$item.FullName+'.'+[guid]::NewGuid().ToString('N')+'.part'
    $previous=$tmp+'.previous'
    try {
        $raw=[Text.UTF8Encoding]::new($true)
        [IO.File]::WriteAllText($tmp,($Data|ConvertTo-Json -Depth 12 -Compress),$raw)
        [IO.File]::Replace($tmp,$item.FullName,$previous)
        [IO.File]::Delete($previous)
    }finally{if([IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)}}
}

function Get-TGFNicPlan($Adapter,[hashtable]$Settings,[switch]$Buffers) {
    $props=@(Get-NetAdapterAdvancedProperty -Name $Adapter.Name -ErrorAction Stop)
    $plan=@()
    foreach($property in $props){
        $key=[string]$property.RegistryKeyword
        if(!$key -or $key -match 'InterruptModeration|WakeOn|WakeUp|Wol' -or @($property.RegistryValue).Count -ne 1){continue}
        $initial=[string]@($property.RegistryValue)[0]
        if($initial -notmatch '^-?\d{1,10}$'){continue}
        if($Buffers -and $key -match 'ReceiveBuffers|TransmitBuffers|NumRxDescriptors|NumTxDescriptors'){
            $allowed=@($property.ValidRegistryValues|Where-Object {$_ -match '^\d{1,9}$'}|ForEach-Object {[int]$_})
            if(!$allowed.Count){continue}
            $max=($allowed|Measure-Object -Maximum).Maximum
            if([double]$initial -ge $max){continue}
            $wanted=[string]$max
        }elseif($Settings.ContainsKey($key)){$wanted=[string]$Settings[$key]}
        else{continue}
        if($initial -ceq $wanted -or ($property.ValidRegistryValues -and $wanted -notin $property.ValidRegistryValues)){continue}
        $plan+=[pscustomobject]@{Kind='Driver';Key=$key;Before=$initial;After=$wanted}
    }
    foreach($key in 'TcpAckFrequency','TcpDelAckTicks','TCPNoDelay'){
        $old=Get-TGFNicTcpState $Adapter.InterfaceGuid $key
        $initial=if($old.Exists){[string]$old.Value}else{'absent'}
        $wanted=if($key -eq 'TcpDelAckTicks'){'0'}else{'1'}
        if($initial -cne $wanted){$plan+=[pscustomobject]@{Kind='TCP';Key=$key;Before=$initial;After=$wanted}}
    }
    return $plan
}

function Undo-TGFNicChanges($Adapter,[array]$Changes){
    $result=@{Changes=@();Errors=@()}
    for($i=$Changes.Count-1;$i -ge 0;$i--){
        $entry=$Changes[$i]
        try{
            if(Set-TGFNicTarget $Adapter $entry -Undo){$result.Changes+="Restored $($entry.Key)"}
        }catch{$result.Errors+="$($entry.Key) · $($_.Exception.Message)"}
    }
    return $result
}

function Get-TGFNicPlanStamp($Adapter,[array]$Plan){
    $lines=@(([guid]$Adapter.InterfaceGuid).ToString('D'),[string]$Adapter.ifIndex,[string]$Adapter.Name)
    foreach($step in @($Plan|Sort-Object Kind,Key)){
        $lines+="$($step.Kind)|$($step.Key)|$($step.Before)|$($step.After)"
    }
    $sha=[Security.Cryptography.SHA256]::Create()
    try{return [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($lines -join [char]10)))).Replace('-','')}
    finally{$sha.Dispose()}
}

function Get-TGFSmartNicProposal($Suggestions){
    if(!@($Suggestions).Count){return}
    $adapter=Get-TGFRequiredPhysicalAdapter
    $match=@($Suggestions|Where-Object {$_.InterfaceGuid -and [guid]$_.InterfaceGuid -eq [guid]$adapter.InterfaceGuid -and $_.InterfaceIndex -eq $adapter.ifIndex -and $_.LinkBitsPerSecond -ge 10000000000})
    if($match.Count -ne 1){return}
    $plan=@(Get-TGFNicPlan -Adapter $adapter -Settings @{} -Buffers)
    if(!$plan.Count){return}
    return [pscustomobject]@{
        Name=$adapter.Name;Stamp=(Get-TGFNicPlanStamp $adapter $plan)
        Lines=@(foreach($row in $plan){"$($row.Key)   $($row.Before) → $($row.After)"})
    }
}

function Invoke-TGFNicChanges {
    param($Adapter,[array]$Plan,[string]$BackupPath,[string]$Type='NIC')
    $ErrorActionPreference='Stop'
    if(!$Plan.Count){return @{Changes=@();Errors=@();BackupPath=$null}}
    Assert-TGFWriteAccess
    Invoke-TGFSerialized {
        $current=Get-TGFNicBoundAdapter $Adapter.InterfaceGuid $Adapter.Name
        if(!$BackupPath){
            $backup=Backup-TGFNICSettings -AdapterName $current.Name
            if(!$backup.Success -or !$backup.Path){throw 'No verified backup.'}
            $BackupPath=$backup.Path
        }
        $data=Get-TGFNicBackupData $BackupPath
        $saved=@($data.Adapters)[0]
        if($data.Tracking -or [guid]$saved.InterfaceGuid -ne [guid]$current.InterfaceGuid -or $saved.Name -cne $current.Name){throw 'Unrelated adapter backup.'}
        foreach($entry in $Plan){
            if($entry.Kind -eq 'Driver'){
                $prop=@($saved.Properties|Where-Object RegistryKeyword -ceq $entry.Key)
                if($prop.Count -ne 1 -or [string]@($prop[0].RegistryValue)[0] -cne $entry.Before){throw 'Driver snapshot is stale.'}
            }else{
                $value=$saved.TcpIpSettings.($entry.Key)
                $old=if($null -eq $value){'absent'}else{[string]$value}
                if($old -cne $entry.Before){throw 'TCP snapshot is stale.'}
            }
            if((Get-TGFNicTargetValue $current $entry) -cne $entry.Before){throw "Stale plan: $($entry.Key)"}
        }
        $track=[pscustomobject]@{Version=1;Type=$Type;Restored=$false;Steps=@()}
        $data|Add-Member -NotePropertyName Tracking -NotePropertyValue $track
        $errors=@();$done=@()
        try{
            foreach($entry in $Plan){
                $track.Steps+=@($entry)
                Save-TGFNicTracking $BackupPath $data
                $null=Set-TGFNicTarget $current $entry
                $done+=@($entry)
            }
        }catch{
            $errors+=$_.Exception.Message
            $undo=Undo-TGFNicChanges $current $track.Steps
            $errors+=@($undo.Errors)
            if(!$undo.Errors.Count){
                $done=@()
                $track.Restored=$true
                Save-TGFNicTracking $BackupPath $data
            }
        }
        if(Get-Command Write-TGFActivity -ErrorAction SilentlyContinue){
            Write-TGFActivity -Type $Type -Id 'Adapter' -Action Apply -Success (!$errors.Count) -Count $done.Count -Message ($errors -join ' ')
        }
        return @{Changes=$done;Errors=$errors;BackupPath=$BackupPath}
    }
}

function Get-TGFNicRestoreReview([string]$BackupPath){
    $data=Get-TGFNicBackupData $BackupPath
    $saved=@($data.Adapters)[0]
    $adapter=Get-TGFNicBoundAdapter $saved.InterfaceGuid $saved.Name
    $track=$data.Tracking
    $issues=@()
    $plan=@()
    if($track){
        if($track.Version -ne 1 -or $track.Restored -isnot [bool] -or $track.Restored -or $track.Type -cnotin 'NIC','HardcoreNIC' -or
           $track.Steps -isnot [array] -or $track.Steps.Count -lt 1 -or $track.Steps.Count -gt 128){throw 'Invalid or already restored adapter record.'}
        $seen=@{}
        foreach($step in $track.Steps){
            if($step.Key -isnot [string] -or $seen.ContainsKey($step.Key) -or $step.Kind -cnotin 'TCP','Driver'){throw 'Invalid change record.'}
            $seen[$step.Key]=$true
            if($step.Kind -eq 'TCP'){
                if($step.Key -cnotin 'TcpAckFrequency','TcpDelAckTicks','TCPNoDelay'){throw 'Unknown TCP key.'}
                $old=$saved.TcpIpSettings.($step.Key)
                $prior=if($null -eq $old){'absent'}else{[string]$old}
                $wanted=if($step.Key -eq 'TcpDelAckTicks'){'0'}else{'1'}
                if($step.After -cne $wanted){throw 'Unexpected TCP target.'}
            }else{
                $prop=@($saved.Properties|Where-Object RegistryKeyword -ceq $step.Key)
                if($prop.Count -ne 1 -or $step.After -notmatch '^-?\d{1,10}$'){throw 'Unknown driver target.'}
                $prior=[string]@($prop[0].RegistryValue)[0]
            }
            if($prior -cne $step.Before){throw 'Adapter snapshot does not match the recorded change.'}
            try{
                $actual=Get-TGFNicTargetValue $adapter $step
                if($actual -ceq $prior){continue}
                if($actual -cne $step.After){throw "Changed externally: $($step.Key)"}
                $plan+=@($step)
            }catch{$issues+=$_.Exception.Message}
        }
    }else{
        # Older and manual backups have no post-change values. Build an
        # explicit difference list and bind consent to the current state.
        foreach($prop in @($saved.Properties)){
            $key=[string]$prop.RegistryKeyword
            if(!$key -or @($prop.RegistryValue).Count -ne 1 -or [string]$prop.RegistryValue -notmatch '^-?\d{1,10}$'){continue}
            try{
                $current=Get-TGFNicProperty $adapter.Name $key
                $new=[string]@($current.RegistryValue)[0]
                $old=[string]@($prop.RegistryValue)[0]
                if($old -cne $new){$plan+=[pscustomobject]@{Kind='Driver';Key=$key;Before=$old;After=$new}}
            }catch{$issues+=$_.Exception.Message}
        }
        if($null -ne $saved.TcpIpSettings){
            foreach($key in 'TcpAckFrequency','TcpDelAckTicks','TCPNoDelay'){
                try{
                    $actual=Get-TGFNicTcpState $adapter.InterfaceGuid $key
                    $new=if($actual.Exists){[string]$actual.Value}else{'absent'}
                    $old=if($null -eq $saved.TcpIpSettings.$key){'absent'}else{[string]$saved.TcpIpSettings.$key}
                    if($new -cne $old){$plan+=[pscustomobject]@{Kind='TCP';Key=$key;Before=$old;After=$new}}
                }catch{$issues+=$_.Exception.Message}
            }
        }
    }
    $digest=(Get-FileHash -LiteralPath $BackupPath -Algorithm SHA256 -ErrorAction Stop).Hash
    $proof=[ordered]@{File=$digest;Guid=[string]$adapter.InterfaceGuid;Changes=$plan;Issues=$issues}
    $sha=[Security.Cryptography.SHA256]::Create()
    try{$stamp=[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $proof -Depth 6 -Compress)))).Replace('-','')}
    finally{$sha.Dispose()}
    [pscustomobject]@{Data=$data;Adapter=$adapter;Plan=$plan;Errors=$issues;Stamp=$stamp;Manual=(!$track)}
}

function Restore-TGFNICSettings {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$BackupPath,[switch]$DryRun,[string]$Stamp,[switch]$Confirmed)
    $response=@{Success=$false;RestoredAdapters=@();Errors=@();Error='';Stamp='';Manual=$false;Preview=@()}
    try {
        $ErrorActionPreference='Stop'
        Invoke-TGFSerialized {
            $review=Get-TGFNicRestoreReview $BackupPath
            $response.Manual=$review.Manual
            $response.Stamp=$review.Stamp
            $response.Errors=@($review.Errors)
            $response.Preview=@(foreach($row in $review.Plan){"$($row.Key)   $($row.After) → $($row.Before)"})
            if($DryRun){$response.Success=(!$review.Errors.Count -or $review.Plan.Count -gt 0);return}
            if(!$Confirmed -or !$Stamp -or $Stamp -cne $review.Stamp){throw 'Review the current adapter differences and confirm again.'}
            Assert-TGFWriteAccess
            $out=Undo-TGFNicChanges $review.Adapter $review.Plan
            $response.Errors+=@($out.Errors)
            $response.RestoredAdapters=@(@{Name=$review.Adapter.Name;Changes=$out.Changes})
            $response.Success=$response.Errors.Count -eq 0
            if($response.Success -and $review.Data.Tracking){
                $review.Data.Tracking.Restored=$true
                Save-TGFNicTracking $BackupPath $review.Data
            }
            if(Get-Command Write-TGFActivity -ErrorAction SilentlyContinue){
                $kind=if($review.Manual){'NIC'}else{$review.Data.Tracking.Type}
                Write-TGFActivity -Type $kind -Id 'Adapter' -Action Undo -Success $response.Success -Count $out.Changes.Count -Message ($response.Errors -join ' ')
            }
        }
    }catch{$response.Success=$false;$response.Errors+=$_.Exception.Message}
    $response.Error=$response.Errors -join [Environment]::NewLine
    return $response
}
