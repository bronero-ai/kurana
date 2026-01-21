# === TH SystemHeader bootstrap ===
try { Import-Module "C:\TvojeHnizdo\System\Modules\SystemHeader.psm1" -Force } catch {}
try { Show-SystemHeader -ScriptPath $PSCommandPath } catch {}
try { Start-THRunLog  -ScriptPath $PSCommandPath } catch {}
# === /TH bootstrap ===
param(
  [Parameter(Mandatory=$true)][string]$ReportPath,
  [string]$ClientId = "UNKNOWN",
  [string]$Note = ""
)
$ErrorActionPreference = "Stop"

# === TokenTools ===
$TokenTools = "C:\TvojeHnizdo\Vault\TokenTools.psm1"
if (!(Test-Path $TokenTools)) { throw "TokenTools.psm1 not found: $TokenTools" }
Import-Module $TokenTools -Force

# === Tokens & headers ===
$NOTION_TOKEN = Get-Token -Name "NOTION_TOKEN"
$DB = Get-Token -Name "NOTION_DELTAS_DB"
if (-not $NOTION_TOKEN) { throw "Chybí NOTION_TOKEN" }
if (-not $DB) { throw "Chybí NOTION_DELTAS_DB" }

$HDR = @{
  "Authorization" = "Bearer $NOTION_TOKEN"
  "Notion-Version" = "2022-06-28"
  "Content-Type"  = "application/json"
}

# === Load report ===
if (!(Test-Path $ReportPath)) { throw "Report not found: $ReportPath" }
$report = Get-Content $ReportPath -Raw | ConvertFrom-Json

# === Helpers ===
function Get-DbSchema($dbId){
  return Invoke-RestMethod -Method GET -Uri ("https://api.notion.com/v1/databases/{0}" -f $dbId) -Headers $HDR -TimeoutSec 60
}
function Ensure-DbProp($dbId, $propName, $type){
  $db = Get-DbSchema $dbId
  if ($db.properties.PSObject.Properties.Name -contains $propName) { return }
  if ($type -eq "title") { throw "DB již title má; nelze vytvořit další." }
  $payload = @{ properties = @{} }
  switch ($type) {
    "date"      { $payload.properties.$propName = @{ date = @{} } }
    "rich_text" { $payload.properties.$propName = @{ rich_text = @{} } }
    "select"    { $payload.properties.$propName = @{ select = @{ options = @(@{ name = "CZK" }) } } }
    "number"    { $payload.properties.$propName = @{ number = @{} } }
    default     { throw "Unsupported prop type: $type" }
  }
  $body = ($payload | ConvertTo-Json -Depth 10)
  Invoke-RestMethod -Method Patch -Uri ("https://api.notion.com/v1/databases/{0}" -f $dbId) -Headers $HDR -Body $body | Out-Null
}

# === Najdi EXISTUJÍCÍ title klíč (povinné) ===
$dbSchema = Get-DbSchema $DB
$titleKey = ($dbSchema.properties.PSObject.Properties |
            Where-Object { $_.Value.type -eq "title" } |
            Select-Object -First 1).Name
if (-not $titleKey) { throw "Tato databáze nemá title property. Vytvoř novou DB skriptem a použij její ID." }

# === Self-heal ostatních polí (bez title) ===
Ensure-DbProp $DB "Timestamp"       "date"
Ensure-DbProp $DB "Client"          "rich_text"
Ensure-DbProp $DB "Currency"        "select"
Ensure-DbProp $DB "Sell_NoVAT"      "number"
Ensure-DbProp $DB "SumBase_NoVAT"   "number"
Ensure-DbProp $DB "SumAfter_NoVAT"  "number"
Ensure-DbProp $DB "Waste_pct"       "number"
Ensure-DbProp $DB "Overhead_pct"    "number"
Ensure-DbProp $DB "Margin_pct"      "number"

# Zajisti, že Currency má možnost CZK
try {
  $dbSchema = Get-DbSchema $DB
  $curProp = $dbSchema.properties.Currency
  $hasCzk = $false
  if ($curProp -and $curProp.select -and $curProp.select.options) {
    $hasCzk = $curProp.select.options | Where-Object { $_.name -eq "CZK" } | ForEach-Object { $true } | Select-Object -First 1
  }
  if (-not $hasCzk) {
    $patch = @{ properties = @{ Currency = @{ select = @{ options = @(@{ name="CZK" }) } } } } | ConvertTo-Json -Depth 10
    Invoke-RestMethod -Method Patch -Uri ("https://api.notion.com/v1/databases/{0}" -f $DB) -Headers $HDR -Body $patch | Out-Null
  }
} catch { }

# === Extract numbers ===
$ts      = $report.timestamp
$cur     = $report.delta_quote.currency
$sumBase = [double]$report.delta_quote.sum_no_vat_base
$sumAfter= [double]$report.delta_quote.sum_no_vat_after_waste_overhead
$sell    = [double]$report.delta_quote.sell_price_no_vat
$waste   = [double]$report.delta_quote.waste_percent
$overh   = [double]$report.delta_quote.overhead_percent
$margin  = [double]$report.delta_quote.margin_percent

# Items text
$items = ($report.delta_quote.items | ForEach-Object {
  "{0} × {1} ({2}) = {3} {4}" -f $_.name,$_.qty,$_.sku,[math]::Round($_.'line_cost_no_vat',2),$cur
}) -join "`n"

# === Build page payload s dynamickým title klíčem ===
$props = @{
  $titleKey       = @{ title = @(@{ text = @{ content = "Delta - " + $ClientId } }) }
  Timestamp       = @{ date  = @{ start = $ts } }
  Client          = @{ rich_text = @(@{ text = @{ content = $ClientId } }) }
  Currency        = @{ select = @{ name = $cur } }
  Sell_NoVAT      = @{ number = [math]::Round($sell,2) }
  SumBase_NoVAT   = @{ number = [math]::Round($sumBase,2) }
  SumAfter_NoVAT  = @{ number = [math]::Round($sumAfter,2) }
  Waste_pct       = @{ number = $waste }
  Overhead_pct    = @{ number = $overh }
  Margin_pct      = @{ number = $margin }
}

$body = @{
  parent     = @{ database_id = $DB }
  properties = $props
  children   = @(
    @{ object="block"; type="heading_3"; heading_3=@{ rich_text=@(@{ type="text"; text=@{ content="Položky" } }) } },
    @{ object="block"; type="paragraph"; paragraph=@{ rich_text=@(@{ type="text"; text=@{ content=$items } }) } },
    @{ object="block"; type="paragraph"; paragraph=@{ rich_text=@(@{ type="text"; text=@{ content=$Note } }) } }
  )
} | ConvertTo-Json -Depth 20

try {
  $resp = Invoke-RestMethod -Method Post -Uri "https://api.notion.com/v1/pages" -Headers $HDR -Body $body -TimeoutSec 60
  Write-Host "[ OK ] Notion zápis hotový " ($resp.id) -ForegroundColor Green
} catch {
  $failDir = "C:\TvojeHnizdo\Logs\notion_failed"
  New-Item -ItemType Directory -Force -Path $failDir | Out-Null
  Copy-Item -Path $ReportPath -Destination (Join-Path $failDir ("delta_failed_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".json")) -Force
  Write-Warning "Notion zápis selhal: $($_.Exception.Message)"
}

