#Requires -Version 5.1
# Pure questions and recommendations; this module does not inspect or change Windows.
function Get-TGFGuideLanguageText {
 param([AllowEmptyString()][string]$Text)
 if('TgfLanguage' -as [type]){return [TgfLanguage]::Text($Text)}
 return $Text
}
function Test-TGFGuideEnglish {
 return (('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
}
function Get-TGFGuideProfileText {
 param([string]$Id,[ValidateSet('Name','Goal','Description')][string]$Field)
 $values=@{
  EasyEveryday=@('Einfacher Alltag','Ich möchte weniger Tipps und klarere Dateinamen.','Weniger Windows-Tipps und sichtbare Dateiendungen.')
  EasyGaming=@('Gaming mit Sprachchat','Ich nutze Discord oder Teams beim Spielen.','Spielmodus und gleichbleibende Lautstärke bei Anrufen. Die Aufnahme bleibt verfügbar.')
  EasyClips=@('Aufnehmen und streamen','Ich möchte während einer Aufnahme weniger Störungen.','Weniger Hinweistöne und Tipps. Die Aufnahmefunktion bleibt unverändert.')
  EasyCalls=@('Videokonferenzen','Ich möchte beim Telefonieren den Rest weiter hören.','Die Lautstärke anderer Programme bleibt bei Anrufen erhalten. Hinweistöne sind aus.')
  EasyFiles=@('Dateien sicher sortieren','Ich ziehe und kopiere oft Dateien und Ordner.','Dateitypen und Namenskonflikte werden sichtbar. Dateien lassen sich mit Häkchen auswählen.')
  EasyClicks=@('Weniger Fehlklicks','Ich verschiebe manchmal aus Versehen Dateien.','Ein größerer Ziehabstand und Auswahlkästchen erleichtern das Markieren.')
  EasyPresent=@('Bildschirm teilen','Ich teile meinen Bildschirm bei der Arbeit.','Weniger Spuren zuletzt geöffneter Dateien und weniger Hinweistöne. Kein vollständiger Sichtschutz.')
  EasyLaptop=@('Ruhiger Laptop','Ich möchte weniger Bewegung auf dem Bildschirm.','Reduziert Transparenz und Animationen. Akkulaufzeit und Energieplan bleiben ungeprüft.')
  EasyDesk=@('Mehrere Desktops','Ich trenne Arbeit und Privates mit virtuellen Desktops.','Taskleiste und Fensterwechsel zeigen die Fenster des aktuellen Desktops.')
  EasyPrivacy=@('Weniger Empfehlungen','Ich möchte weniger Werbung und Vorschläge.','Reduziert personalisierte Empfehlungen, Startvorschläge und App-Hinweise.')
  EasyResume=@('Arbeit fortsetzen','Ich öffne oft dieselben Ordner nach der Anmeldung.','Explorer-Fenster nach der Anmeldung wieder öffnen und den vollständigen Pfad zeigen.')
  EasyMultiDisplay=@('Zwei Bildschirme','Ich nutze einen zweiten Monitor.','Auf jedem Monitor eine Taskleiste mit den dort geöffneten Fenstern.')
 }
 if(-not $values.ContainsKey($Id)){throw 'Ungültiges Einsteigerziel.'}
 $index=switch($Field){'Name'{0} 'Goal'{1} 'Description'{2}}
 return Get-TGFGuideLanguageText $values[$Id][$index]
}
function Get-TGFGuideActionText {
 param([string]$Id,[ValidateSet('title','hint')][string]$Field,[string]$Fallback)
 if(-not (Test-TGFGuideEnglish)){return $Fallback}
 $src=Split-Path -Parent $PSScriptRoot
 $data=Get-Content -LiteralPath (Join-Path $src 'config\guided.json') -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
 $property=$data.actions.PSObject.Properties[$Id]
 if(-not $property){return $Fallback}
 $rule=$property.Value;$english=if($Field -eq 'title'){$rule.titleEN}else{$rule.hintEN}
 $original=if($Field -eq 'title'){$rule.title}else{$rule.hint}
 if([string]$original -cne $Fallback -or [string]::IsNullOrWhiteSpace([string]$english)){return $Fallback}
 return [string]$english
}
function Get-TGFGuideReasonText {
 param([string]$Reason)
 $fixed=@('Bereits so eingestellt','Schon im TGF-Protokoll','Auf deiner Windows-Version nicht verfügbar','Konflikt mit einer anderen Einstellung','Sicherung fehlt','Bereit','Kann hier nicht sicher geändert werden','Gesicherter Ausgangswert vorhanden','Ausgangswert oder Sicherung nicht eindeutig lesbar')
 if($Reason -cin $fixed){return Get-TGFGuideLanguageText $Reason}
 return $Reason
}
function Get-TGFGuideQuestions {
 @(
  [pscustomobject]@{Id='stability';Text='Stürzt dein PC ab, zeigt Bluescreens oder hängt er häufig?';Profile='';Reason='Stabilität zuerst prüfen.'}
  [pscustomobject]@{Id='everyday';Text='Möchtest du Dateiendungen wie .pdf und .exe immer sehen?';Profile='EasyEveryday';Reason='Dateiendungen sichtbar machen.'}
  [pscustomobject]@{Id='privacy';Text='Möchtest du weniger personalisierte Empfehlungen in Windows?';Profile='EasyPrivacy';Reason='Weniger personalisierte Empfehlungen.'}
  [pscustomobject]@{Id='motion';Text='Möchtest du Animationen und Transparenzeffekte reduzieren?';Profile='EasyLaptop';Reason='Weniger Animationen und Transparenz.'}
  [pscustomobject]@{Id='gaming';Text='Spielst du mit Sprachchat und möchtest dabei gleichbleibende Lautstärke?';Profile='EasyGaming';Reason='Spielmodus und Lautstärke bei Anrufen prüfen.'}
  [pscustomobject]@{Id='capture';Text='Stören dich Windows-Hinweise während Aufnahmen oder Streams?';Profile='EasyClips';Reason='Weniger Hinweise während Aufnahmen.'}
  [pscustomobject]@{Id='calls';Text='Soll bei Anrufen die Lautstärke anderer Programme erhalten bleiben?';Profile='EasyCalls';Reason='Lautstärke anderer Programme bei Anrufen erhalten.'}
  [pscustomobject]@{Id='files';Text='Möchtest du Dateitypen und Namenskonflikte besser erkennen?';Profile='EasyFiles';Reason='Dateitypen und Namenskonflikte sichtbar machen.'}
  [pscustomobject]@{Id='drag';Text='Verschiebst du Dateien manchmal versehentlich mit der Maus?';Profile='EasyClicks';Reason='Größerer Ziehabstand gegen versehentliches Verschieben.'}
  [pscustomobject]@{Id='resume';Text='Möchtest du Explorer-Fenster nach der Anmeldung wieder öffnen?';Profile='EasyResume';Reason='Explorer-Fenster nach der Anmeldung wieder öffnen.'}
  [pscustomobject]@{Id='present';Text='Teilst du deinen Bildschirm und möchtest weniger Spuren zuletzt geöffneter Dateien?';Profile='EasyPresent';Reason='Weniger sichtbare Spuren zuletzt geöffneter Dateien.'}
  [pscustomobject]@{Id='desktops';Text='Nutzt du virtuelle Desktops und möchtest deren Fenster getrennt sehen?';Profile='EasyDesk';Reason='Fenster und Taskleiste je virtuellem Desktop trennen.'}
  [pscustomobject]@{Id='screens';Text='Nutzt du mehrere Monitore und möchtest auf jedem eine passende Taskleiste?';Profile='EasyMultiDisplay';Reason='Taskleiste für mehrere Bildschirme prüfen.'}
  [pscustomobject]@{Id='tips';Text='Sollen zusätzliche Hinweise und Tipps im Alltag seltener erscheinen?';Profile='EasyEveryday';Reason='Zusätzliche Windows-Tipps reduzieren.'}
  [pscustomobject]@{Id='suggestions';Text='Stören dich App-Vorschläge im Startmenü?';Profile='EasyPrivacy';Reason='App-Vorschläge und personalisierte Hinweise reduzieren.'}
 ) | ForEach-Object { $_.Text=Get-TGFGuideLanguageText $_.Text;$_.Reason=Get-TGFGuideLanguageText $_.Reason;$_ }
}
function Get-TGFGuideQuestionRecommendations {
 [CmdletBinding()]param([hashtable]$Answers=@{},[Parameter(Mandatory)][array]$Profiles)
 $questions=@(Get-TGFGuideQuestions)
 if($questions.Count -ne 15 -or @($questions.Id|Sort-Object -Unique).Count -ne 15){throw 'Fragenkatalog ist unvollständig.'}
 $known=@{};foreach($q in $questions){$known[$q.Id]=$q}
 foreach($id in $Answers.Keys){if(-not $known.ContainsKey($id) -or $Answers[$id] -cnotin 'Yes','No','Skip'){throw 'Ungültige Antwort.'}}
 $answered=@($Answers.Keys|Where-Object {$Answers[$_] -in 'Yes','No'}).Count
 if($Answers['stability'] -ceq 'Yes'){return [pscustomobject]@{Route='Problem';Choices=@();Answered=$answered;Message=(Get-TGFGuideLanguageText 'Bei Abstürzen oder Bluescreens zuerst den bestehenden Stabilitätsweg öffnen. Es werden keine Einstellungen verändert.')}}
 $byId=@{};foreach($profile in $Profiles){if($profile.id -and -not $byId.ContainsKey([string]$profile.id)){$byId[[string]$profile.id]=$profile}}
 $matches=@{}
 foreach($q in $questions){
  if($q.Profile -and $Answers[$q.Id] -ceq 'Yes' -and $byId.ContainsKey($q.Profile)){
   if(-not $matches.ContainsKey($q.Profile)){$matches[$q.Profile]=[Collections.Generic.List[string]]::new()}
   $matches[$q.Profile].Add($q.Reason)
  }
 }
 $choices=@(foreach($id in $matches.Keys){$profile=$byId[$id];[pscustomobject]@{Id=$id;Name=(Get-TGFGuideProfileText $id Name);Score=$matches[$id].Count;Reason=($matches[$id] -join ' ');Description=(Get-TGFGuideProfileText $id Description)}})
 $choices=@($choices|Sort-Object @{Expression='Score';Descending=$true},Name)
 $message=if($choices.Count){'Diese vorhandenen Ziele passen zu deinen Ja-Antworten. Wähle eines aus; TGF prüft anschließend die einzelnen Einstellungen.'}else{'Aus deinen Antworten ergibt sich kein eindeutiges Ziel. Du kannst alle vorhandenen Ziele ansehen.'}
 [pscustomobject]@{Route='Recommendations';Choices=$choices;Answered=$answered;Message=(Get-TGFGuideLanguageText $message)}
}