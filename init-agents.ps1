# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
# init-agents.ps1 v3 — PS7-safe, bez here-string kouzel
$ErrorActionPreference = "Stop"

$agents = "C:\TvojeHnizdo\Agents"
$pw = (Get-Command pwsh.exe -ErrorAction SilentlyContinue).Source
if (-not $pw) { $pw = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" }

# seznam agentů
$list = @(
  "builder-agent.ps1",
  "finance-agent.ps1",
  "notion-sync.ps1",
  "opportunity-scanner.ps1",
  "eshop-agent.ps1",
  "watchdog.ps1",
  "vast-optional.ps1"  # volitelný, pokud není token, jen napíše "skipped"
)

foreach ($f in $list) {
  $p = Join-Path $agents $f
  if (Test-Path $p) {
    # 1) okamžitý jednorázový běh (skryté okno)
    Start-Process -FilePath $pw -ArgumentList @("-NoProfile","-ExecutionPolicy","Bypass","-File","`"$p`"") -WindowStyle Hidden

    # 2) plánovač (1× za hodinu)
    $tn = "TH_" + ( [IO.Path]::GetFileNameWithoutExtension($f) -replace '[^A-Za-z0-9_-]','_' )
    $tr = "`"$pw`" -NoProfile -ExecutionPolicy Bypass -File `"$p`""
    schtasks /Create /TN $tn /TR $tr /SC HOURLY /F | Out-Null
  }
}

Write-Host "Agenti spuštěni a naplánováni (HOURLY)." -ForegroundColor Green

