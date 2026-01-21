# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$root="C:\TvojeHnizdo"; $vault=Join-Path $root "Vault"; $logs=Join-Path $vault "Logs"; $reports=Join-Path $vault "Reports"; $tok=Join-Path $vault "Tokens\FakturoidToken.txt"
New-Item $logs,$reports -ItemType Directory -Force | Out-Null
$log=Join-Path $logs ("finance_{0}.log" -f (Get-Date -Format "yyyyMMdd"))
$hasToken = Test-Path $tok
"[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Finance heartbeat; token=$hasToken" | Add-Content $log
# demo: CSV cashflow snapshot (bez volání API)
$csv=Join-Path $reports "cashflow_snapshot.csv"
if(!(Test-Path $csv)){ "date,amount,desc`n$(Get-Date -Format yyyy-MM-dd),0,init" | Out-File $csv -Encoding UTF8 }

