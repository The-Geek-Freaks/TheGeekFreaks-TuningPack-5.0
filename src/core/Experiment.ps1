#Requires -Version 5.1
# Legacy single-value trials and bounded processor profiles share one recovery slot.
$script:TrialSettings = [ordered]@{
    Minimum = @{ Name='Minimaler Prozessorzustand (%)'; Guid='893dee8e-2bef-41e0-89c6-b55d0929964c'; Choices=@(5,25,50,100); Max=100 }
    Maximum = @{ Name='Maximaler Prozessorzustand (%)'; Guid='bc5038f7-23e0-4960-96da-33abaf5935ec'; Choices=@(80,90,99,100); Max=100 }
    Boost = @{ Name='Windows-Prozessorboost'; Guid='be337238-0d82-4146-a960-4f3749d470c7'; Choices=@(0,1,2); Max=6 }
}
$script:TrialGroup = '54533251-82be-4824-96c1-47b60b740d00'
$script:TrialFile = Join-Path $env:LOCALAPPDATA 'TGF5\experiments\pending-v1.json'
. (Join-Path $PSScriptRoot 'ProcessorProfiles.ps1')
function Get-TGFTrialState {
    param([ValidateSet('Minimum','Maximum','Boost')][string]$Setting)
    if (-not ('TGF.PowerReading' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace TGF {
 public static class PowerReading {
  [DllImport("powrprof.dll")] public static extern uint PowerReadACValueIndex(IntPtr root, ref Guid plan, ref Guid group, ref Guid setting, out uint value);
  [DllImport("kernel32.dll")] static extern bool GetSystemPowerStatus(out Status data);
  [StructLayout(LayoutKind.Sequential)] struct Status { public byte AC,Flags,Percent,Saver; public uint Life,Full; }
  public static bool OnAC() { Status s; return GetSystemPowerStatus(out s) && s.AC==1; }
  public static uint Read(Guid plan, Guid group, Guid setting) {
   uint result; uint error = PowerReadACValueIndex(IntPtr.Zero,ref plan,ref group,ref setting,out result);
   if(error!=0) throw new System.ComponentModel.Win32Exception((int)error);
   return result;
  }
 }
}
'@
    }
    $guid = Get-TGFActivePowerGuid
    $value = [TGF.PowerReading]::Read($guid,$script:TrialGroup,$script:TrialSettings[$Setting].Guid)
    @{ Setting=$Setting; Scheme=$guid; Value=[int]$value; OnAC=[TGF.PowerReading]::OnAC() }
}
function Set-TGFTrialValue {
    param($Trial,[switch]$Restore)
    Assert-TGFWriteAccess
    $rule = $script:TrialSettings[$Trial.Setting]
    if (-not $rule -or $Trial.Version -ne 1 -or $null -eq $Trial.Original -or $null -eq $Trial.Target -or
        $Trial.Scheme -notmatch '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' -or
        [int]$Trial.Original -lt 0 -or [int]$Trial.Original -gt $rule.Max -or $Trial.Target -notin $rule.Choices) {
        throw 'Ungültige Testdaten. Kein Schreibzugriff.'
    }
    $now = Get-TGFTrialState $Trial.Setting
    if ($now.Scheme -ne $Trial.Scheme) { throw 'Energieplan wurde gewechselt. Zur Rücknahme zuerst den ursprünglichen Plan auswählen.' }
    $target = [int]$Trial.Target
    if ($Restore) {
        $target = [int]$Trial.Original
        if ($now.Value -eq $target) { return }
        if ($now.Value -ne $Trial.Target) { throw 'Externe Änderung festgestellt. Keine fremden Werte überschrieben.' }
    } elseif ($now.Value -ne $Trial.Original -or -not $now.OnAC) { throw 'Ausgangszustand oder Netzbetrieb hat sich geändert.' }
    Invoke-TGFPowerCfg @('/setacvalueindex',$now.Scheme,$script:TrialGroup,$rule.Guid,[string]$target) | Out-Null
    if ((Get-TGFActivePowerGuid) -ne $now.Scheme) { throw 'Energieplan wurde während der Änderung gewechselt.' }
    Invoke-TGFPowerCfg @('/setactive',$now.Scheme) | Out-Null
    $after = Get-TGFTrialState $Trial.Setting
    if ($after.Scheme -ne $now.Scheme -or $after.Value -ne $target) { throw 'Rücklesen der Energieeinstellung fehlgeschlagen.' }
}
function Save-TGFTrialState {
    param($Trial)
    $null=New-Item -ItemType Directory -Force -Path (Split-Path -Parent $script:TrialFile) -ErrorAction Stop
    $bytes=[Text.Encoding]::UTF8.GetBytes(($Trial | ConvertTo-Json -Depth 6 -Compress))
    $stream=[IO.File]::Open($script:TrialFile,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try { $stream.Write($bytes,0,$bytes.Length);$stream.Flush($true) } finally { $stream.Dispose() }
}
function Restore-TGFTrial {
    Assert-TGFWriteAccess
    Invoke-TGFSerialized {
        if (-not (Test-Path -LiteralPath $script:TrialFile -PathType Leaf)) { throw 'Keine offene Testsicherung vorhanden.' }
        $record = Get-Content -LiteralPath $script:TrialFile -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        if($record.Version -eq 2){Set-TGFProcessorRecord $record -Restore}
        else{Set-TGFTrialValue $record -Restore}
        Remove-Item -LiteralPath $script:TrialFile -ErrorAction Stop
    }
}
function Measure-TGFTrialPhase {
    param([string]$Phase,$Sync,$Trial)
    $expected=if ($Phase -eq 'B') { $Trial.Target } else { $Trial.Original }
    $samples=@(foreach ($i in 1..3) {
        if ($Sync.CancelRequested) { throw [OperationCanceledException]::new('Abgebrochen') }
        $Sync.Message = "Phase $Phase · CPU-Messung $i von 3"
        $state=Get-TGFTrialState $Trial.Setting
        if (-not $state.OnAC -or $state.Scheme -ne $Trial.Scheme -or $state.Value -ne $expected) { throw 'Testbedingungen haben sich geändert.' }
        $r=Test-CPUBenchmark -Duration 2 -Workers ([Math]::Min(4,[Environment]::ProcessorCount)) -CancelState $Sync
        if (-not $r -or $r.Score -le 0) { throw 'Keine gültige CPU-Messung.' }
        [double]$r.Score
    })
    $sorted=@($samples|Sort-Object)
    @{ Median=$sorted[1]; Min=$sorted[0]; Max=$sorted[2]; Samples=$samples }
}
function Compare-TGFTrialPhases {
    param($A,$B,$Control)
    $base = ($A.Median + $Control.Median) / 2.0
    if ($base -le 0) { throw 'Ungültige Referenz.' }
    $delta = 100.0*($B.Median-$base)/$base
    $drift = 100.0*[math]::Abs($A.Median-$Control.Median)/$base
    $spread=0.0
    foreach($part in $A,$B,$Control){
        foreach($value in $part.Min,$part.Median,$part.Max){
            if($value -le 0 -or [double]::IsInfinity($value) -or [double]::IsNaN($value)){throw 'Ungültige Referenz.'}
        }
        if($part.Min -gt $part.Median -or $part.Max -lt $part.Median){throw 'Ungültige Referenz.'}
        $spread=[math]::Max([double]$spread,100.0*($part.Max-$part.Min)/$part.Median)
    }
    $state = if ($drift -gt 5) { 'Ausgangsmessungen weichen ab. Keine belastbare Aussage.' }
        elseif ($spread -gt 10) { 'Starke Streuung innerhalb einer Phase. Bitte erneut messen.' }
        elseif ([math]::Abs($delta) -lt 2) { 'Abstand unter 2 %. Kein eindeutiger Vorteil.' }
        elseif ($B.Min -gt [math]::Max([double]$A.Max,[double]$Control.Max)) { 'Im CPU-Test schneller. Vor einer dauerhaften Änderung wiederholen.' }
        elseif ($B.Max -lt [math]::Min([double]$A.Min,[double]$Control.Min)) { 'Im CPU-Test langsamer. Ausgangswert beibehalten.' }
        else { 'Messbereiche überlappen. Kein eindeutiger Vorteil.' }
    @{ A=$A; B=$B; Control=$Control; Delta=[math]::Round($delta,2); Drift=[math]::Round($drift,2); Spread=[math]::Round($spread,2); Interpretation=$state }
}
function Start-TGFTrial {
    [CmdletBinding()]
    param([ValidateSet('Minimum','Maximum','Boost')][string]$Setting,[int]$Target,[int]$Expected,[string]$Scheme,[hashtable]$Sync)
    Assert-TGFWriteAccess
    Invoke-TGFSerialized {
        if (Test-Path -LiteralPath $script:TrialFile) { throw 'Zuerst die offene Testsicherung wiederherstellen.' }
        $initial=Get-TGFTrialState $Setting
        if (-not $initial.OnAC -or $initial.Scheme -ne $Scheme -or $initial.Value -ne $Expected -or
            $Target -eq $Expected -or $Target -notin $script:TrialSettings[$Setting].Choices) { throw 'Netzbetrieb und geänderten Zielwert prüfen.' }
        if (($Setting -eq 'Maximum' -and $Target -lt (Get-TGFTrialState Minimum).Value) -or
            ($Setting -eq 'Minimum' -and $Target -gt (Get-TGFTrialState Maximum).Value)) { throw 'Minimum und Maximum widersprechen sich.' }
        $record=@{Version=1;Setting=$Setting;Original=$initial.Value;Target=$Target;Scheme=$Scheme}
        $a=Measure-TGFTrialPhase 'A' $Sync $record
        if ($Sync.CancelRequested) { throw [OperationCanceledException]::new('Abgebrochen') }
        Save-TGFTrialState $record
        try {
            Set-TGFTrialValue $record
            $b=Measure-TGFTrialPhase 'B' $Sync $record
        } finally {
            $Sync.Message='Ursprung wird wiederhergestellt…'
            Restore-TGFTrial
        }
        $control=Measure-TGFTrialPhase 'A2' $Sync $record
        $response=Compare-TGFTrialPhases $a $b $control
        $response.Trial=$record
        $response.Restored=$true
        return $response
    }
}
