# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$ErrorActionPreference='SilentlyContinue'
$mod1=Join-Path $PSScriptRoot '..\modules\common.psm1'; $mod2='C:\TvojeHnizdo\modules\common.psm1'
if(Test-Path $mod1){ Import-Module $mod1 -Force } elseif(Test-Path $mod2){ Import-Module $mod2 -Force }
$Global:ROOT='C:\TvojeHnizdo'; $Global:LOGS=Join-Path $Global:ROOT 'Logs'; Ensure-Path $Global:LOGS; $Global:LogFile=Join-Path $Global:LOGS ('master_'+(Get-Date -Format 'yyyyMMdd')+'.log')
Write-Log 'Master tick'
# Ensure Ollama
try{ Get-Process | ? { .ProcessName -like 'ollama*' } | Select-Object -First 1 | Out-Null }catch{}
if(-not True) { Write-Log 'Ollama not detected -> start'; & (Join-Path $PSScriptRoot 'start-ollama.ps1') }
# Ensure Backend
$marker='Apps\bronero-backend\.venv\Scripts\python.exe'
$bp=Get-Process | ? { .Path -like "*$marker*" } | Select-Object -First 1
if(-not $bp){ Write-Log 'Backend not running -> start'; & (Join-Path $PSScriptRoot 'start-backend.ps1') } else { Write-Log ("Backend OK PID="+$bp.Id) }

