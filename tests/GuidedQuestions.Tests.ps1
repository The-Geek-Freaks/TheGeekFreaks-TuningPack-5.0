#Requires -Version 5.1
# Pure catalog and recommendation tests: no system changes, no benchmarks.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\GuidedQuestions.ps1')
. (Join-Path $root 'core\GuidedSetup.ps1')
function Assert-True($ok,$message){if(-not $ok){throw $message}}
$questions=@(Get-TGFGuideQuestions);$profiles=@(Get-TGFGuideChoices)
Assert-True ($questions.Count -eq 19 -and @($questions.Id|Sort-Object -Unique).Count -eq 19) 'Questions are incomplete or duplicated'
Assert-True (@($questions|Where-Object {$_.Profile -and $_.Profile -notin $profiles.id}).Count -eq 0) 'Question refers to unavailable goal'
Assert-True (@($profiles|Where-Object {$_.guided -ne $true -or $_.riskLevel -ne 'Safe'}).Count -eq 0) 'Unsafe profile appears in guided source'
$r=Get-TGFGuideQuestionRecommendations -Answers @{} -Profiles $profiles
Assert-True ($r.Route -eq 'Recommendations' -and $r.Choices.Count -eq 0 -and $r.Answered -eq 0) 'Skipped questions invented a recommendation'
$r=Get-TGFGuideQuestionRecommendations -Answers @{stability='Yes';gaming='Yes'} -Profiles $profiles
Assert-True ($r.Route -eq 'Problem' -and $r.Choices.Count -eq 0) 'Stability risk did not take priority'
$r=Get-TGFGuideQuestionRecommendations -Answers @{stability='No';everyday='Yes';tips='Yes';gaming='Yes';calls='No'} -Profiles $profiles
Assert-True ($r.Route -eq 'Recommendations' -and $r.Answered -eq 5 -and $r.Choices.Count -eq 2) 'Answer counts or recommended goals wrong'
Assert-True ($r.Choices[0].Id -eq 'EasyEveryday' -and $r.Choices[0].Score -eq 2 -and $r.Choices[0].Reason -match 'Dateiendungen' -and $r.Choices[1].Id -eq 'EasyGaming') 'Recommendations do not explain selected goals'
$r=Get-TGFGuideQuestionRecommendations -Answers @{gaming='Skip';files='No'} -Profiles $profiles
Assert-True ($r.Choices.Count -eq 0 -and $r.Answered -eq 1) 'Skip and No are not treated separately'
$blocked=$false;try{Get-TGFGuideQuestionRecommendations -Answers @{gaming='unexpected'} -Profiles $profiles}catch{$blocked=$true}
Assert-True $blocked 'Unknown answer accepted'
$blocked=$false;try{Get-TGFGuideQuestionRecommendations -Answers @{unknown='Yes'} -Profiles $profiles}catch{$blocked=$true}
Assert-True $blocked 'Unknown question accepted'
$xaml=[xml](Get-Content (Join-Path $root 'gui\GuidedSetup.xaml') -Raw -Encoding UTF8)
foreach($name in 'QuestionStart','Questions','QuestionText','QuestionAnswers','QuestionResults','QuestionList','QuestionSafety','QuestionOther'){
 Assert-True ($xaml.OuterXml -match ('x:Name="'+$name+'"')) "Missing WPF control $name"
}
$dict=Get-Content (Join-Path $root 'i18n\guided.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
$shared=Get-Content (Join-Path $root 'i18n\rollback-fixes.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
foreach($property in $shared.PSObject.Properties){if(!$dict.PSObject.Properties[$property.Name]){$dict|Add-Member -NotePropertyName $property.Name -NotePropertyValue $property.Value}}

$tokens=$null;$parseErrors=$null
[void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'gui\GuidedSetupView.ps1'),[ref]$tokens,[ref]$parseErrors)
Assert-True ($parseErrors.Count -eq 0) 'Guided view did not parse'
for($i=0;$i -lt $tokens.Count-1;$i++){
 if($tokens[$i].Text -eq 'Get-TGFGuideLanguageText' -and $tokens[$i+1].Kind -eq 'StringLiteral'){
  $text=$tokens[$i+1].Value;if(-not $dict.PSObject.Properties[$text]){throw "Missing dynamic translation: $text"}
 }
}
$nodes=$xaml.SelectNodes('//*[@Text or @Content or @Title or @Header]')
foreach($node in $nodes){foreach($attr in 'Text','Content','Title','Header'){$text=$node.GetAttribute($attr);if($text -and $text -notmatch '^\{Binding|^[→↶✓]$' -and -not $dict.PSObject.Properties[$text]){throw "Missing XAML translation: $text"}}}
foreach($question in $questions){foreach($text in @($question.Text,$question.Reason)){if(-not $dict.PSObject.Properties[$text]){throw "Missing question translation: $text"}}}
$settings=Get-TGFGuideSettings
foreach($action in $settings.actions.PSObject.Properties){if(-not $action.Value.titleEN -or -not $action.Value.hintEN){throw "Missing English action text: $($action.Name)"}}
foreach($profile in $profiles){foreach($field in 'Name','Goal','Description'){$text=Get-TGFGuideProfileText $profile.id $field;if(-not $dict.PSObject.Properties[$text]){throw "Missing profile translation: $($profile.id) $field"}}}
Assert-True ((Get-TGFGuideLanguageText 'untrusted text') -ceq 'untrusted text') 'German fallback changed user text'
$translations=@{};foreach($p in $dict.PSObject.Properties){$translations[$p.Name]=[string]$p.Value}
Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
public static class TgfLanguage {
 public static bool English = true; public static string Observed=""; public static int WindowCalls=0;
 public static Dictionary<string,string> Items = new Dictionary<string,string>();
 public static string Text(string text) { string translated; return English && Items.TryGetValue(text,out translated) ? translated : text; }
 public static void TranslateWindow(object window) { WindowCalls++; }
}
"@
foreach($key in $translations.Keys){[TgfLanguage]::Items[$key]=$translations[$key]}
$englishQuestions=@(Get-TGFGuideQuestions)
Assert-True ($englishQuestions.Count -eq 19 -and $englishQuestions[0].Text -eq 'Does your PC crash, show blue screens or frequently freeze?') 'English question failed'
$english=Get-TGFGuideQuestionRecommendations -Answers @{everyday='Yes';stability='No'} -Profiles $profiles
Assert-True ($english.Choices[0].Name -eq 'Everyday essentials' -and $english.Choices[0].Reason -eq 'Show file extensions.') 'English recommendation failed'
$rule=$settings.actions.'TGF-DEB-011'
Assert-True ((Get-TGFGuideActionText 'TGF-DEB-011' 'title' $rule.title) -eq 'Show file extensions') 'English action label failed'
Assert-True ((Get-TGFGuideActionText 'TGF-DEB-011' 'title' 'foreign value') -eq 'foreign value') 'Untrusted text was translated'
$guiPath=Join-Path $root 'gui\GuidedSetupView.ps1'
. $guiPath
$warningDisplay=Get-TGFGuideCommitDisplay -Code 8 -UndoSession $true
Assert-True ($warningDisplay.Finished -and $warningDisplay.Message -match 'backup could not be removed') 'English cleanup warning missing'
$proof=Show-TGFGuidedSetup -SelfTest
Assert-True $proof.Success 'English WPF guided flow failed'
Assert-True ([TgfLanguage]::WindowCalls -eq 1) 'English WPF translation hook not called'
[TgfLanguage]::English=$false
Assert-True ((Get-TGFGuideQuestions)[0].Text -eq 'Stürzt dein PC ab, zeigt Bluescreens oder hängt er häufig?') 'German language switching failed'
'PASS 19 guided questions, skipping, stability priority, explainable safe profile choices and XAML'
