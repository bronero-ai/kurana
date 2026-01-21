# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$root="C:\TvojeHnizdo"; $vault=Join-Path $root "Vault"; $logs=Join-Path $vault "Logs"; $api=Join-Path $vault "Tokens\VastApiKey.txt"
New-Item $logs -ItemType Directory -Force | Out-Null
$log=Join-Path $logs ("vast_{0}.log" -f (Get-Date -Format "yyyyMMdd"))
if(Test-Path $api){
  "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Vast enabled (token found) - zde by se spustily joby." | Add-Content $log
}else{
  "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Vast skipped (no token)" | Add-Content $log
}

