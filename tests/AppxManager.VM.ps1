#Requires -Version 5.1
param([switch]$ConfirmDisposable)
$ErrorActionPreference='Stop'
if(-not $ConfirmDisposable -or $env:COMPUTERNAME -ne 'TGF5-LAB' -or $env:USERNAME -ne 'TGFTest'){throw 'Disposable TGF VM required'}
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'src\core\AppxManager.ps1')
$ids=@('Microsoft.3DBuilder','Microsoft.MSPaint','Microsoft.Print3D','Microsoft.WindowsMaps','Microsoft.BingSports','Microsoft.Office.OneNote')
foreach($id in $ids){$result=Get-TGFAppxPreview -Ids @($id);if($result.Success){'{0}: {1}' -f $id,$result.Details[0].Status}else{'{0}: blocked - {1}' -f $id,$result.Message}}
'READ-ONLY: no app removal or registration attempted.'
