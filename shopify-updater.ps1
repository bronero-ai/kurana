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
Ensure-Path $Global:LOGS; $Global:LogFile=Join-Path $Global:LOGS ('shopify_'+(Get-Date -Format 'yyyyMMdd')+'.log')
Write-Log 'Shopify updater tick'
$token=Get-VaultValue -Name 'shopify_token_v2' -VaultPath $Global:VAULT; $store=Get-VaultValue -Name 'shopify_store' -VaultPath $Global:VAULT
if(-not $token -or -not $store){ Write-Log 'Missing token/store' 'WARN'; exit }
$hdr=@{'X-Shopify-Access-Token'=$token; 'Content-Type'='application/json'}
try{ $url=\"https://$store/admin/api/2024-10/shop.json\"; $resp=Invoke-RestMethod -Method GET -Uri $url -Headers $hdr -UseBasicParsing; Write-Log (\"Shopify OK: \" + $resp.shop.name) } catch { Write-Log \"Shopify API error: $(.Exception.Message)\" 'ERROR' }

