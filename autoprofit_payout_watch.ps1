# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$ErrorActionPreference='SilentlyContinue'
function GH([string]$m){ $f='C:\TvojeHnizdo\Logs\autoprofit_payout_'+(Get-Date -Format 'yyyyMMdd')+'.log'; $s=(Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); Add-Content $f "[] $m" }
$STORE=''; $TOKEN=''
$hdr=@{'X-Shopify-Access-Token'=$TOKEN;'Content-Type'='application/json'}

try{
  # shop.json dává základní stav obchodu; payouts přes API bývají omezené, ale minimálně zjistíme, zda je Payments aktivní
  $shop = Invoke-RestMethod -Method GET -Uri "https://$STORE/admin/api/2024-10/shop.json" -Headers $hdr -UseBasicParsing
  GH ("Shop: " + $shop.shop.name + " | currency " + $shop.shop.primary_locale)

  # Payments settings (ne všude dostupné; některé informace jsou v shop.json > enabled_presentment_currencies)
  $pay = Invoke-RestMethod -Method GET -Uri "https://$STORE/admin/api/2024-10/shopify_payments/balance.json" -Headers $hdr -UseBasicParsing
  GH ("Payments balance OK (endpoint dostupný)")

} catch {
  GH ("Payments endpoint nedostupný nebo práva chybí - zkontroluj, že je aktivní Shopify Payments/GoPay a propojený bankovní účet.")
}

