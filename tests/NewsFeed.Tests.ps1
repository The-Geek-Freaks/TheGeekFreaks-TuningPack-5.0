$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\NewsFeed.ps1')
$r=Get-TGFNewsFeed -Language en
if(!$r.Success -or $r.Source -ne 'bundled' -or !$r.Items.Count -or !$r.Items[0].Title -or !$r.Items[0].Body){throw 'Offline feed failed'}
$s=ConvertTo-TGFNewsPlainText '<p>Hello &amp; welcome</p><script>bad()</script><b>World</b>'
if($s -match 'bad|<|>' -or $s -notmatch 'Hello & welcome' -or $s -notmatch 'World'){throw 'HTML sanitization failed'}
'PASS offline localized feed and text sanitization'
function Invoke-TGFNewsFetch {return '[{"date":"2026-01-01","link":"https://thegeekfreaks.de/a","title":{"rendered":"Grün &amp; gut"},"excerpt":{"rendered":"<p>Text</p><script>bad()</script>"}}]'}
$r=Get-TGFNewsFeed -Language de -Online
if(!$r.Success -or $r.Source -ne 'online' -or $r.Items[0].Title -ne 'Grün & gut' -or $r.Items[0].Body -match 'bad' -or $r.Items[0].Link -ne 'https://thegeekfreaks.de/a'){throw 'Mock online parsing failed'}
function Invoke-TGFNewsFetch {return '[{"title":{"rendered":"One"}},{"title":{"rendered":"Two"},"link":"https://outside.invalid/"}]'}
$r=Get-TGFNewsFeed -Language en -Online
if($r.Items.Count -ne 2 -or $r.Items[1].Title -cne 'Two' -or $r.Items[1].Link){throw 'Array flattening or host allowlist'}
function Invoke-TGFNewsFetch {throw 'offline'}
$r=Get-TGFNewsFeed -Language de -Online
if(!$r.Success -or $r.Source -ne 'bundled' -or !$r.Warning){throw 'Offline fallback failed'}
'PASS mocked online feed and fallback'
