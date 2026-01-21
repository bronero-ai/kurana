# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$ErrorActionPreference='SilentlyContinue'
$mod1=Join-Path $PSScriptRoot '..\modules\common.psm1'; $mod2='C:\TvojeHnizdo\modules\common.psm1'
if(Test-Path $mod1){ Import-Module $mod1 -Force } elseif(Test-Path $mod2){ Import-Module $mod2 -Force }
$Global:ROOT='C:\TvojeHnizdo'; $Global:LOGS=Join-Path $Global:ROOT 'Logs'; $Global:VAULT='C:\TvojeHnizdo\Vault'
Ensure-Path $Global:LOGS; $Global:LogFile=Join-Path $Global:LOGS ('notion_'+(Get-Date -Format 'yyyyMMdd')+'.log')
Write-Log 'Notion sync tick'
$token=Get-VaultValue -Name 'notion_token' -VaultPath $Global:VAULT; $db=Get-VaultValue -Name 'notion_db_status' -VaultPath $Global:VAULT
if(-not $token -or -not $db){ Write-Log 'Missing Notion token/db' 'WARN'; exit }
$hdr=@{'Authorization'=\"Bearer $token\";'Content-Type'='application/json';'Notion-Version'='2022-06-28'}
$body=@{ parent=@{ database_id=$db }; properties=@{ Name=@{ title=@(@{ text=@{ content='Heartbeat '+(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') } }) }; Status=@{ select=@{ name='OK' } } } } | ConvertTo-Json -Depth 5
try{ Invoke-RestMethod -Method POST -Uri 'https://api.notion.com/v1/pages' -Headers $hdr -Body $body -UseBasicParsing | Out-Null; Write-Log 'Heartbeat sent' }catch{ Write-Log \"Notion API error: $(.Exception.Message)\" 'ERROR' }

