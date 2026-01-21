param(
    [int]$Port = 8788
)

Add-Type -AssemblyName System.Net.Http
Add-Type -AssemblyName System.Runtime

$Log = "C:\TvojeHnizdo\Logs\AgentHub.log"
function Log($m){
  Add-Content $Log ("{0:HH:mm:ss} {1}" -f (Get-Date),$m)
}

Log "AgentHub starting (Kestrel mode)"

# --- Minimal ASP.NET Core host ---
$code = @"
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.Extensions.Hosting;

var builder = WebApplication.CreateBuilder();
builder.WebHost.UseUrls("http://127.0.0.1:$Port");

var app = builder.Build();

app.MapGet("/", () => "AgentHub OK");
app.MapGet("/health", () => new { ok = true, time = DateTime.Now });
app.MapGet("/status", () => new { pid = Environment.ProcessId });

app.Run();
"@

$src = Join-Path $env:TEMP "agenthub.cs"
$code | Set-Content $src -Encoding UTF8

dotnet run --project $src