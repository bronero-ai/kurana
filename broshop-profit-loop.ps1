# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param(
  [string]$VaultPath = "C:\TvojeHnizdo\Vault",
  [string]$LogPath   = "C:\TvojeHnizdo\Logs\broshop-profit-loop.log"
)
$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
function Log($m){ $ts = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss"); "$ts  $m" | Tee-Object -FilePath $LogPath -Append }
function ReadJson($file){ if(Test-Path $file){ Get-Content $file -Raw | ConvertFrom-Json } }

# === 1) Načtení přístupů (zero-touch) ==========================================
$shopifyCfg = ReadJson (Join-Path $VaultPath 'shopify.json')   # { "store":"rcbfp1-vz", "admin_token":"shpat_xxx" }
$allegroCfg = ReadJson (Join-Path $VaultPath 'allegro.json')   # { "client_id":"", "client_secret":"", "access_token":"", "device_flow":{...} }
$pricingCfg = ReadJson (Join-Path $VaultPath 'pricing.json')   # { "targetMarginPct": 0.18, "undercutPct": 0.03, "shippingCZ": 199 }

if(!$shopifyCfg -or !$shopifyCfg.store -or !$shopifyCfg.admin_token){
  Log " Chybí Shopify přístup (Vault\shopify.json). Otevírám návod."
  $url = "https://help.shopify.com/en/manual/apps/app-personal-information"
  try{ Start-Process "$env:ProgramFiles\Google\Chrome\Application\chrome.exe" $url -ErrorAction SilentlyContinue }catch{}
  exit 2
}

if(!$pricingCfg){ $pricingCfg = @{ targetMarginPct = 0.18; undercutPct = 0.03; shippingCZ = 199 } }

# === 2) Zdroj produktů: Allegro API NEBO lokální CSV fallback ===================
$feed = @()

function Try-Fetch-Allegro(){
  if(!$allegroCfg -or !$allegroCfg.access_token){ return $null }
  try{
    # Pozn.: ukázkový endpoint  v praxi se filtruje dle kategorie/phrases (SDK, OSB, izolace)
    $resp = Invoke-RestMethod -Uri "https://api.allegro.pl/offers/listing?phrase=izolace&limit=20" -Headers @{
      "Authorization"="Bearer $($allegroCfg.access_token)"
      "Accept"="application/vnd.allegro.public.v1+json"
    } -Method GET
    if($resp.items -and $resp.items.promoted){
      return $resp.items.promoted | ForEach-Object {
        [PSCustomObject]@{
          sku       = $_.id
          title     = $_.name
          buyPrice  = [decimal]($_.sellingMode?.price?.amount)
          currency  = $_.sellingMode?.price?.currency
          image     = $_.images?[0]?.url
          vendor    = "Allegro"
        }
      }
    }
  }catch{ Log " Allegro fetch selhal: $($_.Exception.Message)" }
  return $null
}

$al = Try-Fetch-Allegro
if($al -and $al.Count){ $feed = $al; Log " Načteno z Allegro: $($feed.Count) produktů" }
else{
  $csvPath = Join-Path $VaultPath "feeds\izolace.csv"
  if(Test-Path $csvPath){
    $csv = Import-Csv $csvPath
    $feed = $csv | ForEach-Object {
      [PSCustomObject]@{
        sku       = $_.sku
        title     = $_.title
        buyPrice  = [decimal]$_.buyPrice
        currency  = $_.currency
        image     = $_.image
        vendor    = "CSV"
      }
    }
    Log " Načteno z CSV: $($feed.Count) produktů ($csvPath)"
  } else {
    Log " Není dostupný zdroj produktů (Allegro token ani CSV)."
    exit 3
  }
}

# === 3) Ceník / konkurence  jednoduchá strategie ==============================
# Základ: prodejní cena = (nákup + doprava) / (1 - margin) a pak podstřelit konkurenci o undercutPct
# (Konkurenci lze doplnit vlastní funkcí  zde defaultně jen margin + shipping.)
function Compute-PriceCZ([decimal]$buy,[decimal]$ship,[decimal]$margin,[decimal]$undercut){
  $base = ($buy + $ship) / (1 - $margin)
  # zde lze vložit: $competitor = Get-CompetitorPrice $_.title; if($competitor){ $base = [Math]::Min($base, $competitor*(1-$undercut)) }
  [decimal]::Round($base, 0)
}

# === 4) Upload do Shopify ======================================================
$store = $shopifyCfg.store.Trim()
$adminToken = $shopifyCfg.admin_token.Trim()
$apiBase = "https://$store.myshopify.com/admin/api/2024-10"

function Shopify-Create-Product($p){
  $body = @{
    product = @{
      title = $p.title
      vendor = "Broshop"
      product_type = "Izolace"
      status = "active"
      images = @(@{ src = $p.image })
      variants = @(@{
        price = "$($p.sellPrice)"
        sku   = "$($p.sku)"
        inventory_management = "shopify"
        inventory_policy = "deny"
      })
    }
  } | ConvertTo-Json -Depth 6

  try{
    $resp = Invoke-RestMethod -Method Post -Uri "$apiBase/products.json" -Headers @{
      "X-Shopify-Access-Token" = $adminToken
      "Content-Type" = "application/json"
    } -Body $body
    return $resp.product.id
  } catch {
    Log " Shopify create error: $($_.Exception.Message)"
    return $null
  }
}

$uploaded = 0
foreach($item in $feed){
  $buy = if($item.buyPrice){ [decimal]$item.buyPrice } else { 0 }
  if($buy -le 0){ continue }
  $sell = Compute-PriceCZ -buy $buy -ship ([decimal]$pricingCfg.shippingCZ) -margin ([decimal]$pricingCfg.targetMarginPct) -undercut ([decimal]$pricingCfg.undercutPct)
  $obj = [PSCustomObject]@{ title=$item.title; sku=$item.sku; sellPrice=$sell; image=$item.image }
  $id = Shopify-Create-Product $obj
  if($id){ $uploaded++; Log " Nahrán produkt #$id | $($obj.title) | $($obj.sellPrice) Kč" }
}
Log " Hotovo: nahráno $uploaded / $($feed.Count) produktů."
exit 0

