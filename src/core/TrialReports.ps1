#Requires -Version 5.1
# Reports are data only. Recompute the figures instead of trusting summaries in a file.
function Read-TGFTrialReport {
    param([Parameter(Mandatory)][string]$Path)
    if([IO.Path]::GetExtension($Path) -ine '.json'){throw 'JSON-Datei erwartet.'}
    $file=[IO.File]::OpenRead($Path)
    try{
        if($file.Length -lt 1 -or $file.Length -gt 65536){throw 'Ungültige Dateigröße.'}
        $reader=[IO.StreamReader]::new($file,[Text.UTF8Encoding]::new($false,$true),$true)
        try{$json=$reader.ReadToEnd()}finally{$reader.Dispose()}
    }finally{$file.Dispose()}
    Add-Type -AssemblyName System.Web.Extensions
    $parser=[Web.Script.Serialization.JavaScriptSerializer]::new()
    $parser.MaxJsonLength=65536
    $parser.RecursionLimit=12
    $data=$parser.DeserializeObject($json)
    $bad='Ungültige CPU-Messreihe.'
    if($data -isnot [Collections.IDictionary] -or $data.Trial -isnot [Collections.IDictionary] -or
       $data.Restored -isnot [bool] -or !$data.Restored){throw $bad}
    $trial=$data.Trial
    if($trial.Version -isnot [int] -or $trial.Scheme -isnot [string] -or
       $trial.Scheme -notmatch '^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$'){throw $bad}
    $row=[ordered]@{File=[IO.Path]::GetFileName($Path);Mode='AC';Workers=0;Runs=3;Time=$null;Preset='';Settings=''}
    if($trial.Version -eq 1 -and !$data.ContainsKey('Schema')){
        if($trial.Setting -isnot [string] -or !$script:TrialSettings.Contains($trial.Setting) -or
           $trial.Original -isnot [int] -or $trial.Original -lt 0 -or $trial.Original -gt $script:TrialSettings[$trial.Setting].Max -or
           $trial.Target -isnot [int] -or $trial.Target -notin $script:TrialSettings[$trial.Setting].Choices -or $trial.Target -eq $trial.Original){throw $bad}
        $row.Preset=$trial.Setting
        $row.Settings="$($trial.Original) → $($trial.Target)"
        $series='Score'
    }elseif($trial.Version -eq 2 -and $data.Schema -is [string] -and $data.Schema -ceq 'TGF-CPU-ABA/2'){
        if($trial.Kind -isnot [string] -or $trial.Kind -cne 'Trial' -or
           $trial.Mode -isnot [string] -or $trial.Preset -isnot [string] -or
           $trial.Original -isnot [Collections.IDictionary] -or $trial.Target -isnot [Collections.IDictionary] -or
           $data.SamplesPerPhase -isnot [int] -or $data.SamplesPerPhase -notin 3,5,7 -or
           $data.Workers -isnot [int] -or $data.Workers -lt 1 -or $data.Workers -gt 4 -or
           $data.SecondsPerStage -isnot [int] -or $data.SecondsPerStage -ne 2 -or
           $data.WarmupSecondsPerStage -isnot [int] -or $data.WarmupSecondsPerStage -ne 1 -or
           $data.CompletedUtc -isnot [string] -or !$data.CompletedUtc.EndsWith('Z')){throw $bad}
        Assert-TGFProcessorRecord $trial
        $row.Time=[datetime]::ParseExact($data.CompletedUtc,'o',[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::RoundtripKind)
        $row.Preset=$trial.Preset
        $row.Mode=$trial.Mode
        $row.Workers=$data.Workers
        $row.Runs=$data.SamplesPerPhase
        $row.Settings=(@(foreach($k in $script:ProcessorFields.Keys){$trial.Original.$k}) -join ' / ')+'  →  '+(@(foreach($k in $script:ProcessorFields.Keys){$trial.Target.$k}) -join ' / ')
        $series='Score','SingleThread','MultiThread'
    }else{throw $bad}
    foreach($metric in $series){
        $part=if($metric -eq 'Score'){$data}else{$data.$metric}
        if($part -isnot [Collections.IDictionary]){throw $bad}
        $phases=@{}
        foreach($key in 'A','B','Control'){
            if($part.$key -isnot [Collections.IDictionary] -or $part.$key.Samples -isnot [array] -or
               $part.$key.Samples.Length -ne $row.Runs){throw $bad}
            $samples=@(foreach($v in $part.$key.Samples){
                if(($v -isnot [int] -and $v -isnot [long] -and $v -isnot [decimal] -and $v -isnot [double]) -or
                   $v -lt 0.000001 -or $v -gt 1e15 -or [double]::IsNaN($v)){throw $bad}
                [double]$v
            })
            $sorted=@($samples|Sort-Object)
            $phases[$key]=@{Median=$sorted[($samples.Length-1)/2];Min=$sorted[0];Max=$sorted[-1];Samples=$samples}
        }
        $row[$metric]=Compare-TGFTrialPhases @phases
    }
    [pscustomobject]$row
}
