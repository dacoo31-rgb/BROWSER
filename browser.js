const { chromium } = require("playwright");
const fs = require("fs");
const http = require("http");
const crypto = require("crypto");
const { spawn } = require("child_process");

process.env.DISPLAY = process.env.DISPLAY || ":1";

const ROOT = "/home/codespace/tower-desktop";
const PORT = 8765;
const TOKEN_FILE = `${ROOT}/.tower-control-token`;
const TOKEN = (() => {
  try {
    return fs.readFileSync(TOKEN_FILE, "utf8").trim();
  } catch {
    const value = crypto.randomBytes(32).toString("hex");
    fs.writeFileSync(TOKEN_FILE, value, { mode: 0o600 });
    return value;
  }
})();

const torEnabled = fs.readFileSync(__filename, "utf8")
  .includes('"--proxy-server=socks5://127.0.0.1:9050"');

const server = http.createServer((req, res) => {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Cache-Control", "no-store");

  const url = new URL(req.url, `http://127.0.0.1:${PORT}`);

  if (
    req.method !== "GET" ||
    url.pathname !== "/toggle" ||
    url.searchParams.get("token") !== TOKEN
  ) {
    res.writeHead(403);
    return res.end("Not allowed");
  }

  const mode = url.searchParams.get("mode");
  if (mode !== "on" && mode !== "off") {
    res.writeHead(400);
    return res.end("Invalid mode");
  }

  res.writeHead(200, { "Content-Type": "text/plain" });
  res.end(`Switching Tor ${mode.toUpperCase()}...`);

  setTimeout(() => {
    const child = spawn("bash", ["tor-toggle.sh", mode], {
      cwd: ROOT,
      detached: true,
      stdio: "ignore"
    });
    child.unref();
  }, 500);
});

server.listen(PORT, "0.0.0.0", async () => {
  try {
    const context = await chromium.launchPersistentContext(
      "/home/codespace/tower-chromium-clean",
      {
        headless: false,
        executablePath: chromium.executablePath(),
        ignoreDefaultArgs: ["--disable-extensions"],
        args: [
          "--disable-extensions-except=/home/codespace/tower-extensions",
          "--load-extension=/home/codespace/tower-extensions",
          ...(torEnabled ? ["--proxy-server=socks5://127.0.0.1:9050"] : []),
          "--no-sandbox",
          "--disable-dev-shm-usage",
          "--autoplay-policy=no-user-gesture-required",
          "--disable-background-networking",
          "--disable-component-update",
          "--disable-sync",
          "--disable-default-apps",
          "--disable-features=Translate,MediaRouter,OptimizationHints",
          "--num-raster-threads=2"
        ],
        viewport: null
      }
    );

    function installPanel(enabled, token) {
      if (document.getElementById("tower-network-panel")) return;

      const host = document.createElement("div");
      host.id = "tower-network-panel";
      document.documentElement.appendChild(host);

      const root = host.attachShadow({ mode: "open" });

      root.innerHTML = `
        <style>
          #panel {
            position: fixed;
            left: 18px;
            right: auto;
            bottom: 18px;
            z-index: 2147483647;
            background: #171923;
            color: white;
            border: 1px solid #42465a;
            border-radius: 12px;
            padding: 12px;
            font: 13px Arial, sans-serif;
            box-shadow: 0 4px 18px #0008;
            width: 205px;
          }
          #heading { font-size: 14px; font-weight: bold; margin-bottom: 8px; }
          #status { margin-bottom: 10px; color: #bfc5d5; }
          button {
            border: 0;
            border-radius: 7px;
            padding: 9px 12px;
            margin-right: 5px;
            cursor: pointer;
            font-weight: bold;
          }
          #on { background: #168653; color: white; }
          #off { background: #454b5e; color: white; }
          button:disabled { opacity: .45; cursor: wait; }
          #note { font-size: 11px; color: #aab0c0; margin-top: 9px; }
        </style>
        <div id="panel">
          <div id="heading">TOWER NETWORK</div>
          <div id="status">Tor: ${enabled ? "ON" : "OFF"}</div>
          <button id="on">TOR ON</button>
          <button id="off">TOR OFF</button>
          <div id="note">Switching restarts Chromium.</div>
        </div>
      `;

      const status = root.getElementById("status");
      const buttons = [
        root.getElementById("on"),
        root.getElementById("off")
      ];

      async function change(mode) {
        buttons.forEach(button => button.disabled = true);
        status.textContent = "Switching connection...";

        try {
          const response = await fetch(
            "http://127.0.0.1:8765/toggle?mode=" + mode + "&token=" + token
          );
          status.textContent = await response.text();
        } catch (error) {
          status.textContent = "Could not contact TOWER controls.";
          buttons.forEach(button => button.disabled = false);
        }
      }

      root.getElementById("on").addEventListener("click", () => change("on"));
      root.getElementById("off").addEventListener("click", () => change("off"));

      if (!window.__towerPanelTimer) {
        window.__towerPanelTimer = setInterval(() => {
          if (!document.getElementById("tower-network-panel") &&
              document.documentElement) {
            installPanel(enabled, token);
          }
        }, 500);
      }

      if (!window.__towerPanelObserver) {
        window.__towerPanelObserver = new MutationObserver(() => {
          if (!document.getElementById("tower-network-panel")) {
            installPanel(enabled, token);
          }
        });
        window.__towerPanelObserver.observe(document, {
          childList: true,
          subtree: true
        });
      }

    }

    const panelCode =
      `(${installPanel.toString()})(${JSON.stringify(torEnabled)},${JSON.stringify(TOKEN)})`;

    await context.addInitScript({ content: panelCode });

    const pages = context.pages();
    const page = pages[0] || await context.newPage();


    await page.evaluate(panelCode);

    // TOWER-side watchdog: restore the panel after websites finish loading.
    async function restoreTowerPanel() {
      if (page.isClosed()) return;
      try {
        await page.evaluate(panelCode);
      } catch (_) {
        // Retry on the next watchdog check during navigation.
      }
    }

    page.on("load", restoreTowerPanel);
    page.on("domcontentloaded", restoreTowerPanel);

    setInterval(restoreTowerPanel, 1000);

    if (page.url() === "about:blank") {
      try {
        await page.goto("https://check.torproject.org", {
          waitUntil: "commit",
          timeout: 15000
        });
      } catch (error) {
        console.log("Tor page is slow; browser will remain open:", error.message);
      }
    }

    console.log("TOWER network controls ready. Tor:", torEnabled ? "ON" : "OFF");
  } catch (error) {
    console.error("Browser startup failed:", error);
    process.exit(1);
  }
});
