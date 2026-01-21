# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
# ---- Modules: DOCX, Notion, RAG ----
function TH-OfferDocx { param([double]$m2,[string]$faze,[string]$client="Klient")
  $prices=@{hruba=16800;dokonceni=23500;klic=30100}
  if(-not $prices.ContainsKey($faze)){ return @{ok=$false;error="Použij: hruba|dokonceni|klic"} }
  $c=[math]::Round($m2*$prices[$faze]/100)*100
  $dir="C:\TvojeHnizdo\Vystupy"; New-Item -ItemType Directory -Path $dir -Force|Out-Null
  $path=Join-Path $dir ("Nabidka_{0}_{1}_{2}.docx" -f $faze,$m2,(Get-Date -Format 'yyyyMMdd-HHmm'))
  # Zkus Word COM
  try{
    $word=New-Object -ComObject Word.Application
    $doc=$word.Documents.Add()
    $sel=$word.Selection
    $sel.TypeText("Nabídka  $client"); $sel.TypeParagraph()
    $sel.TypeText("Fáze: $faze"); $sel.TypeParagraph()
    $sel.TypeText(("Plocha: {0} m" -f $m2)); $sel.TypeParagraph()
    $sel.TypeText(("Cena bez DPH: {0:N0} Kč" -f $c)); $sel.TypeParagraph()
    $doc.SaveAs([ref]$path,[ref]16); $doc.Close(0); $word.Quit()
    return @{ok=$true;file=$path;cena_bez_DPH=$c;method="WordCOM"}
  } catch {
    # Minimální OpenXML fallback
    try{
      $tmp=Join-Path $env:TEMP ("docx_"+[guid]::NewGuid())
      New-Item -ItemType Directory -Path $tmp,'_rels','docProps','word' -Force|Out-Null
      Set-Content (Join-Path $tmp '[Content_Types].xml') @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
<Default Extension="xml" ContentType="application/xml"/>
<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>
"@ -Encoding UTF8
      Set-Content (Join-Path $tmp '_rels\.rels') @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>
"@ -Encoding UTF8
      $xml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    <w:p><w:r><w:t>Nabídka  $client</w:t></w:r></w:p>
    <w:p><w:r><w:t>Fáze: $faze</w:t></w:r></w:p>
    <w:p><w:r><w:t>Plocha: $m2 m</w:t></w:r></w:p>
    <w:p><w:r><w:t>Cena bez DPH: $([string]::Format("{0:N0}",$c)) Kč</w:t></w:r></w:p>
  </w:body>
</w:document>
"@
      Set-Content (Join-Path $tmp 'word\document.xml') $xml -Encoding UTF8
      if(Test-Path $path){Remove-Item $path -Force}
      Compress-Archive -Path (Join-Path $tmp '*') -DestinationPath $path
      return @{ok=$true;file=$path;cena_bez_DPH=$c;method="OpenXML-min"}
    }catch{ return @{ok=$false;error=$_.Exception.Message} }
  }
}

function TH-NotionBrief {
  $envPath="C:\TvojeHnizdo\Vault\.env"; if(-not(Test-Path $envPath)){ return @{ok=$false;error=".env nenalezen"} }
  $map=@{}; Get-Content $envPath |? {$_ -match '='} |%{ $k,$v=$_ -split '=',2; $map[$k.Trim()]=$v.Trim() }
  $token=$map.NOTION_TOKEN; if([string]::IsNullOrEmpty($token)){ return @{ok=$false;error="NOTION_TOKEN chybí"} }
  $headers=@{ "Authorization"="Bearer $token"; "Notion-Version"="2022-06-28"; "Content-Type"="application/json" }
  $title="Denní brief " + (Get-Date -Format 'yyyy-MM-dd HH:mm')
  if($map.NOTION_PAGE_ID){
    $body=@{
      parent=@{ type="page_id"; page_id=$map.NOTION_PAGE_ID }
      properties=@{ title=@{ title=@(@{ text=@{ content=$title } }) } }
      children=@(@{ object="block"; type="paragraph"; paragraph=@{ text=@(@{ type="text"; text=@{ content="Auto-brief z AgentHub" } }) } })
    } | ConvertTo-Json -Depth 8
    try{ Invoke-RestMethod -Method Post -Uri "https://api.notion.com/v1/pages" -Headers $headers -Body $body | Out-Null; return @{ok=$true;message="Brief zapsán do Notion PAGE"} }catch{ return @{ok=$false;error=$_.Exception.Message} }
  } elseif($map.NOTION_DB_ID){
    $body=@{ parent=@{ database_id=$map.NOTION_DB_ID }; properties=@{ Name=@{ title=@(@{ text=@{ content=$title } }) } } } | ConvertTo-Json -Depth 8
    try{ Invoke-RestMethod -Method Post -Uri "https://api.notion.com/v1/pages" -Headers $headers -Body $body | Out-Null; return @{ok=$true;message="Brief zapsán do Notion DB"} }catch{ return @{ok=$false;error=$_.Exception.Message} }
  } else { return @{ok=$false;error="Chybí NOTION_PAGE_ID/NOTION_DB_ID"} }
}

function Get-TextFromFile([string]$file){
  $ext=[IO.Path]::GetExtension($file).ToLower()
  switch($ext){
    ".txt" { return (Get-Content $file -Raw) }
    ".md"  { return (Get-Content $file -Raw) }
    ".docx"{
      $tmp=Join-Path $env:TEMP ("docxread_"+[guid]::NewGuid())
      New-Item -ItemType Directory -Path $tmp -Force|Out-Null
      Copy-Item $file (Join-Path $tmp 'doc.zip'); Expand-Archive (Join-Path $tmp 'doc.zip') -DestinationPath $tmp -Force
      $xml=Join-Path $tmp 'word\document.xml'; if(Test-Path $xml){ return (Get-Content $xml -Raw).Replace('<w:t','|').Replace('</w:t>','|') -replace '<[^>]+>','' } else { return "" }
    }
    default { return (Get-Content $file -Raw) }
  }
}
function Get-Embedding([string]$text){
  $envPath="C:\TvojeHnizdo\Vault\.env"; $map=@{}; if(Test-Path $envPath){ Get-Content $envPath |? {$_ -match '='} |%{ $k,$v=$_ -split '=',2; $map[$k.Trim()]=$v.Trim() } }
  $key = if($map.OPENAI_API_KEY){$map.OPENAI_API_KEY}else{ [Environment]::GetEnvironmentVariable("OPENAI_API_KEY","User") }
  if([string]::IsNullOrEmpty($key)){ return $null }
  $body=@{ input=$text; model="text-embedding-3-small" } | ConvertTo-Json -Depth 6
  try{
    $r=Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/embeddings" -Headers @{Authorization="Bearer $key";"Content-Type"="application/json"} -Body $body
    return ,([double[]]$r.data[0].embedding)
  }catch{ return $null }
}
function CosineSim([double[]]$a,[double[]]$b){
  $dot=0; for($i=0;$i -lt $a.Count;$i++){ $dot+=($a[$i]*$b[$i]) }
  $na=[math]::Sqrt(($a|%{$_*$_}|Measure-Object -Sum).Sum); $nb=[math]::Sqrt(($b|%{$_*$_}|Measure-Object -Sum).Sum)
  if($na -eq 0 -or $nb -eq 0){0}else{$dot/($na*$nb)}
}
function TH-EmbedFolder { param([string]$folder)
  if(-not(Test-Path $folder)){ return @{ok=$false;error="Složka neexistuje"} }
  $idx="C:\TvojeHnizdo\AgentHub\rag_index.json"; $index=@()
  Get-ChildItem -Path $folder -Recurse -Include *.txt,*.md,*.docx |%{
    $t=Get-TextFromFile $_.FullName; if([string]::IsNullOrWhiteSpace($t)){return}
    $tShort = if($t.Length -gt 3000){ $t.Substring(0,3000) } else { $t }
    $emb=Get-Embedding $tShort; if($emb){ $index += [ordered]@{file=$_.FullName;text=$tShort;vec=$emb} }
  }
  ($index|ConvertTo-Json -Depth 6) | Out-File $idx -Encoding UTF8
  return @{ok=$true;count=$index.Count;index=$idx}
}
function TH-RagQuery { param([string]$q,[int]$topK=3)
  $idx="C:\TvojeHnizdo\AgentHub\rag_index.json"; if(-not(Test-Path $idx)){ return @{ok=$false;error="Index nenalezen"} }
  $index=Get-Content $idx -Raw | ConvertFrom-Json
  $qvec=Get-Embedding $q; if($null -eq $qvec){ return @{ok=$false;error="Embedding selhal (OPENAI_API_KEY)"} }
  $sc=@(); foreach($i in $index){ $s=CosineSim $qvec $i.vec; $sc+=[ordered]@{score=[math]::Round($s,4);file=$i.file;text=$i.text} }
  $top=$sc|Sort-Object score -Descending|Select-Object -First $topK
  return @{ok=$true;results=$top}
}

