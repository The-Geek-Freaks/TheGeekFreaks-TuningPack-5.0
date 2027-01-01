#Requires -Version 5.1
param([switch]$ConfirmDisposable)
$ErrorActionPreference='Stop'
if(-not $ConfirmDisposable -or $env:COMPUTERNAME -ne 'TGF5-LAB' -or $env:USERNAME -ne 'TGFTest'){throw 'Disposable TGF VM required'}
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1')
Assert-TGFWriteAccess
$items=@(Get-TGFTweakCatalog|Where-Object Id -match '^TGF-50-(APP|PREF)-')
if($items.Count -ne 47){throw 'Policy set incomplete'}
$errors=@();$ok=0;$skip=0;$writes=0
foreach($item in $items){
    if(-not $item.IsApplicable()){$skip++;continue}
    try{
        $def=Join-Path "$env:WINDIR\PolicyDefinitions" $item.PolicyTemplate
        $doc=New-Object xml
        $doc.Load($def)
        $plan=@(Get-TGFRegistryPlan $item.ApplyCommand)
        if(-not $plan.Count){throw 'Missing plan'}
        $original=@()
        foreach($part in $plan){
            $nodes=$doc.SelectNodes("//*[@valueName='$($part.Name)']")
            $found=$false
            foreach($node in $nodes){
                $pol=$node
                while($pol -and $pol.LocalName -ne 'policy'){$pol=$pol.ParentNode}
                if($pol -and $pol.class -eq 'Machine' -and ('HKLM:\'+$pol.key) -eq $part.Path){$found=$true}
            }
            if(-not $found){throw "Not found in $($item.PolicyTemplate): $($part.Name)"}
            $original+=Read-TGFRegistryValue $part
        }
        $file=Join-Path $script:Config.BackupPath "$($item.Id).clixml"
        if(Test-Path -LiteralPath $file){throw 'Recovery conflict'}
        try{
            $result=Invoke-TGFApply $item
            if(-not $result.Success){throw "Apply: $($result.Error)"}
            if(-not (Test-TGFRegistryPlan $plan) -or -not (Invoke-TGFProbe $item).State.Value){throw 'Target not read back'}
            if(-not (Test-Path -LiteralPath $file)){throw 'Backup missing'}
        }finally{
            if(Test-Path -LiteralPath $file){
                $undo=Invoke-TGFUndo $item
                if(-not $undo.Success -or $undo.CleanupPending){throw "Undo: $($undo.Error) $($undo.Warning)"}
            }
        }
        for($i=0;$i -lt $plan.Count;$i++){
            $after=Read-TGFRegistryValue $plan[$i]
            if(-not (Test-TGFRegistryEqual $after $original[$i])){throw "Drift $i"}
            if(-not (Test-TGFRegistryEqual $original[$i] $plan[$i])){$writes++}
        }
        $ok++
        Write-Output "ROUNDTRIP $($item.Id) targets=$($plan.Count)"
    }catch{$errors+="$($item.Id) $($_.Exception.Message)"}
}
if($errors.Count){throw ($errors -join ' | ')}
$expected=if((Get-TGFCachedOSInfo).IsW10){41}else{46}
if($ok -ne $expected -or $writes -lt $expected){throw "Insufficient real changes: $ok applicable, $writes changed, expected $expected"}
"PASS $ok policy templates and native apply/probe/undo, $writes changed values, $skip version exclusions"
