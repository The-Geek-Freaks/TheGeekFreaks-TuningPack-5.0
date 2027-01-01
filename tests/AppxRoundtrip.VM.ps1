#Requires -Version 5.1
param([switch]$ConfirmDisposable,[string[]]$Only=@(),[ValidateSet('Aktuelles Konto','Bereitstellung')][string[]]$Scope=@('Aktuelles Konto','Bereitstellung'))
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
$src=Join-Path $PSScriptRoot '..\src'
. (Join-Path $src 'core\TweakEngine.ps1')
. (Join-Path $src 'core\WinUtilActions.ps1')
. (Join-Path $src 'core\ParityAppx.ps1')
Assert-TGFWriteAccess
function Read-LabIdentity($entry,$mode){
    if($mode -ceq 'Aktuelles Konto'){
        $packages=@(Get-AppxPackage -Name $entry.id -PackageTypeFilter Main,Bundle -ErrorAction Stop | Where-Object Name -ceq $entry.id)
        return (@($packages|ForEach-Object PackageFullName |Sort-Object -Unique) -join '|')
    }
    $provisioned=@(Get-AppxProvisionedPackage -Online -ErrorAction Stop|Where-Object DisplayName -ceq $entry.id)
    return (@($provisioned|ForEach-Object PackageName|Sort-Object -Unique) -join '|')
}
$entries=@(Get-TGFParityAppxDefinitions)
if($Only.Count){$entries=@($entries|Where-Object {$_.key -cin $Only});if($entries.Count -ne $Only.Count){throw 'Unknown test key'}}
$sessions=@(Get-AppxPackage -PackageTypeFilter Main,Bundle -ErrorAction Stop)
$provisions=@(Get-AppxProvisionedPackage -Online -ErrorAction Stop)
foreach($entry in $entries){
    foreach($mode in $Scope){
        $kind=if($mode -eq 'Aktuelles Konto'){'User'}else{'Provision'}
        $id=$entry.id
        if(($kind -eq 'User' -and $id -cnotin $sessions.Name) -or ($kind -eq 'Provision' -and $id -cnotin $provisions.DisplayName)){
            "APPX $kind $id Absent"
            continue
        }
        try{
            $p=Invoke-TGFWinUtilAction -Key $entry.key -Action Preview -Option $mode
            if(!$p.Success -or !$p.CanApply -or $p.HasBackup){
                "APPX $kind $id Unavailable "+$p.Message
                continue
            }
            $before=Read-LabIdentity $entry $mode
            if(!$before){throw 'No original identity'}
            $applied=Invoke-TGFWinUtilAction -Key $entry.key -Action Apply -Option $mode -Stamp $p.Stamp -Confirmed
            if(!$applied.Success -or !$applied.Changed){throw ('Apply failed '+$applied.Message)}
            if(Read-LabIdentity $entry $mode){throw 'Identity not removed'}
            $u=Invoke-TGFWinUtilAction -Key $entry.key -Action Preview -Option $mode
            if(!$u.Success -or !$u.HasBackup -or !$u.Stamp){throw ('Cannot undo '+$u.Message)}
            $r=Invoke-TGFWinUtilAction -Key $entry.key -Action Undo -Option $mode -Stamp $u.Stamp -Confirmed -ImplicitApproval $u.ImplicitToken
            if(!$r.Success){throw ('Undo failed '+$r.Message)}
            if((Read-LabIdentity $entry $mode) -cne $before){throw 'Identity differs after undo'}
            if($kind -eq 'User'){$pending=Read-TGFParityAppxUndo $entry}else{$pending=Read-TGFParityProvisionReceipt $entry}
            if($pending){throw 'Pending receipt after undo'}
            "APPX $kind $id Restored"
        }catch{
            "APPX $kind $id Error "+($_.Exception.Message -replace '\r?\n',' ')
            break
        }
    }
}
