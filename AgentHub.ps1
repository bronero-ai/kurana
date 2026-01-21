# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param([int]$Port=8787)
$ErrorActionPreference="SilentlyContinue"

function Read-Body { param($ctx)
  $sr = New-Object IO.StreamReader($ctx.Request.InputStream,[Text.Encoding]::UTF8)
  $b=$sr.ReadToEnd(); $sr.Close()
  if($b){ ConvertFrom-Json -InputObject $b } else { $null }
}
function Write-Json { param($ctx,$obj,$code=200)
  $bytes=[Text.Encoding]::UTF8.GetBytes(($obj|ConvertTo-Json -Depth 6))
  $ctx.Response.StatusCode=$code; $ctx.Response.ContentType="application/json"
  $ctx.Response.OutputStream.Write($bytes,0,$bytes.Length); $ctx.Response.OutputStream.Close()
}
function Log { param($m)
  $ts=(Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
  "$ts $m" | Out-File -FilePath "C:\TvojeHnizdo\AgentHub\logs\agenthub.log" -Append -Encoding UTF8
}

function TH-CheckTokens {
  $v="C:\TvojeHnizdo\Vault"; $vt=Join-Path $v "Tokens"
  $paths=@($v,$vt) | Where-Object { Test-Path $_ }
  $patterns="OPENAI","NOTION","CLOUDFLARE","VERCEL","RAILWAY","TWILIO","STRIPE","API","TOKEN","KEY"
  $found=@()
  foreach($p in $paths){
    Get-ChildItem -Path $p -Recurse -Include *.env,*.json,*.txt,*.key | ForEach-Object {
      $file=$_.FullName
      Get-Content $file | ForEach-Object {
        foreach($k in $patterns){ if($_ -match $k){ $found+=@{file=$file;match=$_.Trim()} } }
      }
    }
  }
  if($found.Count -gt 0){
    $log="C:\TvojeHnizdo\AgentHub\logs\tokenscan_{0}.txt" -f (Get-Date -Format "yyyyMMdd-HHmm")
    $found | ForEach-Object { "{0} => {1}" -f $_.file,$_.match } | Out-File $log -Encoding UTF8
    return @{ ok=$true; count=$found.Count; log=$log }
  } else { return @{ ok=$false; message="Nic nenalezeno ve Vault/Vault\\Tokens." } }
}

function TH-BackupVault {
  $v="C:\TvojeHnizdo\Vault"; if(-not(Test-Path $v)){ return @{ ok=$false; error="Vault nenalezen." } }
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $zip="C:\TvojeHnizdo\Vystupy\VaultBackup_{0}.zip" -f (Get-Date -Format "yyyyMMdd-HHmm")
  New-Item -ItemType Directory -Path "C:\TvojeHnizdo\Vystupy" -Force | Out-Null
  if(Test-Path $zip){ Remove-Item $zip -Force }
  [IO.Compression.ZipFile]::CreateFromDirectory($v,$zip)
  return @{ ok=$true; zip=$zip }
}

function TH-DailyReport {
  $cpu=(Get-CimInstance Win32_Processor|Measure-Object -Property LoadPercentage -Average).Average
  $mem=Get-CimInstance Win32_OperatingSystem
  $free=[math]::Round(($mem.FreePhysicalMemory/1MB),2); $total=[math]::Round(($mem.TotalVisibleMemorySize/1MB),2)
  $disks=Get-PSDrive -PSProvider FileSystem | select Name,@{n='FreeGB';e={[math]::Round($_.Free/1GB,1)}},@{n='TotalGB';e={[math]::Round(($_.Used/1GB+$_.Free/1GB),1)}}
  $dir="C:\TvojeHnizdo\Reports"; New-Item -ItemType Directory -Path $dir -Force|Out-Null
  $f=Join-Path $dir ("Report_{0}.txt" -f (Get-Date -Format "yyyyMMdd-HHmm"))
  "# Report $(Get-Date -Format 'yyyy-MM-dd HH:mm')" |Out-File $f -Encoding UTF8
  "CPU: {0:N0}%%" -f $cpu |Out-File $f -Append
  "RAM volná: {0}/{1} GB" -f $free,$total |Out-File $f -Append
  "Disks:" |Out-File $f -Append
  $disks |%{ (" - {0}: {1}/{2} GB volné" -f $_.Name,$_.FreeGB,$_.TotalGB) |Out-File $f -Append }
  return @{ ok=$true; report=$f }
}

function TH-Offer { param([double]$m2,[string]$faze)
  $p=@{hruba=16800;dokonceni=23500;klic=30100}; if(-not $p.ContainsKey($faze)){ return @{ ok=$false;error="Použij: hruba|dokonceni|klic" } }
  $c=[math]::Round($m2*$p[$faze]/100)*100
  New-Item -ItemType Directory -Path "C:\TvojeHnizdo\Vystupy" -Force|Out-Null
  $f="C:\TvojeHnizdo\Vystupy\Nabidka_{0}_{1}_{2}.txt" -f $faze,$m2,(Get-Date -Format 'yyyyMMdd-HHmm')
  ("Nabídka  {0} m, fáze: {1}`r`nCena bez DPH: {2} Kč" -f $m2,$faze,$c) | Out-File $f -Encoding UTF8
  return @{ ok=$true; file=$f; cena_bez_DPH=$c }
}

$TOOLS=@{ tools=@(
  @{ name="check_tokens"; parameters=@{type="object";properties=@{};required=@()} },
  @{ name="backup_vault"; parameters=@{type="object";properties=@{};required=@()} },
  @{ name="daily_report"; parameters=@{type="object";properties=@{};required=@()} },
  @{ name="offer_calc";   parameters=@{type="object";properties=@{ m2=@{type="number"}; faze=@{type="string"} }; required=@("m2","faze")} }
) }

Add-Type -AssemblyName System.Net.HttpListener
$listener=New-Object System.Net.HttpListener
$prefix="http://127.0.0.1:$Port/"; $listener.Prefixes.Add($prefix)
$listener.Start()
Write-Host " AgentHub listening on $prefix" -ForegroundColor Green
Log "Listening on $prefix"

while($true){
  $ctx=$listener.GetContext()
  $path=$ctx.Request.Url.AbsolutePath.ToLower()
  if($path -eq "/" -or $path -eq "/health"){ Write-Json $ctx @{ok=$true;service="AgentHub";port=$Port}; continue }
  if($path -eq "/tools" -or $path -eq "/tools.json"){ Write-Json $ctx $TOOLS; continue }
  if($path -eq "/invoke"){
    $b=Read-Body $ctx; $n=$b.name; $a=$b.arguments; $r=$null
    switch($n){
      "check_tokens" { $r=TH-CheckTokens }
      "backup_vault" { $r=TH-BackupVault }
      "daily_report" { $r=TH-DailyReport }
      "offer_calc"   { $r=TH-Offer -m2 $a.m2 -faze $a.faze }
      default        { $r=@{ ok=$false; error="Unknown tool" } }
    }
    Write-Json $ctx $r; continue
  }
  Write-Json $ctx @{ ok=$false; error="Unknown endpoint" } 404
}

