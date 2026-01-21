# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$root="C:\TvojeHnizdo"; $vault=Join-Path $root "Vault"; $logs=Join-Path $vault "Logs"
New-Item $logs -ItemType Directory -Force | Out-Null
$log=Join-Path $logs ("watchdog_{0}.log" -f (Get-Date -Format "yyyyMMdd"))
"[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Watchdog ok" | Add-Content $log

