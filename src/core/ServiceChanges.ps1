# Typed service changes with a persistent snapshot for undo.
function Get-TGFServicePlan {
    param([string]$Command)
    if ($Command -notmatch '^\s*Stop-Service\s') { return }
    $name = "(?:'(?<name>[A-Za-z0-9_.-]+)'|(?<name>[A-Za-z0-9_.-]+))"
    $stop = "Stop-Service\s+-Name\s+$name(?:\s+-Force)?(?:\s+-(?:EA|ErrorAction)\s+SilentlyContinue)?"
    $set = "Set-Service\s+-Name\s+$name\s+-StartupType\s+(?<type>Disabled|Manual)(?:\s+-(?:EA|ErrorAction)\s+SilentlyContinue)?"
    if ($Command -notmatch "^\s*$stop\s*;\s*$set\s*;?\s*$") { return $null }
    $type = $Matches.type
    $pattern = [regex]::new("(?i)-Name\s+$name")
    $found = $pattern.Matches($Command)
    if ($found.Count -ne 2 -or $found[0].Groups['name'].Value -ine $found[1].Groups['name'].Value) { return $null }
    $serviceName = $found[0].Groups['name'].Value
    if ($serviceName -match '^(WinDefend|WdNisSvc|SecurityHealthService|wscsvc|mpssvc|BFE|Sense|EventLog|RpcSs|DcomLaunch|PlugPlay|CryptSvc|SamSs|LSM|TrustedInstaller|Winmgmt)$') { return $null }
    return [pscustomobject]@{ Name = $serviceName; StartupType = $type }
}

function Test-TGFServicePlan {
    param([Parameter(Mandatory)]$Plan)
    $service = Read-TGFServiceRecord $Plan
    $wanted = if ($Plan.StartupType -eq 'Manual') { 'Manual' } else { 'Disabled' }
    return ($service.StartMode -eq $wanted -and $service.State -eq 'Stopped')
}

function Read-TGFServiceRecord {
    param($Plan)
    if ($Plan.Name -notmatch '^[A-Za-z0-9_.-]+$') { throw 'Invalid service name' }
    $service = Get-CimInstance Win32_Service -Filter "Name='$($Plan.Name)'" -ErrorAction Stop
    if (-not $service) { throw "Service $($Plan.Name) not found" }
    return $service
}

# Check the rights needed for both the change and recovery, without sending controls.
function Test-TGFServiceStopSupported {
    param($Service)
    if ($Service.State -eq 'Stopped') { return $true }
    # The Windows 10 input host rejects a manual stop even with SCM access.
    return ($Service.State -eq 'Running' -and [bool]$Service.AcceptStop -and $Service.Name -ne 'TabletInputService')
}
function Test-TGFServiceAccess {
    param([string]$Name,[bool]$Running)
    if(-not ('TGF.ServiceAccess' -as [type])){
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
namespace TGF {
 public static class ServiceAccess {
  [DllImport("advapi32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
  static extern IntPtr OpenSCManager(string host,string database,uint rights);
  [DllImport("advapi32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
  static extern IntPtr OpenService(IntPtr scm,string name,uint rights);
  [DllImport("advapi32.dll")]
  static extern bool CloseServiceHandle(IntPtr handle);
  public static bool CanRestore(string name, bool running) {
    var scm=OpenSCManager(null,null,1);
    if(scm==IntPtr.Zero) return false;
    try {
      // CHANGE_CONFIG | QUERY_STATUS, plus START | STOP for a running service.
      var svc=OpenService(scm,name,running ? 0x36u : 0x06u);
      if(svc==IntPtr.Zero) return false;
      CloseServiceHandle(svc);
      return true;
    } finally { CloseServiceHandle(scm); }
  }
 }
}
"@ -ErrorAction Stop
    }
    [TGF.ServiceAccess]::CanRestore($Name,$Running)
}

function New-TGFServiceSnapshot {
    param($Plan,$Id,$service,$path)
    $directory = Split-Path -Parent $path
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$($Plan.Name)"
    $runningDependents = @(Get-Service -Name $Plan.Name -ErrorAction Stop | Select-Object -ExpandProperty DependentServices | Where-Object { $_.Status -ne 'Stopped' })
    if ($runningDependents.Count) { throw 'Running dependent services prevent this change' }
    $props = Get-ItemProperty -LiteralPath $key -ErrorAction Stop
    $delayed = $props.PSObject.Properties['DelayedAutoStart']
    $snapshot = @{ Id=$Id; Name=$Plan.Name; AppliedType=$Plan.StartupType; StartMode=$service.StartMode; Running=($service.State -eq 'Running'); DelayedPresent=($null -ne $delayed); DelayedAutoStart=$(if ($delayed) {$delayed.Value} else {0}) }
    New-Item -Path $directory -ItemType Directory -Force -ErrorAction Stop | Out-Null
    $json = $snapshot | ConvertTo-Json -Compress
    # CreateNew avoids overwriting a concurrent snapshot.
    $stream = [IO.File]::Open($path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
    try { $writer = [IO.StreamWriter]::new($stream, [Text.UTF8Encoding]::new($true)); try { $writer.Write($json) } finally { $writer.Dispose() } } finally { $stream.Dispose() }
    return $snapshot
}

function Set-TGFServiceTarget {
    param($Plan,$service)
    if ($service.State -eq 'Running') {
        $current=Get-Service -Name $Plan.Name -ErrorAction Stop
        if (!$current.CanStop -or $current.Status -ne 'Running') { throw 'Der Dienst lässt sich aktuell nicht sicher beenden.' }
        Stop-Service -Name $Plan.Name -ErrorAction Stop
    }
    Set-Service -Name $Plan.Name -StartupType $Plan.StartupType -ErrorAction Stop
}

function Restore-TGFServiceSnapshot {
    param($Plan,$saved)
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$($Plan.Name)"
    $startup = switch ($saved.StartMode) { 'Auto' { 'Automatic' } 'Manual' { 'Manual' } 'Disabled' { 'Disabled' } default { throw 'Unsupported saved startup type' } }
    Set-Service -Name $Plan.Name -StartupType $startup -ErrorAction Stop
    if ($saved.DelayedPresent) { Set-ItemProperty -LiteralPath $key -Name DelayedAutoStart -Value ([int]$saved.DelayedAutoStart) -Type DWord -ErrorAction Stop }
    elseif ($null -ne (Get-ItemProperty -LiteralPath $key -ErrorAction Stop).DelayedAutoStart) {
        Remove-ItemProperty -LiteralPath $key -Name DelayedAutoStart -ErrorAction Stop
    }
    if ($saved.Running) { Start-Service -Name $Plan.Name -ErrorAction Stop }
    elseif ((Get-Service -Name $Plan.Name -ErrorAction Stop).Status -ne 'Stopped') { Stop-Service -Name $Plan.Name -ErrorAction Stop }
    $actual = Read-TGFServiceRecord $Plan
    $after = Get-ItemProperty -LiteralPath $key -ErrorAction Stop
    if ($actual.StartMode -ne $saved.StartMode -or ($actual.State -eq 'Running') -ne $saved.Running -or
        ($null -ne $after.DelayedAutoStart) -ne $saved.DelayedPresent -or
        ($saved.DelayedPresent -and [int]$after.DelayedAutoStart -ne [int]$saved.DelayedAutoStart)) {
        throw 'Service restore could not be verified. Snapshot retained.'
    }
}

function Read-TGFServiceSnapshot {
    param($Path)
    if (Test-Path -LiteralPath $Path) {
        Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    }
}
function Clear-TGFServiceSnapshot {
    param($Path)
    Remove-Item -LiteralPath $Path -ErrorAction Stop
}

function Read-TGFStableService {
    param($Plan)
    $state = Read-TGFServiceRecord $Plan
    # During first sign-in a triggered service can start between preview and apply.
    # No service control is sent while Windows is processing a transition.
    for($i=0;$i -lt 6 -and $state.State -in 'Start Pending','Stop Pending','Continue Pending','Pause Pending';$i++){
        Start-Sleep -Milliseconds 250
        $state = Read-TGFServiceRecord $Plan
    }
    if ($state.StartMode -notin 'Auto','Manual','Disabled' -or $state.State -notin 'Running','Stopped') {
        throw 'Dienstzustand nicht stabil oder nicht unterstützt. Keine Änderung durchgeführt.'
    }
    return $state
}
function Invoke-TGFServiceChangeCore {
    param([Parameter(Mandatory)][string]$Id, [Parameter(Mandatory)]$Plan, [switch]$Undo, [switch]$KeepSnapshot)
    if ($Id -notmatch '^[A-Za-z0-9_.-]+$' -or $Plan.Name -notmatch '^[A-Za-z0-9_.-]+$' -or $Plan.StartupType -notin @('Disabled','Manual')) { throw 'Invalid service plan' }
    # Apply the same exclusions to constructed plans.
    if (-not (Get-TGFServicePlan -Command "Stop-Service -Name '$($Plan.Name)'; Set-Service -Name '$($Plan.Name)' -StartupType $($Plan.StartupType)")) { throw 'Blocked service plan' }
    $service = Read-TGFStableService $Plan
    $path = Join-Path $env:LOCALAPPDATA "TGF5\service-state\$($Plan.Name).json"
    $saved = Read-TGFServiceSnapshot $path
    if ($saved -and ($saved.Id -ne $Id -or $saved.Name -ine $Plan.Name -or $saved.AppliedType -ne $Plan.StartupType)) {
        throw 'Another tweak owns the existing snapshot of this service.'
    }
    if ($Undo) {
        if (-not $saved) { throw 'No saved original service state.' }
        if ($service.StartMode -notin @($Plan.StartupType,$saved.StartMode) -or
            ($service.State -ne 'Stopped' -and !($saved.Running -and $service.State -eq 'Running'))) {
            throw 'Der Dienst wurde zwischenzeitlich geändert. Sicherung bleibt erhalten.'
        }
        Restore-TGFServiceSnapshot $Plan $saved
        if (-not $KeepSnapshot) { Clear-TGFServiceSnapshot $path }
        return $true
    }
    if ($saved) {
        if (Test-TGFServicePlan -Plan $Plan) { return $true }
        throw 'Service changed externally. Undo before retrying.'
    }
    if (-not (Test-TGFServiceStopSupported $service)) {
        throw 'Der laufende Dienst akzeptiert keinen Stopp. Dienst unverändert.'
    }
    if (-not (Test-TGFServiceAccess -Name $Plan.Name -Running ($service.State -eq 'Running'))) {
        throw 'Windows erlaubt die Änderung oder die spätere Wiederherstellung dieses Dienstes nicht. Dienst unverändert.'
    }
    $saved = New-TGFServiceSnapshot $Plan $Id $service $path
    try {
        Set-TGFServiceTarget $Plan $service
        if (-not (Test-TGFServicePlan $Plan)) { throw 'Service readback mismatch' }
    } catch {
        $message = $_.Exception.Message
        try {
            Restore-TGFServiceSnapshot $Plan $saved
            Clear-TGFServiceSnapshot $path
        } catch { throw "$message. Recovery failed. Original snapshot retained at $path" }
        throw $message
    }
    return $true
}

function Invoke-TGFServiceChange {
    param([Parameter(Mandatory)][string]$Id, [Parameter(Mandatory)]$Plan, [switch]$Undo, [switch]$KeepSnapshot)
    if (-not (Get-Command Invoke-TGFSerialized -ErrorAction SilentlyContinue)) { . (Join-Path $PSScriptRoot 'RegistryChanges.ps1') }
    Invoke-TGFSerialized { Invoke-TGFServiceChangeCore -Id $Id -Plan $Plan -Undo:$Undo -KeepSnapshot:$KeepSnapshot }
}