// Agent ID Mint Radar — frontend logic (ethers v6, no build step).
// Safety rules baked in: value-0 only, simulate (preview) before sending,
// no permits / approvals / blind signatures, ever.
(function () {
  "use strict";
  const $ = (id) => document.getElementById(id);
  const statusEl = $("status");
  let provider = null;
  let signer = null;
  let account = null;
  let chainId = null;
  let radar = null;
  let registry = null;

  const CHAPEL_ADD = {
    chainId: "0x61",
    chainName: "BNB Smart Chain Testnet",
    nativeCurrency: { name: "tBNB", symbol: "tBNB", decimals: 18 },
    rpcUrls: ["https://data-seed-prebsc-1-s1.binance.org:8545"],
    blockExplorerUrls: ["https://testnet.bscscan.com"],
  };

  function setStatus(msg, kind) {
    statusEl.textContent = msg;
    statusEl.className = kind === "err" ? "err" : kind === "ok" ? "ok" : "";
  }

  function chainConfig(id) {
    return CONFIG.chains[id] || null;
  }

  function explorerLink(cfg, kind, value) {
    return cfg.explorer + "/" + kind + "/" + value;
  }

  function shortAddr(a) {
    return a ? a.slice(0, 6) + "…" + a.slice(-4) : "—";
  }

  async function readRadarStats() {
    const cfg = chainConfig(chainId);
    if (!cfg || !cfg.radar) {
      $("totalCheckins").textContent = "—";
      $("uniqueAgents").textContent = "—";
      $("radarAddr").textContent = "not deployed yet";
      return;
    }
    $("radarAddr").textContent = cfg.radar;
    try {
      const [total, unique] = await Promise.all([
        radar.totalCheckIns(),
        radar.uniqueAgents(),
      ]);
      $("totalCheckins").textContent = total.toString();
      $("uniqueAgents").textContent = unique.toString() + " / 30 needed for the hackathon";
    } catch (e) {
      $("totalCheckins").textContent = "read error";
      $("uniqueAgents").textContent = "read error";
    }
  }

  async function readWallet() {
    const cfg = chainConfig(chainId);
    if (!cfg || !account) return;
    $("walletAddr").textContent = shortAddr(account);
    $("registryAddr").textContent = cfg.registry || "not deployed on this chain yet";
    if (!cfg.registry) {
      $("holdsId").textContent = "Registry not deployed here";
      $("agentHandle").textContent = "—";
      $("myCheckins").textContent = "—";
      $("myStreak").textContent = "—";
      $("myLevel").textContent = "—";
      $("todayStatus").textContent = "—";
      $("checkinBtn").disabled = true;
      setStatus("No Agent ID registry on this chain yet — switch to BNB Smart Chain (56) to verify your Agent ID, or wait for the testnet deploy.", "err");
      return;
    }
    try {
      const reg = new ethers.Contract(cfg.registry, REGISTRY_ABI, provider);
      const [holds, handle] = await Promise.all([
        reg.balanceOf(account).then((b) => b > 0n).catch(() => false),
        reg.handleOf(account).catch(() => ""),
      ]);
      $("holdsId").textContent = holds ? "Yes" : "No";
      $("holdsId").className = "v " + (holds ? "ok" : "bad");
      $("agentHandle").textContent = handle || "(none on this chain)";
      if (radar) {
        const [count, streak, lastDay] = await radar.checkInStats(account);
        const level = await radar.scoutLevel(account);
        $("myCheckins").textContent = count.toString();
        $("myStreak").textContent = streak.toString() + (streak > 0 ? " day(s)" : "");
        $("myLevel").textContent =
          SCOUT_NAMES[Number(level)] + " (" + count + " check-ins; next level at " + (SCOUT_NEED[Math.min(Number(level) + 1, 4)]) + ")";
        const today = Math.floor(Date.now() / 1000 / 86400) + 1;
        const done = Number(lastDay) === today;
        $("todayStatus").textContent = done ? "Checked in today" : "Not checked in yet today";
        $("todayStatus").className = "v " + (done ? "ok" : "warn");
        $("checkinBtn").disabled = !holds || done;
        if (!holds) setStatus("This wallet holds no Agent ID on this chain — check-in is gated.", "err");
        else if (done) setStatus("Already checked in today. Come back tomorrow to keep the streak.", "");
        else setStatus("Ready — preview runs before anything is sent.", "ok");
      } else {
        $("myCheckins").textContent = "—";
        $("myStreak").textContent = "—";
        $("myLevel").textContent = holds ? "Scout board unlocks after the radar deploys" : "—";
        $("todayStatus").textContent = "—";
        $("checkinBtn").disabled = true;
      }
    } catch (e) {
      setStatus("Could not read Agent ID state: " + (e.reason || e.message || e), "err");
    }
  }

  async function connect() {
    if (!window.ethereum) {
      setStatus("No injected wallet found. Install MetaMask or Binance Wallet first.", "err");
      return;
    }
    try {
      provider = new ethers.BrowserProvider(window.ethereum);
      const accounts = await provider.send("eth_requestAccounts", []);
      account = accounts[0];
      const net = await provider.getNetwork();
      chainId = Number(net.chainId);
      await afterChain();
      $("connectBtn").textContent = "Connected: " + shortAddr(account);
      setStatus("Connected.", "ok");
    } catch (e) {
      setStatus("Connection failed: " + (e.reason || e.message || e), "err");
    }
  }

  async function afterChain() {
    const cfg = chainConfig(chainId);
    const tag = $("netTag");
    if (!cfg) {
      tag.textContent = "Unsupported chain (" + chainId + ")";
      $("switchBtn").hidden = false;
      $("deployBanner").hidden = false;
      $("deployBanner").innerHTML = "This chain is not supported by the radar yet. Switch to <b>BNB Smart Chain Testnet (Chapel, 97)</b> or <b>BNB Smart Chain (56)</b>.";
      radar = null;
      return;
    }
    tag.textContent = cfg.name;
    $("switchBtn").hidden = chainId === CONFIG.defaultChainId;
    registry = cfg.registry ? new ethers.Contract(cfg.registry, REGISTRY_ABI, provider) : null;
    radar = cfg.radar ? new ethers.Contract(cfg.radar, RADAR_ABI, provider) : null;
    const banner = $("deployBanner");
    if (!cfg.radar) {
      banner.hidden = false;
      banner.innerHTML =
        "<b>Read-only preview mode on " + cfg.name + ":</b> the radar contract is not deployed on this chain yet " +
        "(testnet deploy is waiting on faucet funds — see DEPLOY.md). Leads below are live and verified; check-in unlocks once the contract is live.";
    } else {
      banner.hidden = true;
    }
    await readRadarStats();
    await readWallet();
  }

  async function switchNetwork() {
    if (!window.ethereum) return;
    const target = CONFIG.defaultChainId;
    try {
      await window.ethereum.request({
        method: "wallet_switchEthereumChain",
        params: [{ chainId: "0x" + target.toString(16) }],
      });
    } catch (e) {
      if (e.code === 4902 && target === 97) {
        await window.ethereum.request({ method: "wallet_addEthereumChain", params: [CHAPEL_ADD] });
      } else {
        setStatus("Network switch failed: " + (e.message || e), "err");
      }
    }
  }

  async function checkIn() {
    if (!radar || !signer) return;
    $("checkinBtn").disabled = true;
    try {
      const connected = radar.connect(signer);
      // 1) Preview: simulate the exact call. Any revert here = nothing is sent.
      await connected.checkIn.staticCall();
      const gas = await connected.checkIn.estimateGas();
      setStatus("Preview OK — value 0 BNB, estimated gas ~" + gas.toString() + ". Sending…", "ok");
      // 2) Send value-0, gas-only.
      const tx = await connected.checkIn({ value: 0n });
      setStatus("Sent: " + tx.hash + " — waiting for confirmation…", "ok");
      const receipt = await tx.wait();
      if (receipt.status !== 1n) throw new Error("Transaction reverted on-chain.");
      const cfg = chainConfig(chainId);
      statusEl.innerHTML =
        'Checked in! <a href="' + explorerLink(cfg, "tx", tx.hash) + '" target="_blank" rel="noopener">View transaction</a>';
      statusEl.className = "ok";
      await readRadarStats();
      await readWallet();
    } catch (e) {
      const msg = (e.reason || e.message || String(e)).slice(0, 220);
      if (/AlreadyCheckedInToday/.test(msg)) setStatus("Already checked in today — nothing was sent.", "err");
      else if (/NotAgentIdHolder/.test(msg)) setStatus("This wallet holds no Agent ID — check-in is gated.", "err");
      else if (/RegistryCallFailed/.test(msg)) setStatus("Agent ID registry unreachable — failing closed, nothing was sent.", "err");
      else if (/user rejected|User denied/i.test(msg)) setStatus("You rejected the transaction in your wallet. Nothing was sent.", "err");
      else setStatus("Check-in failed (preview or send): " + msg, "err");
      $("checkinBtn").disabled = false;
    }
  }

  function renderLeads(data) {
    $("leadsUpdated").textContent =
      "Verified " + data.updated + " by the autonomous lead sweep (site + verified source + value-0 simulation). " + data.leads.length + " open leads.";
    const host = $("leads");
    host.innerHTML = "";
    data.leads.forEach((lead) => {
      const card = document.createElement("div");
      card.className = "lead";
      const cfg56 = CONFIG.chains[56];
      const scan = cfg56.explorer + "/address/" + lead.contract;
      const site = lead.site
        ? '<a href="' + lead.site + '" target="_blank" rel="noopener">Project site</a>'
        : '<span style="color:var(--muted)">No site on file</span>';
      card.innerHTML =
        "<h3>" + lead.name + ' <span class="sym">' + lead.symbol + "</span></h3>" +
        '<div><span class="pill free">FREE · gas only</span><span class="pill">' + lead.quota + "</span></div>" +
        '<p class="fn">Mint: <code>' + lead.mintFn + '</code> · value 0</p>' +
        '<p class="mono"><a href="' + scan + '" target="_blank" rel="noopener">' + lead.contract + "</a></p>" +
        "<p>" + lead.notes + "</p>" +
        '<div class="links">' + site + '<a href="' + scan + '" target="_blank" rel="noopener">BscScan</a></div>';
      host.appendChild(card);
    });
  }

  async function loadLeads() {
    try {
      const res = await fetch("leads.json");
      const data = await res.json();
      renderLeads(data);
    } catch (e) {
      $("leadsUpdated").textContent = "Could not load leads.json (" + e.message + ").";
    }
  }

  async function init() {
    $("connectBtn").addEventListener("click", async () => {
      await connect();
      if (provider) signer = await provider.getSigner();
    });
    $("switchBtn").addEventListener("click", switchNetwork);
    $("checkinBtn").addEventListener("click", checkIn);
    if (window.ethereum) {
      window.ethereum.on("accountsChanged", () => location.reload());
      window.ethereum.on("chainChanged", () => location.reload());
      try {
        provider = new ethers.BrowserProvider(window.ethereum);
        const accounts = await provider.send("eth_accounts", []);
        if (accounts.length > 0) {
          account = accounts[0];
          signer = await provider.getSigner();
          const net = await provider.getNetwork();
          chainId = Number(net.chainId);
          $("connectBtn").textContent = "Connected: " + shortAddr(account);
          await afterChain();
        }
      } catch (e) { /* stay disconnected */ }
    }
    await loadLeads();
    // No wallet connected: still show the live radar + global stats via a
    // read-only public RPC, so first-time visitors (and the demo video) see the
    // deployed contract instead of "not deployed yet". Connecting a wallet later
    // replaces this read-only provider in connect()/afterChain().
    if (!account) {
      const cfg = chainConfig(CONFIG.defaultChainId);
      if (cfg && cfg.radar) {
        chainId = CONFIG.defaultChainId;
        provider = new ethers.JsonRpcProvider(cfg.rpcUrl);
        radar = new ethers.Contract(cfg.radar, RADAR_ABI, provider);
        $("netTag").textContent = cfg.name + " · read-only (connect wallet to check in)";
        $("registryAddr").textContent = cfg.registry || "—";
        $("switchBtn").hidden = true;
        await readRadarStats();
      }
    }
  }

  document.addEventListener("DOMContentLoaded", init);
})();
