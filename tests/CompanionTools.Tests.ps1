#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\CompanionTools.ps1')
$defs=@(Get-TGFCompanionDefinitions)
if($defs.Count -ne 8 -or @($defs.Id|Sort-Object -Unique).Count -ne 8){throw 'Missing tools'}
$script:started=0;$script:hash='A'
function Get-TGFCompanionProof {param($Path) [pscustomobject]@{Path=$Path;Version='1.0';Product='Fixture';Signature='Valid';Publisher='Fixture';Hash=$script:hash}}
function Start-Process {param($FilePath,$WorkingDirectory,$ErrorAction) $script:started++}
$proof=Get-TGFCompanionProof 'C:\fixture\app.exe'
$script:hash='B'
try{Start-TGFCompanion $proof;throw 'Changed file accepted'}catch{if($_.Exception.Message -eq 'Changed file accepted'){throw}}
if($script:started){throw 'Changed file started'}
$script:hash='A';Start-TGFCompanion $proof
if($script:started -ne 1){throw 'Confirmed fixture did not launch'}
$source=Get-Content (Join-Path $root 'src\gui\CompanionTools.ps1') -Raw -Encoding UTF8
$source=$source.Replace('$'+'PSScriptRoot',(''''+(Join-Path $root 'src\gui')+''''))
$needle=' if($SelfTest){try{'
$insert=@'
 if($SelfTest){
  $u.Tools.SelectedIndex=0;$u.Path.Text='C:\fixture\app.exe'
  $u.Preview.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent))
  if(!$u.Launch.IsEnabled -or $u.Output.Text -notmatch 'Fixture'){throw 'Preview unavailable'}
  $u.Path.Text='C:\fixture\other.exe'
  if($u.Launch.IsEnabled -or $state.Proof){throw 'Changed path retained approval'}
  $w.Close();return @{Success=$true}
 }
'@
if(!$source.Contains($needle)){throw 'Missing injection point'}
$source=$source.Replace($needle,$insert+[Environment]::NewLine+$needle)
. ([scriptblock]::Create($source))
foreach($language in 'de','en'){if(!(Show-TGFCompanionTools -Language $language -SelfTest).Success){throw 'WPF self-test failed'}}
if($script:started -ne 1){throw 'WPF self-test started a tool'}
'PASS eight definitions, file conflict, mock start, DE/EN WPF and preview invalidation'
