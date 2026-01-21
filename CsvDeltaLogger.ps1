# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param([Parameter(Mandatory=$true)][string]$ReportPath,[string]$ClientId="UNKNOWN",[string]$Note="")
$ErrorActionPreference="Stop"
$logDir="C:\TvojeHnizdo\Logs"
$csv="$logDir\deltas.csv"
$hist="$logDir\delta_history"; New-Item -ItemType Directory -Force -Path $hist | Out-Null

if(!(Test-Path $ReportPath)){ throw "Report not found: $ReportPath" }
$rep = Get-Content $ReportPath -Raw | ConvertFrom-Json
$ts      = $rep.timestamp
$cur     = $rep.delta_quote.currency
$sumBase = [double]$rep.delta_quote.sum_no_vat_base
$sumAfter= [double]$rep.delta_quote.sum_no_vat_after_waste_overhead
$sell    = [double]$rep.delta_quote.sell_price_no_vat
$waste   = [double]$rep.delta_quote.waste_percent
$overh   = [double]$rep.delta_quote.overhead_percent
$margin  = [double]$rep.delta_quote.margin_percent
$items   = ($rep.delta_quote.items | ForEach-Object { "{0}×{1}({2})={3}" -f $_.sku,$_.qty,$_.uom,[math]::Round($_.'line_cost_no_vat',2) }) -join "; "

# záloha JSONu
Copy-Item -Path $ReportPath -Destination (Join-Path $hist ("delta_"+(Get-Date -Format "yyyyMMdd_HHmmss")+".json")) -Force

# zapiš CSV (hlavičku vytvoř jen jednou)
if(!(Test-Path $csv)){ "timestamp,client_id,currency,sum_base,sum_after,sell,waste_pct,overhead_pct,margin_pct,items" | Out-File $csv -Encoding UTF8 }
('"{0}","{1}","{2}",{3},{4},{5},{6},{7},{8},"{9}"' -f $ts,$ClientId,$cur,$sumBase,$sumAfter,$sell,$waste,$overh,$margin,$items) | Add-Content $csv
Write-Host "[ OK ] Delta zapsána do CSV:" $csv -ForegroundColor Green

