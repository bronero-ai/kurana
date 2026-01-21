# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$root="C:\TvojeHnizdo"; $vault=Join-Path $root "Vault"; $logs=Join-Path $vault "Logs"; $data=Join-Path $vault "Data"
New-Item $logs,$data -ItemType Directory -Force | Out-Null
$log=Join-Path $logs ("eshop_{0}.log" -f (Get-Date -Format "yyyyMMdd"))
"[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Eshop heartbeat" | Add-Content $log
$feed=Join-Path $data "eshop_feed.csv"
if(!(Test-Path $feed)){ "sku,name,price,currency`nDEMO-001,Vrut do dřeva 6x120,4.90,CZK" | Out-File $feed -Encoding UTF8 }

