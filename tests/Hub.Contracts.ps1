#Requires -Version 5.1
# Verify module paths, actual dry-run gates and session journaling without any writes.
$ErrorActionPreference='Stop'
$root = Join-Path $PSScriptRoot '..\src'
$modules = (Get-Content (Join-Path $root 'modules.json') -Raw -Encoding UTF8 | ConvertFrom-Json)
if ($modules.Count -lt 48 -or @('WinUtil','Guided','Services','Maintenance','RegistryBackup','Panels','Facts','Setup','Appx','Advisor','Sandbox','Features','Updates','Media','SystemDiff','Terminal','Apps','Migration','Drift','Repair','PowerExtras','PrecisionInput','Events','Desktop','Stability','Readiness','GameTrials'|Where-Object {$_ -notin $modules.id}).Count -or $modules.id -notcontains 'DNS' -or ($modules.id | Sort-Object -Unique).Count -ne $modules.Count) { throw 'Duplicate or missing modules' }
foreach ($module in $modules) {
    if ($module.id -notmatch '^[a-zA-Z]+$' -or $module.admin -isnot [bool] -or -not $module.title -or -not $module.keywords) {throw "Invalid tool $($module.id)"}
    if ($module.id -eq 'Classic' -and $module.admin) { continue }
    $file = Join-Path $root "gui\$($module.script).ps1"
    if (-not (Select-String -LiteralPath $file -Pattern ('^\s*function\s+'+[regex]::Escape($module.entry)+'\b') -Quiet)) { throw "Missing entry $($module.entry)" }
}
. (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly
$catalog = @(Get-TGFTweakCatalog)
$blocked = @($catalog | Where-Object { $_.Quality.Blocked })
if (-not $blocked.Count) { throw 'Blocked tweaks missing' }
$taskbar=@($catalog|Where-Object ApplyCommand -match '\b(TaskbarDa|ShellFeedsTaskbarViewMode)\b')
if($taskbar.Count -lt 6 -or @($taskbar|Where-Object {!$_.Quality.Blocked -or $_.Quality.CategoryCode -ne 'taskbar-settings'}).Count){throw 'Protected taskbar target or alias not gated'}
foreach ($tweak in $blocked) {
    $result = Invoke-TGFApply -Tweak $tweak -DryRun -Force
    if ($result.Success -or $result.Reason -ne 'Blocked') { throw "Blocked action accepted $($tweak.Id)" }
}
$script:log = @()
function Add-Content {
    [CmdletBinding()]param($LiteralPath,$Value,$Encoding)
    $script:log += $Value
}
$TGFChangeSession = [guid]::NewGuid().ToString('N')
foreach ($id in 'one','two') {
    $entry = [JournalEntry]::new()
    $entry.Action = 'Apply'
    $entry.Timestamp = Get-Date
    $entry.Success = $true
    $entry.TweakId = $id
    Write-TGFJournal $entry
}
$batch=ConvertFrom-TGFSessionJournal -Lines $script:log
if (-not $batch.Success -or $batch.SessionId -ne $TGFChangeSession -or ($batch.Ids -join ',') -ne 'two,one') { throw 'Recorded session cannot be reversed together' }
"PASS $($modules.Count) module descriptors, $($blocked.Count) blocked dry runs, journal reverse order"
