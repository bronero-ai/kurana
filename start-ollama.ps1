# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$ErrorActionPreference='SilentlyContinue'
$mod1 = Join-Path $PSScriptRoot '..\modules\common.psm1'; $mod2='C:\TvojeHnizdo\modules\common.psm1'
if(Test-Path $mod1){ Import-Module $mod1 -Force } elseif(Test-Path $mod2){ Import-Module $mod2 -Force }
$Global:ROOT='C:\TvojeHnizdo'; $Global:LOGS=Join-Path $Global:ROOT 'Logs'; Ensure-Path $Global:LOGS; $Global:LogFile=Join-Path $Global:LOGS ('ollama_'+(Get-Date -Format 'yyyyMMdd')+'.log')
Write-Log 'Starting Ollama...'
if(Ensure-Ollama){ try{ Start-Process -FilePath "ollama.exe" -ArgumentList "serve" -WindowStyle Hidden | Out-Null; Write-Log 'Ollama serve started.' } catch { Write-Log 'Failed to start ollama serve.' 'ERROR' } }

