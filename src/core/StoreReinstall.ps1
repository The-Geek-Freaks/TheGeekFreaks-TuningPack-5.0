#Requires -Version 5.1
# Windows ships a signed fallback bundle for Start Experiences on some builds.
# Only this fixed file is eligible. An old inbox version is a separate install, never an exact undo.
function Get-TGFInboxBundle {
    param($Entry)
    if($Entry.id -cne 'Microsoft.StartExperiencesApp' -or $Entry.publisher -cne '8wekyb3d8bbwe'){return}
    $windows=[Environment]::GetFolderPath('Windows')
    $folder=Join-Path $windows 'InboxApps'
    $path=Join-Path $folder 'Microsoft.StartExperiencesApp_8wekyb3d8bbwe.msixbundle'
    if(!(Test-Path -LiteralPath $path -PathType Leaf)){return}
    $file=Get-Item -LiteralPath $path -Force -ErrorAction Stop
    if($file.Length -le 0 -or $file.Length -gt 256MB -or
       ($file.Directory.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
       ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){return}
    $lock=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
    try{
        $sign=Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Stop
        if($sign.Status -ne 'Valid' -or $sign.SignerCertificate.Subject -cnotmatch '^CN=Microsoft (Windows|Corporation), O=Microsoft Corporation,'){return}
        Add-Type -AssemblyName System.IO.Compression
        $zip=[IO.Compression.ZipArchive]::new($lock,[IO.Compression.ZipArchiveMode]::Read,$true)
        try{
            $matchesXml=@($zip.Entries|Where-Object FullName -ceq 'AppxMetadata/AppxBundleManifest.xml')
            if($matchesXml.Count -ne 1 -or $matchesXml[0].Length -gt 2MB){return}
            $settings=[Xml.XmlReaderSettings]::new()
            $settings.DtdProcessing='Prohibit';$settings.XmlResolver=$null;$settings.CloseInput=$true
            $reader=[Xml.XmlReader]::Create($matchesXml[0].Open(),$settings)
            try{$xml=[Xml.XmlDocument]::new();$xml.XmlResolver=$null;$xml.Load($reader)}finally{$reader.Dispose()}
            $id=$xml.Bundle.Identity
            if($id.Name -cne $Entry.id -or $id.Publisher -cnotmatch '^CN=Microsoft Corporation, O=Microsoft Corporation,' -or
               $id.Version -cnotmatch '\A\d+\.\d+\.\d+\.\d+\z'){return}
            $apps=@($xml.Bundle.Packages.Package|Where-Object {$_.Type -eq 'application' -and $_.Architecture -eq 'x64'})
            if($apps.Count -ne 1 -or $apps[0].Version -cnotmatch '\A\d+\.\d+\.\d+\.\d+\z'){return}
            $package=$Entry.id+'_'+$id.Version+'_neutral_~_'+$Entry.publisher
            $main=$Entry.id+'_'+$apps[0].Version+'_x64__'+$Entry.publisher
            [pscustomobject]@{
                Version=[string]$id.Version;Package=$package;Path=$path
                Identities=(@($package,$main)|Sort-Object) -join '|'
                Digest=(Get-FileHash -LiteralPath $path -Algorithm SHA256 -ErrorAction Stop).Hash
            }
        }finally{$zip.Dispose()}
    }finally{$lock.Dispose()}
}
function Install-TGFInboxBundle {
    param($Entry,[string]$Digest)
    Assert-TGFWriteAccess
    if(!$Digest -or $Digest -cnotmatch '\A[0-9A-F]{64}\z'){throw 'Ungültige Paketprüfung.'}
    $candidate=Get-TGFInboxBundle $Entry
    if(!$candidate -or $candidate.Digest -cne $Digest){throw 'Das lokale Windows-Paket hat sich geändert. Bitte erneut prüfen.'}
    $lock=[IO.File]::Open($candidate.Path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
    try{
        if((Get-FileHash -InputStream $lock -ErrorAction Stop).Hash -cne $Digest){throw 'Paketprüfung fehlgeschlagen.'}
        $null=Add-AppxPackage -Path $candidate.Path -ErrorAction Stop
    }finally{$lock.Dispose()}
    $active=@(Get-TGFParityRegistered 'Aktuelles Konto')
    if((Get-TGFParityAppxIdentities $Entry $active) -cne $candidate.Identities){throw 'Die lokale Paketversion wurde nicht bestätigt.'}
}

# A Store installation is a separate, interactive decision. It is not an exact rollback.
function Invoke-TGFStoreInstaller {
    param([ValidatePattern('\A[A-Z0-9]{12,16}\z')][string]$Product,[switch]$AcceptSourceTerms)
    $tool=Get-TGFParityWinGet
    $source=& $tool source export --name msstore --disable-interactivity
    if($LASTEXITCODE -ne 0){throw 'Microsoft-Store-Quelle nicht verfügbar.'}
    $s=($source -join [Environment]::NewLine)|ConvertFrom-Json -ErrorAction Stop
    if($s -is [array] -or $s.Name -cne 'msstore' -or $s.Identifier -cne 'StoreEdgeFD' -or
       $s.Type -cne 'Microsoft.Rest' -or $s.Arg -isnot [string] -or
       $s.Arg.TrimEnd('/') -cne 'https://storeedgefd.dsx.mp.microsoft.com/v9.0'){
        throw 'Microsoft-Store-Quelle nicht bestätigt.'
    }
    $start=[Diagnostics.ProcessStartInfo]::new()
    $start.FileName=$tool
    $start.UseShellExecute=$false
    $start.CreateNoWindow=$true
    $start.Arguments="install --id $Product --exact --source msstore --no-upgrade --disable-interactivity"
    if($AcceptSourceTerms){$start.Arguments+=' --accept-source-agreements'}
    $process=[Diagnostics.Process]::Start($start)
    try{
        if(!$process.WaitForExit(360000)){throw 'WinGet läuft möglicherweise noch. Vor einem weiteren Versuch den App-Status prüfen.'}
        $process.ExitCode
    }finally{$process.Dispose()}
}
function Install-TGFParityStoreApp {
    [CmdletBinding()]param([string]$Key,[string]$ExpectedId,[switch]$Confirmed,[switch]$AcceptSourceTerms,[string]$InboxHash='')
    $attempted=$false
    try{
        if(!$Confirmed){throw 'Bestätigung erforderlich.'}
        Assert-TGFWriteAccess
        $matchesByKey=@(Get-TGFParityAppxDefinitions|Where-Object key -ceq $Key)
        if($matchesByKey.Count -ne 1 -or $ExpectedId -cnotmatch '\A[A-Z0-9]{12,16}\z' -or
           $ExpectedId -cne $matchesByKey[0].store){throw 'Unbekannte Store-Zuordnung.'}
        $entry=$matchesByKey[0]
        $mutex=[Threading.Mutex]::new($false,'Local\TGF5-AppxManager')
        $held=$false
        try{
            try{$held=$mutex.WaitOne([TimeSpan]::FromSeconds(5))}catch [Threading.AbandonedMutexException]{$held=$true}
            if(!$held){throw 'Eine andere App-Verwaltung läuft.'}
            $current=@(Get-TGFParityRegistered 'Aktuelles Konto')
            if(!$current.Count){throw 'Paketinventar leer oder nicht lesbar.'}
            if(@($current|Where-Object Name -ceq $entry.id).Count){throw 'Die App ist bereits registriert. Keine Neuinstallation gestartet.'}
            $saved=Read-TGFParityAppxUndo $entry
            if($saved -and ($saved.State -cne 'removed' -or (Get-TGFParityAppxUndoCheck $entry $saved).Available)){
                throw 'Vorhandenen Rücknahmebeleg zuerst prüfen.'
            }
            $attempted=$true
            if($InboxHash){
                Install-TGFInboxBundle $entry $InboxHash
                $code=0
            }else{$code=Invoke-TGFStoreInstaller -Product $ExpectedId -AcceptSourceTerms:$AcceptSourceTerms}
            if($code -ne 0){
                return [pscustomobject]@{Success=$false;Changed=$false;Message=('WinGet 0x{0:X8} · ' -f [int]$code)+(Get-TGFRollbackText 'Installation nicht bestätigt. Verfügbarkeit und Bedingungen im Microsoft Store prüfen.')}
            }
            $active=@(Get-TGFParityRegistered 'Aktuelles Konto')
            $verified=@(Test-TGFParityRegistered -Entry $entry -All $active)
            if($verified.Count -ne 1 -or [string]$verified[0].Status -ine 'Ok'){throw 'Die Store-Installation ist im aktuellen Konto nicht eindeutig bestätigt.'}
            $message=Get-TGFRollbackText 'Store-Paket für das aktuelle Konto bestätigt. Persönliche App-Daten wurden nicht wiederhergestellt.'
            if($InboxHash){$message=Get-TGFRollbackText 'Lokale Windows-Version installiert und geprüft. Persönliche App-Daten wurden nicht wiederhergestellt.'}
            if($saved){
                $fresh=Read-TGFParityAppxUndo $entry
                if(!$fresh -or $fresh.State -cne 'removed' -or $fresh.Package -cne $saved.Package -or $fresh.Identities -cne $saved.Identities -or $fresh.Version -ne $saved.Version){
                    throw 'Beleg wurde zwischenzeitlich geändert. App-Zustand prüfen.'
                }
                # Retain the old receipt outside the active slot, including when Store installed a newer version.
                $path=Get-TGFParityAppxUndoPath $entry
                [IO.File]::Move($path,$path+'.reinstalled-'+[guid]::NewGuid().ToString('N'))
                $message+=' '+(Get-TGFRollbackText 'Der frühere Entfernungsbeleg wurde archiviert. Die Version kann abweichen.')
            }
            [pscustomobject]@{Success=$true;Changed=$true;Message=$message+' '+$verified[0].PackageFullName}
        }finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
    }catch{[pscustomobject]@{Success=$false;Changed=$attempted;Message=$_.Exception.Message}}
}
