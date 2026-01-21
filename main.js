/**
 * Tvoje Hnízdo - Core Orchestrator (minimal)
 * - Health endpoint: GET /health (200)
 * - Periodický heartbeat do Notion (pokud jsou klíče)
 * - Připravené Stripe ověření (volitelné)
 */
import express from "express";
import fetch from "node-fetch";

const PORT = process.env.PORT || 3006;

// ENV - očekáváme načtené z prostředí (PM2/OS). Pokud nejsou, logujeme a skipneme.
const NOTION_API_KEY = process.env.NOTION_API_KEY || "";
const NOTION_LOG_DB  = process.env.NOTION_LOG_DB || "";  // ID databáze pro logy (volitelné)
const STRIPE_SECRET_KEY = process.env.STRIPE_SECRET_KEY || "";

// --- Server (health) ---
const app = express();
app.get("/health", (_req, res) => {
  res.status(200).json({
    ok: true,
    service: "TvojeHnizdo-Core",
    time: new Date().toISOString()
  });
});

app.listen(PORT, () => {
  console.log(`[Core] Health server running on :${PORT}`);
});

// --- Helper: Notion log (safe/no-throw) ---
async function notionLog(message) {
  if (!NOTION_API_KEY || !NOTION_LOG_DB) {
    console.log("[Notion] Missing NOTION_API_KEY or NOTION_LOG_DB - skipping log");
    return;
  }
  try {
    const resp = await fetch("https://api.notion.com/v1/pages", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${NOTION_API_KEY}`,
        "Content-Type": "application/json",
        "Notion-Version": "2022-06-28"
      },
      body: JSON.stringify({
        parent: { database_id: NOTION_LOG_DB },
        properties: {
          "Název": { title: [{ text: { content: message.substring(0, 90) } }] },
          "Čas":   { date: { start: new Date().toISOString() } },
          "Typ":   { select: { name: "Heartbeat" } }
        }
      })
    });
    console.log("[Notion] Log status:", resp.status);
  } catch (e) {
    console.log("[Notion] Log error:", e.message);
  }
}

// --- Helper: Stripe ping (safe/no-throw) ---
async function stripePing() {
  if (!STRIPE_SECRET_KEY) {
    console.log("[Stripe] Missing STRIPE_SECRET_KEY - skipping ping");
    return;
  }
  try {
    const resp = await fetch("https://api.stripe.com/v1/balance", {
      headers: { "Authorization": `Bearer ${STRIPE_SECRET_KEY}` }
    });
    console.log("[Stripe] Balance status:", resp.status);
  } catch (e) {
    console.log("[Stripe] Ping error:", e.message);
  }
}

// --- Periodické úlohy ---
async function heartbeat() {
  await notionLog(`Heartbeat OK on ${new Date().toISOString()}`);
  await stripePing();
}
setInterval(heartbeat, 5 * 60 * 1000); // každých 5 minut
console.log("[Core] Orchestrator booted");
