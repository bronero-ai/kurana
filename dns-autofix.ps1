# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$ErrorActionPreference='SilentlyContinue'
$mod1=Join-Path $PSScriptRoot '..\modules\common.psm1'; $mod2='C:\TvojeHnizdo\modules\common.psm1'
if(Test-Path $mod1){ Import-Module $mod1 -Force } elseif(Test-Path $mod2){ Import-Module $mod2 -Force }
$Global:ROOT='C:\TvojeHnizdo'; $Global:LOGS=Join-Path $Global:ROOT 'Logs'; $Global:VAULT='C:\TvojeHnizdo\Vault'; $Global:CONFIG='C:\TvojeHnizdo\Config'
Ensure-Path $Global:LOGS; $Global:LogFile=Join-Path $Global:LOGS ('dns_'+(Get-Date -Format 'yyyyMMdd')+'.log')
Write-Log 'DNS AutoFix tick'
$token=Get-VaultValue -Name 'cloudflare_token' -VaultPath $Global:VAULT; $zone=Get-VaultValue -Name 'cloudflare_zone_id' -VaultPath $Global:VAULT
try{ $wanted = (Get-Content -Raw (Join-Path $Global:CONFIG 'settings.json') | ConvertFrom-Json).cloudflare.record } catch { $wanted= }
$public=Get-PublicIP
if(-not $token -or -not $zone -or -not $wanted -or -not $public){ Write-Log 'Missing token/zone/record/publicIP' 'WARN'; exit }
$hdr=@{'Authorization'=\"Bearer $token\";'Content-Type'='application/json'}
try{
  $recUrl=\"https://api.cloudflare.com/client/v4/zones/$zone/dns_records?type=A&name=$wanted\"
  $resp=Invoke-RestMethod -Method GET -Uri $recUrl -Headers $hdr -UseBasicParsing
  $rec=$resp.result | Select-Object -First 1
  if($rec){
    if($rec.content -ne $public){
      Write-Log \"Fixing A $wanted from $($rec.content) -> $public\"
      $body=@{type='A';name=$wanted;content=$public;ttl=120;proxied=True} | ConvertTo-Json -Compress
      $upd=Invoke-RestMethod -Method PUT -Uri (\"https://api.cloudflare.com/client/v4/zones/$zone/dns_records/\"+$rec.id) -Headers $hdr -Body $body -UseBasicParsing
      if($upd.success){ Write-Log 'DNS updated.' } else { Write-Log 'DNS update failed' 'ERROR' }
    } else { Write-Log \"DNS OK ($public)\" }
  } else {
    Write-Log \"Creating A $wanted -> $public\"
    $body=@{type='A';name=$wanted;content=$public;ttl=120;proxied=True} | ConvertTo-Json -Compress
    $crt=Invoke-RestMethod -Method POST -Uri \"https://api.cloudflare.com/client/v4/zones/$zone/dns_records\" -Headers $hdr -Body $body -UseBasicParsing
    if($crt.success){ Write-Log 'DNS created.' } else { Write-Log 'DNS create failed' 'ERROR' }
  }
}catch{ Write-Log \"Cloudflare API error: $(.Exception.Message)\" 'ERROR' }

