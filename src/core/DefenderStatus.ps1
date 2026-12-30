#Requires -Version 5.1
# Read-only snapshots. Missing data remains unknown, never interpreted as disabled.
function Get-TGFDefenderStatus {
 $mp=$null;$mpError=$null;$providers=@();$providerError=$null
 try { $mp=Get-MpComputerStatus -ErrorAction Stop } catch { $mpError=$_.Exception.Message }
 try { $providers=@(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct -ErrorAction Stop | ForEach-Object { [pscustomobject]@{Name=[string]$_.displayName; ProductState=$_.productState} }) } catch { $providerError=$_.Exception.Message }
 [pscustomobject]@{ Defender=$mp; DefenderError=$mpError; Providers=$providers; ProvidersError=$providerError; CapturedAt=Get-Date }
}
function Get-TGFDefenderProcessReading {
 $rows=@(Get-Process -Name 'MsMpEng','NisSrv','SecurityHealthService' -ErrorAction SilentlyContinue)
 foreach($p in $rows) { try { [pscustomobject]@{Name=$p.ProcessName; Id=$p.Id; StartTicks=$p.StartTime.ToUniversalTime().Ticks; CpuSeconds=$p.TotalProcessorTime.TotalSeconds; WorkingSet=$p.WorkingSet64} } catch {} }
}
function Get-TGFDefenderProcessSample {
 param([ValidateRange(1,10)][int]$Seconds=3)
 $first=@(Get-TGFDefenderProcessReading); $watch=[Diagnostics.Stopwatch]::StartNew(); Start-Sleep -Seconds $Seconds; $second=@(Get-TGFDefenderProcessReading); $watch.Stop()
 $elapsed=$watch.Elapsed.TotalSeconds
 $result=@(foreach($b in $second) { $a=@($first | Where-Object { $_.Id -eq $b.Id -and $_.StartTicks -eq $b.StartTicks } | Select-Object -First 1); if($a.Count -and $elapsed -gt 0 -and $b.CpuSeconds -ge $a[0].CpuSeconds) { [pscustomobject]@{Name=$b.Name; Id=$b.Id; CpuPercent=[Math]::Round(100*($b.CpuSeconds-$a[0].CpuSeconds)/$elapsed/[Environment]::ProcessorCount,2); WorkingSetMiB=[Math]::Round($b.WorkingSet/1MB,1)} } })
 [pscustomobject]@{Seconds=$elapsed; Processes=$result}
}
