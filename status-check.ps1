# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
$root="C:\TvojeHnizdo"
$vault=Join-Path $root "Vault"
$logs=Join-Path $vault "Logs"
$reports=Join-Path $vault "Reports"
$docs=Join-Path $vault "Dokumenty"
$data=Join-Path $vault "Data"
$now=Get-Date -Format "yyyy-MM-dd HH:mm"

function LastFileTime($p){if(Test-Path $p){(Get-ChildItem $p -File | Sort LastWriteTime -Desc | Select -First 1).LastWriteTime}else{$null}}

$rows=@(
  @{Name='Builder Agent';      Path=(Join-Path $logs 'builder_*.log')},
  @{Name='Finance Agent';      Path=(Join-Path $logs 'finance_*.log')},
  @{Name='Notion Sync Agent';  Path=(Join-Path $logs 'notion_sync_*.log')},
  @{Name='Opportunity Scanner';Path=(Join-Path $vault 'Reports\opportunities*.html')},
  @{Name='Eshop Agent';        Path=(Join-Path $data 'eshop_feed.csv')},
  @{Name='Scheduler/Watchdog'; Path=(Join-Path $logs 'watchdog_*.log')}
)

$table=@()
foreach($r in $rows){
  $t=LastFileTime $r.Path
  if($t -and ((Get-Date)-$t).TotalHours -lt 48){$st=' Running'}else{$st=' No recent activity'}
  $table+=[pscustomobject]@{Agent=$r.Name;Status=$st;Last=$t}
}

$tokdir=Join-Path $vault 'Tokens'
$tokens=@('NotionToken.txt','FakturoidToken.txt','CloudflareToken.txt')
$tok=@()
foreach($f in $tokens){
  $p=Join-Path $tokdir $f
  $tok+=[pscustomobject]@{Token=$f;Found=if(Test-Path $p){''}else{''}}
}

Write-Host "===== TVOJE HNÍZDO STATUS ====="
$table | Format-Table -AutoSize
Write-Host "`nTokens:"; $tok | Format-Table -AutoSize

$htmlPath=Join-Path $reports 'status.html'
$h=@()
$h+='<html><head><meta charset="utf-8"><style>body{font-family:Segoe UI;margin:20px}table{border-collapse:collapse}td,th{border:1px solid #ccc;padding:4px 8px}</style></head><body>'
$h+="<h2>TVOJE HNÍZDO - Status report $now</h2><h3>Agenti</h3><table><tr><th>Agent</th><th>Stav</th><th>Poslední aktivita</th></tr>"
foreach($r in $table){$h+="<tr><td>$($r.Agent)</td><td>$($r.Status)</td><td>$($r.Last)</td></tr>"}
$h+="</table><h3>Tokeny</h3><table><tr><th>Soubor</th><th>Stav</th></tr>"
foreach($t in $tok){$h+="<tr><td>$($t.Token)</td><td>$($t.Found)</td></tr>"}
$h+="</table></body></html>"
[IO.File]::WriteAllLines($htmlPath,$h,[Text.Encoding]::UTF8)
Write-Host "`nReport uložen: $htmlPath"

