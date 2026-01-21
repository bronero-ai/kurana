# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$ErrorActionPreference='Stop'
function GH([string]$m){ $f='C:\TvojeHnizdo\Logs\autoprofit_products_'+(Get-Date -Format 'yyyyMMdd')+'.log'; $s=(Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); Add-Content $f "[] $m" }
$STORE=''; $TOKEN=''
$hdr=@{'X-Shopify-Access-Token'=$TOKEN;'Content-Type'='application/json'}

# Produkty - digitální služba a záloha (3 varianty)
$products = @(
  @{ title='Expresní rozpočet stavby (24-48 h)'; body_html='<p>Rychlý rozpočet: materiál + práce. Doručení PDF do 48 h.</p>'; vendor='Bronero'; product_type='Service'; variants=@(@{price='1500.00'; option1='Základní'}, @{price='3000.00'; option1='Profi'}, @{price='5000.00'; option1='VIP'}); options=@(@{name='Varianta'}) },
  @{ title='Záloha na zakázku / Konzultace'; body_html='<p>Záloha na zakázku nebo konzultace - potvrzení termínu.</p>'; vendor='Bronero'; product_type='Deposit'; variants=@(@{price='1500.00'}, @{price='3000.00'}, @{price='5000.00'}) }
)

foreach($p in $products){
  try{
    $body = @{ product = $p } | ConvertTo-Json -Depth 6
    $resp = Invoke-RestMethod -Method POST -Uri "https://$STORE/admin/api/2024-10/products.json" -Headers $hdr -Body $body -UseBasicParsing
    GH ("Vytvořen produkt: " + $resp.product.title + " (id " + $resp.product.id + ")")
    # Publikuj (viditelnost)
    if(-not $resp.product.published_at){
      Invoke-RestMethod -Method PUT -Uri ("https://$STORE/admin/api/2024-10/products/" + $resp.product.id + ".json") -Headers $hdr -Body (@{product=@{id=$resp.product.id; published_at=(Get-Date).ToString('o')}} | ConvertTo-Json) -UseBasicParsing | Out-Null
      GH ("Publikováno: " + $resp.product.id)
    }
  }catch{ GH ("Chyba produktu: " + $_.Exception.Message) }
}

# Přidej navigaci (menu) - pokud umírá na právech, jen log
try{
  $nav = Invoke-RestMethod -Method GET -Uri "https://$STORE/admin/api/2024-10/menus.json" -Headers $hdr -UseBasicParsing
  # pokud API nepovoluje, přeskoč (na některých obchodech menu API není dostupné)
}catch{ GH "Menu API nedostupné - vytvoř ručně odkaz na nový produkt (Shopify Online Store > Navigation)" }

