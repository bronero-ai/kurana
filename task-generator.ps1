# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$ErrorActionPreference='Stop'
$mod1=Join-Path $PSScriptRoot '..\modules\common.psm1'; $mod2='C:\TvojeHnizdo\modules\common.psm1'
if(Test-Path $mod1){ Import-Module $mod1 -Force } elseif(Test-Path $mod2){ Import-Module $mod2 -Force } else { throw 'common.psm1 nenalezen' }

$Global:ROOT='C:\TvojeHnizdo'; $Global:LOGS=Join-Path $Global:ROOT 'Logs'; $Global:VAULT='C:\TvojeHnizdo\Vault'
Ensure-Path $Global:LOGS; $Global:LogFile=Join-Path $Global:LOGS ('tasks_'+(Get-Date -Format 'yyyyMMdd')+'.log')
Write-Log 'Task generator tick'

# 1) Získej návrhy úkolů z backendu
try{
  $resp = Invoke-RestMethod -Method GET -UseBasicParsing -Uri 'http://localhost:8765/cron/generate' -TimeoutSec 120
  if(-not $resp.ok){ Write-Log 'Backend generator vrátil ok=false' 'WARN'; exit }
  $tasks = $resp.tasks
  Write-Log ("Vygenerováno úkolů: " + $tasks.Count)
}catch{
  Write-Log ('Chyba volání backendu: ' + $_.Exception.Message) 'ERROR'
  exit
}

# 2) Připrav Notion cílovou DB
$token = Get-VaultValue -Name 'notion_token' -VaultPath $Global:VAULT
$db = Get-VaultValue -Name 'notion_db_tasks' -VaultPath $Global:VAULT
if(-not $db){ $db = Get-VaultValue -Name 'notion_db_status' -VaultPath $Global:VAULT } # fallback

if([string]::IsNullOrWhiteSpace($token) -or [string]::IsNullOrWhiteSpace($db)){
  Write-Log 'Chybí notion_token nebo DB id.' 'WARN'
  exit
}

$hdr=@{'Authorization'=\"Bearer $token\";'Content-Type'='application/json';'Notion-Version'='2022-06-28'}

# 3) Zapiš každý úkol jako stránku do Notion
foreach($t in $tasks){
  try{
    $title = $t.title; if(-not $title){ continue }
    $agentName = if($t.agent){ $t.agent } else { 'Ops' }
    $prio = if($t.priority){ $t.priority } else { 'Medium' }
    $notes = if($t.notes){ $t.notes } else { '' }

    $body = @{
      parent = @{ database_id = $db }
      properties = @{
        Name     = @{ title = @(@{ text = @{ content = $title } }) }
        Agent    = @{ select = @{ name = $agentName } }
        Priority = @{ select = @{ name = $prio } }
        Status   = @{ select = @{ name = 'Waiting' } }
        Notes    = @{ rich_text = @(@{ text = @{ content = $notes } }) }
        Source   = @{ select = @{ name = 'AutoGen' } }
      }
    } | ConvertTo-Json -Depth 6

    Invoke-RestMethod -Method POST -Uri 'https://api.notion.com/v1/pages' -Headers $hdr -Body $body -UseBasicParsing | Out-Null
    Write-Log ('Zapsán úkol: ' + $title)
  }catch{
    Write-Log ('Notion zápis selhal: ' + $_.Exception.Message) 'ERROR'
  }
}
Write-Log 'Task generator done.'

