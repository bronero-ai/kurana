# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$ts = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
"$ts [] OK - stub run"
