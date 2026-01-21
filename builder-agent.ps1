# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$root="C:\TvojeHnizdo"; $vault=Join-Path $root "Vault"; $logs=Join-Path $vault "Logs"; $docs=Join-Path $vault "Dokumenty"
New-Item $logs,$docs -ItemType Directory -Force | Out-Null
$log=Join-Path $logs ("builder_{0}.log" -f (Get-Date -Format "yyyyMMdd"))
"[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Builder heartbeat" | Add-Content $log
# demo výstup: mini report (HTML) - bezpečné i bez Wordu
$mini = @"
<html><meta charset='utf-8'><body><h3>Builder - heartbeat $(Get-Date)</h3><p>OK</p></body></html>
"@
$path = Join-Path $vault "Reports\builder_heartbeat.html"; $mini | Out-File $path -Encoding UTF8

