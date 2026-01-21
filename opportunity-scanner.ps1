# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$root="C:\TvojeHnizdo"; $vault=Join-Path $root "Vault"; $logs=Join-Path $vault "Logs"; $reports=Join-Path $vault "Reports"
New-Item $logs,$reports -ItemType Directory -Force | Out-Null
$log=Join-Path $logs ("opportunity_{0}.log" -f (Get-Date -Format "yyyyMMdd"))
"[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Opportunity heartbeat" | Add-Content $log
$h=@()
$h+='<html><meta charset="utf-8"><body><h3>Quick Wins - auto</h3>'
$h+="<p>$(Get-Date): placeholder seznam bude doplněn po připojení zdrojů.</p></body></html>"
$path=Join-Path $reports ("opportunities_{0}.html" -f (Get-Date -Format "yyyyMMdd"))
[IO.File]::WriteAllLines($path,$h,[Text.Encoding]::UTF8)

