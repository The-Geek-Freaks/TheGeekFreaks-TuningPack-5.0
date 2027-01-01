#Requires -Version 5.1
$script:TGFPowerLabRoot = Join-Path $env:LOCALAPPDATA 'TGF5\powerlab'
$script:TGFPowerLabSessionPath = Join-Path $script:TGFPowerLabRoot 'plan-session.json'

function Initialize-TGFPowerSession {
    if(-not ('TGF.PowerSession' -as [type])){
        Add-Type -Path (Join-Path $PSScriptRoot 'PowerSession.cs') -ErrorAction Stop
    }
}
function Start-TGFPowerRequest {
    param([Parameter(Mandatory)][ValidateRange(1,1440)][int]$Minutes,[switch]$Display)
    Initialize-TGFPowerSession
    return [TGF.PowerSession]::new(60*$Minutes,[bool]$Display)
}
function Resolve-TGFPowerLabChoice {
    param($Session,[string]$LineStatus,[double]$IdleSeconds)
    if($Session.Mode -eq 'Idle') {
        if($IdleSeconds -lt 0 -or [double]::IsNaN($IdleSeconds) -or [double]::IsInfinity($IdleSeconds)){throw 'Ungültige Leerlaufzeit.'}
        if($IdleSeconds -ge $Session.IdleMinutes*60){return 'Offline'}
        return 'Online'
    }
    if($LineStatus -in @('Online','Offline')){return $LineStatus}
    return $null
}

function Test-TGFPowerLabAdmin {
    $principal=New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Invoke-TGFPowerLabCommand {
    param([Parameter(Mandatory)][string[]]$Arguments)
    $exe=Join-Path $env:SystemRoot 'System32\powercfg.exe'
    $output=@(& $exe @Arguments 2>&1 | ForEach-Object {[string]$_}); $exit=$LASTEXITCODE
    return @{Success=($exit -eq 0);ExitCode=$exit;Output=($output -join "`n")}
}
function Get-TGFPowerLabGuid {
    param([string]$Text)
    $m=[regex]::Match($Text,'(?i)\b[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}\b')
    if(-not $m.Success){throw 'Energieschema-GUID nicht lesbar.'};return $m.Value.ToLowerInvariant()
}
function Get-TGFPowerLabActiveScheme {
    $r=Invoke-TGFPowerLabCommand @('/getactivescheme');if(-not $r.Success){throw $r.Output};return Get-TGFPowerLabGuid $r.Output
}
function Get-TGFPowerLabPlans {
    $r=Invoke-TGFPowerLabCommand @('/list');if(-not $r.Success){throw $r.Output}
    return @($r.Output -split "`n" | Where-Object {$_ -match '(?i)[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}'} | ForEach-Object { @{Guid=(Get-TGFPowerLabGuid $_); Description=$_.Trim()} })
}
function Get-TGFPowerLabRequests {
    $out=@{};foreach($cmd in @('/requests','/lastwake','/waketimers')){$out[$cmd]=Invoke-TGFPowerLabCommand @($cmd)};return $out
}
function Get-TGFPowerLabThrottleSupport {
    $help=Invoke-TGFPowerLabCommand @('/?','powerthrottling')
    $supported=$help.Success -and $help.Output -match '(?i)powerthrottling' -and $help.Output -match '(?i)\bdisable\b' -and $help.Output -match '(?i)\breset\b' -and $help.Output -match '(?i)\blist\b' -and $help.Output -match '(?i)/path'
    return @{Supported=[bool]$supported;Help=$help.Output;RequiresAdmin=$true}
}
function Get-TGFPowerLabThrottleList {
    if(-not (Get-TGFPowerLabThrottleSupport).Supported){throw 'Diese Windows-Version unterstützt den dokumentierten powercfg-App-Pfad nicht.'}
    $r=Invoke-TGFPowerLabCommand @('/powerthrottling','list');if(-not $r.Success){throw "App-Liste nicht lesbar: $($r.Output)"};return $r.Output
}
function Test-TGFPowerLabAppListed {
    param([string]$Output,[string]$Program)
    $pattern='(?im)(?:^|[\s"=])'+[regex]::Escape($Program)+'(?=$|[\s"])'
    return [regex]::IsMatch($Output,$pattern)
}
function Get-TGFPowerLabAppBackupPath {
    param([string]$Program)
    $sha=[Security.Cryptography.SHA256]::Create();try{$bytes=$sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Program.ToLowerInvariant()));$hash=[BitConverter]::ToString($bytes).Replace('-','').ToLowerInvariant()}finally{$sha.Dispose()}
    return Join-Path $script:TGFPowerLabRoot "app-$hash.json"
}
function Set-TGFPowerLabAppExemption {
    param([Parameter(Mandatory)][string]$Program)
    if(-not (Test-TGFPowerLabAdmin)){throw 'Administratorrechte erforderlich.'}
    if(-not (Test-Path -LiteralPath $Program -PathType Leaf) -or [IO.Path]::GetExtension($Program) -ine '.exe'){throw 'Vorhandene EXE-Datei erforderlich.'}
    $program=[IO.Path]::GetFullPath($Program);$backup=Get-TGFPowerLabAppBackupPath $program
    if(Test-Path -LiteralPath $backup){throw 'Für diese App liegt bereits eine Power-Lab-Sicherung vor.'}
    $before=Get-TGFPowerLabThrottleList
    if((Test-TGFPowerLabAppListed -Output $before -Program $program)){throw 'App ist bereits ausgenommen; bestehende Einstellung bleibt unverändert.'}
    New-Item -ItemType Directory -Path $script:TGFPowerLabRoot -Force | Out-Null
    @{Version=1;Program=$program;Prior='Default';Before=$before;Undo=@('/powerthrottling','reset','/path',$program);Created=(Get-Date).ToString('o')} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $backup -Encoding UTF8 -ErrorAction Stop
    $r=Invoke-TGFPowerLabCommand @('/powerthrottling','disable','/path',$program)
    if(-not $r.Success){throw "Änderung fehlgeschlagen. Sicherung bleibt: $backup; $($r.Output)"}
    $after=Get-TGFPowerLabThrottleList
    if(-not (Test-TGFPowerLabAppListed -Output $after -Program $program)){throw "Rücklesen unbestätigt. Sicherung bleibt: $backup"}
    return @{Success=$true;Program=$program;Backup=$backup;Before='Default';After='Excluded';Note='Ausnahme von Power Throttling, kein allgemeiner Efficiency-Mode-Schalter.'}
}
function Restore-TGFPowerLabAppExemption {
    param([Parameter(Mandatory)][string]$Program)
    if(-not (Test-TGFPowerLabAdmin)){throw 'Administratorrechte erforderlich.'}
    $program=[IO.Path]::GetFullPath($Program);$backup=Get-TGFPowerLabAppBackupPath $program
    $prior=Get-Content -LiteralPath $backup -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
    if($prior.Version -ne 1 -or $prior.Program -ine $program -or $prior.Prior -ne 'Default'){throw 'App-Sicherung ungültig.'}
    $r=Invoke-TGFPowerLabCommand @('/powerthrottling','reset','/path',$program);if(-not $r.Success){throw $r.Output}
    $after=Get-TGFPowerLabThrottleList;if((Test-TGFPowerLabAppListed -Output $after -Program $program)){throw 'Rücksetzen konnte nicht bestätigt werden.'}
    Remove-Item -LiteralPath $backup -ErrorAction Stop
    return @{Success=$true;Program=$program;After='Default'}
}
function Get-TGFPowerLabHibernate {
    try {
        $p=Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -ErrorAction Stop
        $enabled=if($null -ne $p.HibernateEnabled){[int]$p.HibernateEnabled}else{$null}
        $type=if($p.HiberFileType -eq 1){'reduced'}elseif($p.HiberFileType -eq 2){'full'}else{$null}
        $size=if($null -ne $p.HiberFileSizePercent){[int]$p.HiberFileSizePercent}else{$null}
        return @{Known=($enabled -eq 1 -and $null -ne $type -and $size -eq 0);Enabled=$enabled;Type=$type;SizePercent=$size;Note='Änderung nur bei bekanntem Typ und Standardgröße; benutzerdefinierte Dateigrößen bleiben unangetastet.'}
    } catch {return @{Known=$false;Error=$_.Exception.Message}}
}
function Set-TGFPowerLabHibernateType {
    param([Parameter(Mandatory)][ValidateSet('full','reduced')][string]$Type)
    if(-not (Test-TGFPowerLabAdmin)){throw 'Administratorrechte erforderlich.'}
    $before=Get-TGFPowerLabHibernate;if(-not $before.Known){throw 'Ruhezustand nicht eindeutig rücksicherbar.'};if($before.Type -eq $Type){return @{Success=$true;NoChange=$true;Before=$before;After=$before}}
    $backup=Join-Path $script:TGFPowerLabRoot 'hibernate.json';if(Test-Path -LiteralPath $backup){throw 'Eine Ruhezustand-Sicherung existiert bereits.'}
    New-Item -ItemType Directory -Path $script:TGFPowerLabRoot -Force | Out-Null
    @{Version=1;Before=$before;Requested=$Type;Undo=@('/hibernate','/type',$before.Type)} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $backup -Encoding UTF8 -ErrorAction Stop
    $r=Invoke-TGFPowerLabCommand @('/hibernate','/type',$Type);if(-not $r.Success){throw "Änderung fehlgeschlagen, Sicherung bleibt: $backup; $($r.Output)"}
    $after=Get-TGFPowerLabHibernate;if(-not $after.Known -or $after.Type -ne $Type){throw "Rücklesen fehlgeschlagen, Sicherung bleibt: $backup"}
    return @{Success=$true;Before=$before;After=$after;Backup=$backup}
}
function Restore-TGFPowerLabHibernate {
    if(-not (Test-TGFPowerLabAdmin)){throw 'Administratorrechte erforderlich.'}
    $backup=Join-Path $script:TGFPowerLabRoot 'hibernate.json';$data=Get-Content -LiteralPath $backup -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
    if($data.Version -ne 1 -or $data.Before.Type -notin @('full','reduced') -or $data.Requested -notin @('full','reduced')){throw 'Ruhezustand-Sicherung ungültig.'}
    $current=Get-TGFPowerLabHibernate;if(-not $current.Known -or $current.Type -notin @($data.Before.Type,$data.Requested)){throw 'Aktueller Ruhezustand weicht von der Sicherung ab.'}
    if($current.Type -ne $data.Before.Type){$r=Invoke-TGFPowerLabCommand @('/hibernate','/type',$data.Before.Type);if(-not $r.Success){throw $r.Output}}
    $after=Get-TGFPowerLabHibernate;if(-not $after.Known -or $after.Type -ne $data.Before.Type){throw 'Ruhezustand-Rücklesen fehlgeschlagen.'}
    Remove-Item -LiteralPath $backup -ErrorAction Stop;return @{Success=$true;After=$after}
}
function Write-TGFPowerLabSession {
    param([Parameter(Mandatory)]$Session,[switch]$Create)
    $json=$Session | ConvertTo-Json -Depth 6
    $temp=Join-Path $script:TGFPowerLabRoot ("plan-session-"+[guid]::NewGuid().ToString('N')+'.tmp')
    try {
        [IO.File]::WriteAllText($temp,$json,(New-Object Text.UTF8Encoding($true)))
        if($Create){[IO.File]::Move($temp,$script:TGFPowerLabSessionPath)}
        else{[IO.File]::Replace($temp,$script:TGFPowerLabSessionPath,[System.Management.Automation.Language.NullString]::Value)}
    } finally {if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue}}
}
function Start-TGFPowerLabPlanSession {
    param([Parameter(Mandatory)][string]$AcGuid,[Parameter(Mandatory)][string]$DcGuid,
          [ValidateSet('Battery','Idle')][string]$Mode='Battery',[ValidateRange(1,120)][int]$IdleMinutes=5)
    if(-not (Test-TGFPowerLabAdmin)){throw 'Administratorrechte erforderlich.'}
    if(Test-Path -LiteralPath $script:TGFPowerLabSessionPath){throw 'Vorherige Sitzung muss zuerst wiederhergestellt werden.'}
    if($Mode -eq 'Battery'){
        $batteries=@(Get-CimInstance Win32_Battery -ErrorAction Stop);if(-not $batteries.Count){throw 'Kein Notebook-Akku erkannt.'}
    }
    if($AcGuid -eq $DcGuid){throw 'Bitte zwei unterschiedliche Energiepläne wählen.'}
    $plans=@(Get-TGFPowerLabPlans | ForEach-Object {$_.Guid});$acGuid=$acGuid.ToLowerInvariant();$dcGuid=$dcGuid.ToLowerInvariant()
    if($plans -notcontains $acGuid -or $plans -notcontains $dcGuid){throw 'Eines der Energieschemata ist nicht vorhanden.'}
    $original=Get-TGFPowerLabActiveScheme
    New-Item -ItemType Directory -Path $script:TGFPowerLabRoot -Force | Out-Null
    $session=@{Version=1;Mode=$Mode;IdleMinutes=$IdleMinutes;Original=$original;Ac=$acGuid;Dc=$dcGuid;PreviousManaged=$original;Intended=$original;Started=(Get-Date).ToString('o')}
    Write-TGFPowerLabSession -Session $session -Create
    return $session
}
function Update-TGFPowerLabPlanSession {
    param([Parameter(Mandatory)]$Session,[Parameter(Mandatory)][ValidateSet('Online','Offline')][string]$LineStatus)
    if(-not (Test-TGFPowerLabAdmin)){throw 'Administratorrechte erforderlich.'}
    $current=Get-TGFPowerLabActiveScheme
    if($current -ne $Session.Intended){throw 'Energieschema wurde extern geändert; automatische Umschaltung angehalten.'}
    $wanted=if($LineStatus -eq 'Online'){$Session.Ac}else{$Session.Dc}
    if($current -eq $wanted){return @{Success=$true;Guid=$current;Changed=$false}}
    $Session.PreviousManaged=$current;$Session.Intended=$wanted
    Write-TGFPowerLabSession -Session $Session
    if((Get-TGFPowerLabActiveScheme) -ne $current){throw 'Energieschema wurde extern geändert; automatische Umschaltung angehalten.'}
    $r=Invoke-TGFPowerLabCommand @('/setactive',$wanted);if(-not $r.Success){throw $r.Output}
    $after=Get-TGFPowerLabActiveScheme;if($after -ne $wanted){throw 'Neues Energieschema konnte nicht bestätigt werden.'}
    $Session.PreviousManaged=$after
    Write-TGFPowerLabSession -Session $Session
    return @{Success=$true;Guid=$after;Changed=$true}
}
function Stop-TGFPowerLabPlanSession {
    param($Session)
    if(-not (Test-TGFPowerLabAdmin)){throw 'Administratorrechte erforderlich.'}
    if(-not $Session){$Session=Get-Content -LiteralPath $script:TGFPowerLabSessionPath -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json}
    if($Session.Version -ne 1 -or $Session.Original -notmatch '^(?i)[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$'){throw 'Sitzungssicherung ungültig.'}
    $current=Get-TGFPowerLabActiveScheme
    if($current -notin @($Session.Original,$Session.PreviousManaged,$Session.Intended)){throw 'Energieschema extern geändert. Sicherung bleibt erhalten; bitte manuell prüfen.'}
    if($current -ne $Session.Original){
        if((Get-TGFPowerLabActiveScheme) -ne $current){throw 'Energieschema wurde extern geändert; automatische Umschaltung angehalten.'}
        $r=Invoke-TGFPowerLabCommand @('/setactive',$Session.Original);if(-not $r.Success){throw $r.Output}
    }
    if((Get-TGFPowerLabActiveScheme) -ne $Session.Original){throw 'Wiederherstellung nicht bestätigt.'}
    Remove-Item -LiteralPath $script:TGFPowerLabSessionPath -ErrorAction Stop
    return @{Success=$true;Original=$Session.Original}
}
