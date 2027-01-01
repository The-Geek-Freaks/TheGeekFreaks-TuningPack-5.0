#Requires -Version 5.1
function Get-TGFCommunityStatistics {
 [CmdletBinding()]param([ValidateSet('week','month','all')][string]$Period='week',[ValidateRange(1,100)][int]$Limit=100)
 $results=@()
 foreach($kind in 'system','cpu','dns','profile'){
  try {
   $skipped=0;$rows=@(Get-TGFOnlineBoard -Kind $kind -Period $Period -Limit $Limit -Skipped ([ref]$skipped))
   $scores=@($rows|Where-Object {$_.score -is [ValueType]}|ForEach-Object {[double]$_.score})
   $average=$null;$best=$null
   if($scores.Count -and $kind -ne 'profile'){$average=[math]::Round(($scores|Measure-Object -Average).Average,2);$best=if($kind -eq 'dns'){($scores|Measure-Object -Minimum).Minimum}else{($scores|Measure-Object -Maximum).Maximum}}
   $results += [pscustomobject]@{Kind=$kind;Success=$true;Count=$rows.Count;Skipped=$skipped;Limit=$Limit;Average=$average;Best=$best;Error=''}
  }catch{$results += [pscustomobject]@{Kind=$kind;Success=$false;Count=$null;Skipped=0;Limit=$Limit;Average=$null;Best=$null;Error=$_.Exception.Message}}
 }
 return [pscustomobject]@{Period=$Period;RetrievedAt=[DateTimeOffset]::UtcNow.ToString('o');Rows=$results}
}
