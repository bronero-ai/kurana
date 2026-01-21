# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$ErrorActionPreference='SilentlyContinue'
$mod1=Join-Path $PSScriptRoot '..\modules\common.psm1'; $mod2='C:\TvojeHnizdo\modules\common.psm1'
if(Test-Path $mod1){ Import-Module $mod1 -Force } elseif(Test-Path $mod2){ Import-Module $mod2 -Force }
$Global:ROOT='C:\TvojeHnizdo'; $Global:LOGS=Join-Path $Global:ROOT 'Logs'; Ensure-Path $Global:LOGS; $Global:LogFile=Join-Path $Global:LOGS ('audit_'+(Get-Date -Format 'yyyyMMdd')+'.log')
Write-Log 'Daily audit start'
try{ (ollama --version) | Out-Null; Write-Log 'Check Ollama: OK' }catch{ Write-Log 'Check Ollama: FAIL' 'ERROR' }
try{ Invoke-RestMethod -UseBasicParsing http://localhost:8765/health | Out-Null; Write-Log 'Check Backend: OK' }catch{ Write-Log 'Check Backend: FAIL' 'ERROR' }
Write-Log 'Daily audit done'

