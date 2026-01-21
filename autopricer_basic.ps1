# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param()
$ErrorActionPreference='SilentlyContinue'
function GH([string]$m){ $f='C:\TvojeHnizdo\Logs\autopricer_'+(Get-Date -Format 'yyyyMMdd')+'.log'; $s=(Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); Add-Content $f "[] $m" }
$STORE=''; $TOKEN=''
$hdr=@{'X-Shopify-Access-Token'=$TOKEN;'Content-Type'='application/json'}

# Jednoduché SKU s cílovou marží (doplň později)
$targets = @(
  @{ sku='OSB12'; cost=250; target_margin=0.22 },
  @{ sku='SDK125'; cost=95; target_margin=0.20 }
)

foreach($t in $targets){
  try{
    # Vyhledej varianty dle SKU
    $var = Invoke-RestMethod -Method GET -Uri ("https://$STORE/admin/api/2024-10/variants.json?sku="+[uri]::EscapeDataString($t.sku)) -Headers $hdr -UseBasicParsing
    foreach($v in $var.variants){
      $new = [math]::Round($t.cost / (1-$t.target_margin), 2)
      Invoke-RestMethod -Method PUT -Uri ("https://$STORE/admin/api/2024-10/variants/$($v.id).json") -Headers $hdr -Body (@{variant=@{id=$v.id; price=$new}} | ConvertTo-Json) -UseBasicParsing | Out-Null
      GH ("Přeceňeno SKU=$($t.sku) variant=$($v.id)  cena=$new")
    }
  }catch{ GH ("Autopricer chyba pro SKU "+$t.sku+": "+.Exception.Message) }
}

