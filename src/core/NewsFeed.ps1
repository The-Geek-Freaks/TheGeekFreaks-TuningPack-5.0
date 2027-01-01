#Requires -Version 5.1
function ConvertTo-TGFNewsPlainText {
 param([string]$Text)
 if(!$Text){return ''}
 $s=[regex]::Replace($Text,'(?is)<(script|style|iframe)\b[^>]*>.*?</\1\s*>',' ')
 $s=[regex]::Replace($s,'(?i)<br\s*/?>|</p\s*>',"`n")
 $s=[regex]::Replace($s,'(?s)<[^>]{0,2048}>',' ')
 $s=[Net.WebUtility]::HtmlDecode($s)
 $s=[regex]::Replace($s,'[\x00-\x08\x0b\x0c\x0e-\x1f]','')
 return $s.Trim()
}
function Invoke-TGFNewsFetch {
   $url='https://thegeekfreaks.de/wp-json/wp/v2/posts?per_page=5&_fields=date,link,title,excerpt'
   $req=[Net.HttpWebRequest]::Create($url);$req.Method='GET';$req.AllowAutoRedirect=$false;$req.Timeout=10000;$req.ReadWriteTimeout=10000;$req.Accept='application/json';$req.UserAgent='TGF-Tuning-Pack/5.0.1'
   $response=$req.GetResponse()
   try{
    if([int]$response.StatusCode -ne 200 -or $response.ContentType -notmatch '^application/json(?:\s*;|$)' -or $response.ContentLength -gt 524288){throw 'Invalid news response.'}
    $stream=$response.GetResponseStream();$memory=[IO.MemoryStream]::new()
    try{$buffer=New-Object byte[] 8192;while(($n=$stream.Read($buffer,0,$buffer.Length)) -gt 0){if($memory.Length+$n -gt 524288){throw 'News response too large.'};$memory.Write($buffer,0,$n)};$content=[Text.UTF8Encoding]::new($false,$true).GetString($memory.ToArray())}finally{$stream.Dispose();$memory.Dispose()}
   }finally{$response.Dispose()}
   return $content
}
function Get-TGFNewsFeed {
 [CmdletBinding()]param([ValidateSet('de','en')][string]$Language='de',[switch]$Online)
 $source='bundled';$warning='';$date='';$items=@()
 if($Online){
  try{
   $content=Invoke-TGFNewsFetch
   $posts=ConvertFrom-Json -InputObject $content -ErrorAction Stop
   if(!$content.TrimStart().StartsWith('[') -or !$posts -or @($posts).Count -gt 5){throw 'Unexpected article list.'}
   foreach($post in $posts){
    $link='';$uri=$null
    if([uri]::TryCreate([string]$post.link,[UriKind]::Absolute,[ref]$uri) -and $uri.Scheme -ceq 'https' -and $uri.IsDefaultPort -and !$uri.UserInfo -and $uri.Host -in 'thegeekfreaks.de','www.thegeekfreaks.de'){$link=$uri.AbsoluteUri}
    $title=ConvertTo-TGFNewsPlainText ([string]$post.title.rendered);$body=ConvertTo-TGFNewsPlainText ([string]$post.excerpt.rendered)
    if(!$title -or $title.Length -gt 300 -or $body.Length -gt 10000){throw 'Invalid news item.'}
    $items += [pscustomobject]@{Title=$title;Body=$body;Date=[string]$post.date;Link=$link}
   }
   $source='online';$date=[DateTimeOffset]::UtcNow.ToString('o')
   if($Language -eq 'en'){$warning='The official feed may contain German articles.'}
   return @{Success=$true;Source=$source;Date=$date;Items=@($items);Warning=$warning}
  }catch{$warning=if($Language -eq 'en'){'Online news unavailable; showing bundled news.'}else{'Online-News nicht verfügbar; gebündelte News werden angezeigt.'}}
 }
 try {
  $path=Join-Path (Split-Path -Parent $PSScriptRoot) 'data\news\news.json';$f=Get-Item -LiteralPath $path -Force -ErrorAction Stop
  if($f.Length -gt 524288 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid bundled news file.'}
  $data=@(Get-Content -LiteralPath $path -Encoding UTF8 -Raw|ConvertFrom-Json -ErrorAction Stop)
  foreach($post in $data|Select-Object -First 30){
   $title=if($Language -eq 'en' -and $post.titleEN){$post.titleEN}elseif($Language -eq 'de' -and $post.titleDE){$post.titleDE}else{$post.title}
   $body=if($Language -eq 'en' -and $post.contentEN){$post.contentEN}else{$post.content}
   $items += [pscustomobject]@{Title=(ConvertTo-TGFNewsPlainText ([string]$title));Body=(ConvertTo-TGFNewsPlainText ([string]$body));Date=[string]$post.date;Link=''}
  }
  return @{Success=$true;Source=$source;Date=$f.LastWriteTimeUtc.ToString('o');Items=@($items);Warning=$warning}
 }catch{return @{Success=$false;Source='none';Date='';Items=@();Warning=if($Language -eq 'en'){'Bundled news unavailable.'}else{'Gebündelte News nicht verfügbar.'}}}
}
