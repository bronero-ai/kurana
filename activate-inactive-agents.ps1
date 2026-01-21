# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param(
  [string]$VaultPath = "C:\TvojeHnizdo\Vault",
  [string]$LogPath   = "C:\TvojeHnizdo\Logs\activate-inactive-agents.log"
)
$ErrorActionPreference = "Stop"
function Log($m){ $ts=(Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); "$ts  $m" | Tee-Object -FilePath $LogPath -Append }

# Očekává Vault\vps.json: { "host":"1.2.3.4", "user":"root"|"ubuntu", "ssh_key":"C:\\TvojeHnizdo\\Vault\\ssh\\id_rsa" }
$vps = $null
try{ $vps = Get-Content (Join-Path $VaultPath 'vps.json') -Raw | ConvertFrom-Json }catch{}
if(!$vps -or !$vps.host){
  Log " Chybí Vault\\vps.json (host/user/ssh_key). Nelze pokračovat."
  exit 2
}
if(!$vps.user){ $vps | Add-Member -NotePropertyName user -NotePropertyValue 'root' }

$sshKey = $vps.ssh_key
if(!$sshKey -or !(Test-Path $sshKey)){ Log " SSH klíč nenalezen  zkusím agent/bez klíče."; $sshKey = $null }

# Kandidáti názvů timerů/služeb
$targets = @(
  @{ name='ProfitAgent';       timers=@('th-profit-agent.timer','profit-agent.timer');       services=@('th-profit-agent.service','profit-agent.service') },
  @{ name='SelfHealSupervisor';timers=@('th-self-heal-supervisor.timer','self-heal-supervisor.timer'); services=@('th-self-heal-supervisor.service','self-heal-supervisor.service') },
  @{ name='AIScheduler';       timers=@('th-ai-scheduler.timer','ai-scheduler.timer');       services=@('th-ai-scheduler.service','ai-scheduler.service') }
)

function SSH($cmd){
  $base = @('ssh','-o','StrictHostKeyChecking=no',"$($vps.user)@$($vps.host)","$cmd")
  if($sshKey){ $base = @('ssh','-i',"$sshKey",'-o','StrictHostKeyChecking=no',"$($vps.user)@$($vps.host)","$cmd") }
  & $base
}

Log " Připojuji se na $($vps.user)@$($vps.host) "
try{ SSH "echo 'ok' >/dev/null" }catch{ Log " SSH spojení selhalo: $($_.Exception.Message)"; exit 3 }

foreach($t in $targets){
  $foundTimer = $null; $foundSvc = $null

  # Najdi existující jednotku
  $listTimers = SSH "systemctl list-timers --all --no-pager --no-legend | awk '{print \$1}'"
  foreach($cand in $t.timers){ if($listTimers -match [regex]::Escape($cand)){ $foundTimer = $cand; break } }

  if(-not $foundTimer){
    # zkus najít službu a timer povolit, pokud existuje v systému
    foreach($svc in $t.services){
      $exists = SSH "systemctl status $svc >/dev/null 2>&1; echo \$?"
      if($exists.Trim() -eq '0'){ $foundSvc = $svc; break }
    }
    if($foundSvc){
      # Vytvoř timer podle služby (pokud timer neexistuje)
      $timerName = ($t.timers[0])
      SSH "printf '[Unit]\nDescription=$($t.name) timer\n\n[Timer]\nOnBootSec=2min\nOnUnitActiveSec=15min\n\n[Install]\nWantedBy=timers.target\n' | tee /etc/systemd/system/$timerName >/dev/null"
      SSH "systemctl daemon-reload && systemctl enable --now $timerName"
      $foundTimer = $timerName
    }
  }

  if($foundTimer){
    SSH "systemctl enable --now $foundTimer"
    Log " Aktivován timer: $foundTimer ($($t.name))"
  } else {
    # Poslední pokus: povolit službu, i kdyby bez timeru (běh kontinuálně)
    foreach($svc in $t.services){
      $exists = SSH "systemctl status $svc >/dev/null 2>&1; echo \$?"
      if($exists.Trim() -eq '0'){
        SSH "systemctl enable --now $svc"
        Log " Spuštěna služba: $svc (bez nalezeného timeru)"
        break
      }
    }
    if(-not $foundTimer -and -not $foundSvc){
      Log " Nenalezeny jednotky pro $($t.name). Zkontroluj instalaci agenta na VPS: /opt/empire/agents/"
    }
  }
}

# Shrnutí statusu
$summary = SSH "systemctl list-timers --all --no-pager | egrep 'th-|profit|self-heal|ai-scheduler' || true"
Log " Stav timerů po zásahu:$([Environment]::NewLine)$summary"
exit 0

