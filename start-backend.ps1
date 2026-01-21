# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$ErrorActionPreference='Stop'
$mod1 = Join-Path $PSScriptRoot '..\modules\common.psm1'
$mod2 = 'C:\TvojeHnizdo\modules\common.psm1'
if(Test-Path $mod1){ Import-Module $mod1 -Force } elseif(Test-Path $mod2){ Import-Module $mod2 -Force } else { throw 'common.psm1 nenalezen' }
$Global:ROOT='C:\TvojeHnizdo'; $Global:APPROOT=Join-Path $Global:ROOT 'Apps\bronero-backend'; $Global:LOGS=Join-Path $Global:ROOT 'Logs'
Ensure-Path $Global:LOGS; $Global:LogFile=Join-Path $Global:LOGS ('backend_'+(Get-Date -Format 'yyyyMMdd')+'.log')
Write-Log 'Starting backend (Flask+Waitress)...'
$python=Ensure-Python; $venv=Join-Path $Global:APPROOT '.venv'; $py=Join-Path $venv 'Scripts\python.exe'
if(!(Test-Path $py)){ $venv=Ensure-Venv -PythonExe $python -AppRoot $Global:APPROOT; $req=Join-Path $Global:APPROOT 'requirements.txt'; Pip-Install -VenvPath $venv -Requirements $req; $py=Join-Path $venv 'Scripts\python.exe' }
$app=Join-Path $Global:APPROOT 'app.py'
Start-Process -FilePath $py -ArgumentList $app -WindowStyle Hidden | Out-Null
Write-Log 'Backend started.'

