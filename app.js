"use strict";

const V86_REV = "3d290f2fcdde31e41a70374fc87fc6ba19bc6849";
const IMAGES_REV = "db92d8fd4a53dbd73b8e0588bb4bd8fe37a1975a";
const ASSETS = [
  { key: "v86-script", url: `https://cdn.jsdelivr.net/gh/copy/v86@${V86_REV}/build/libv86.js`, label: "Emulator runtime" },
  { key: "v86-wasm", url: `https://cdn.jsdelivr.net/gh/copy/v86@${V86_REV}/build/v86.wasm`, label: "WebAssembly CPU" },
  { key: "bios", url: `https://raw.githubusercontent.com/copy/v86/${V86_REV}/bios/seabios.bin`, label: "System BIOS" },
  { key: "vga-bios", url: `https://raw.githubusercontent.com/copy/v86/${V86_REV}/bios/vgabios.bin`, label: "Graphics BIOS" },
  { key: "linux-image", url: `https://raw.githubusercontent.com/copy/images/${IMAGES_REV}/linux.iso`, label: "Linux boot image" }
];
const ASSET_CACHE = "pocketlinux-assets-v1";
const $ = (id) => document.getElementById(id);
let emulator = null;
let onlineMode = false;
let deferredInstall = null;
let objectUrls = [];
let booting = false;

function setStatus(message) { $("statusText").textContent = message; }
function setProgress(percent, label) {
  $("progressWrap").hidden = false;
  $("progressBar").style.width = Math.max(0, Math.min(100, percent)) + "%";
  $("progressPercent").textContent = Math.round(percent) + "%";
  $("progressLabel").textContent = label;
}
function setBusy(busy) {
  booting = busy;
  $("startButton").disabled = busy;
  $("prepareButton").disabled = busy;
}
function updateNetworkUI() {
  $("networkModeLabel").textContent = onlineMode ? "Online" : "Offline";
  $("networkDescription").textContent = onlineMode
    ? "Linux networking is enabled through a shared community WebSocket relay. Do not use it for sensitive accounts."
    : "The Linux guest has no external network connection. Best for offline work.";
}
function updateConnection() {
  const online = navigator.onLine;
  $("connectionBadge").classList.toggle("online", online);
  $("connectionBadge").querySelector("span").textContent = online ? "Internet available" : "No internet";
}
async function getAsset(url, label) {
  const cache = await caches.open(ASSET_CACHE);
  let response = await cache.match(url);
  if (!response) {
    if (!navigator.onLine) throw new Error(label + " is not cached. Connect once and choose Prepare for offline.");
    const res = await fetch(url, { mode: "cors", cache: "no-store" });
    if (!res.ok || res.type === "opaque") throw new Error("Could not download " + label + ". Check the connection and try again.");
    await cache.put(url, res.clone());
    response = res;
  }
  const blob = await response.blob();
  const objectUrl = URL.createObjectURL(blob);
  objectUrls.push(objectUrl);
  return objectUrl;
}
async function prepareAssets() {
  if (!("caches" in window)) throw new Error("This browser does not support offline asset storage.");
  const cache = await caches.open(ASSET_CACHE);
  let completed = 0;
  for (const asset of ASSETS) {
    const cached = await cache.match(asset.url);
    if (!cached) {
      if (!navigator.onLine) throw new Error("Connect to the internet to download " + asset.label + ".");
      setProgress(completed / ASSETS.length * 100, "Downloading " + asset.label + "…");
      const response = await fetch(asset.url, { mode: "cors" });
      if (!response.ok || response.type === "opaque") throw new Error("Download failed for " + asset.label + ".");
      await cache.put(asset.url, response.clone());
    }
    completed++;
    setProgress(completed / ASSETS.length * 100, "Saved " + asset.label);
  }
  try { if (navigator.storage && navigator.storage.persist) await navigator.storage.persist(); } catch (_) {}
  await updateCacheStatus();
  setProgress(100, "Offline files are ready");
  setStatus("PocketLinux is prepared. The emulator and Linux image are saved on this device for offline use.");
}
async function updateCacheStatus() {
  const cache = await caches.open(ASSET_CACHE);
  let count = 0;
  for (const asset of ASSETS) if (await cache.match(asset.url)) count++;
  const ready = count === ASSETS.length;
  $("cacheDot").classList.toggle("ready", ready);
  $("cacheLabel").textContent = ready ? "Ready for offline use" : count + " of " + ASSETS.length + " files saved";
  $("cacheStatus").textContent = ready
    ? "The emulator runtime, BIOS files and Linux boot image are cached on this device."
    : "Emulator and Linux image have not all been saved for offline use yet.";
}
async function loadRuntime() {
  const urls = {};
  for (const asset of ASSETS) urls[asset.key] = await getAsset(asset.url, asset.label);
  if (!window.V86) {
    await new Promise((resolve, reject) => {
      const script = document.createElement("script");
      script.src = urls["v86-script"];
      script.onload = resolve;
      script.onerror = () => reject(new Error("The emulator runtime could not be loaded."));
      document.head.appendChild(script);
    });
  }
  if (typeof window.V86 !== "function") throw new Error("The emulator runtime loaded, but its V86 constructor was not found.");
  return urls;
}
function showMachine() {
  $("homeView").hidden = true;
  $("machineView").hidden = false;
  $("screenPlaceholder").hidden = false;
  $("machineMode").textContent = onlineMode ? "ONLINE" : "OFFLINE";
  window.scrollTo({ top: 0, behavior: "instant" });
}
function showHome() {
  $("machineView").hidden = true;
  $("homeView").hidden = false;
}
async function startLinux() {
  if (booting || (emulator && emulator.is_running())) return;
  setBusy(true);
  setStatus("Checking local Linux files…");
  try {
    const urls = await loadRuntime();
    showMachine();
    $("screenPlaceholder").hidden = false;
    const config = {
      wasm_path: urls["v86-wasm"],
      memory_size: 128 * 1024 * 1024,
      vga_memory_size: 4 * 1024 * 1024,
      screen: { container: $("screenContainer"), use_graphical_text: true },
      bios: { url: urls.bios },
      vga_bios: { url: urls["vga-bios"] },
      cdrom: { url: urls["linux-image"] },
      autostart: true,
      disable_speaker: true
    };
    if (onlineMode) config.net_device = { type: "ne2k", relay_url: "wss://relay.widgetry.org/" };
    emulator = new window.V86(config);
    emulator.add_listener("emulator-ready", () => {
      $("screenPlaceholder").hidden = true;
      setStatus("Linux emulator ready.");
    });
    emulator.add_listener("emulator-started", () => {
      $("screenPlaceholder").hidden = true;
      setStatus(onlineMode ? "Linux is running. Guest networking is enabled through the community relay." : "Linux is running locally with networking disabled.");
    });
    emulator.add_listener("download-error", (event) => {
      setStatus("A virtual machine resource failed to load: " + (event.file_name || "unknown file"));
    });
  } catch (error) {
    showHome();
    setStatus(error && error.message ? error.message : "Could not start Linux.");
  } finally {
    setBusy(false);
  }
}
async function stopLinux() {
  if (emulator) {
    try { await emulator.stop(); await emulator.destroy(); } catch (_) {}
    emulator = null;
  }
  for (const url of objectUrls) URL.revokeObjectURL(url);
  objectUrls = [];
  $("screenContainer").replaceChildren(Object.assign(document.createElement("div"), { className: "screen-text" }), Object.assign(document.createElement("canvas"), { className: "screen-canvas", style: "display:none" }));
  $("keyboardPanel").hidden = true;
  showHome();
  setStatus("Linux stopped. Your cached installation is still available offline.");
}
function sendKeyboardText() {
  const input = $("terminalInput");
  if (!emulator || !emulator.is_running() || !input.value) return;
  emulator.keyboard_send_text(input.value + "\n");
  input.value = "";
  input.blur();
}
async function installPWA() {
  if (!deferredInstall) return;
  deferredInstall.prompt();
  await deferredInstall.userChoice;
  deferredInstall = null;
  $("installButton").hidden = true;
}

$("prepareButton").addEventListener("click", async () => {
  $("prepareButton").disabled = true;
  setStatus("Preparing local files…");
  try { await prepareAssets(); }
  catch (error) { setStatus(error.message || "Could not prepare offline files."); }
  finally { $("prepareButton").disabled = false; }
});
$("startButton").addEventListener("click", startLinux);
$("stopButton").addEventListener("click", stopLinux);
$("networkToggle").addEventListener("change", (event) => {
  onlineMode = event.target.checked;
  updateNetworkUI();
});
$("keyboardButton").addEventListener("click", () => { $("keyboardPanel").hidden = !$("keyboardPanel").hidden; if (!$("keyboardPanel").hidden) $("terminalInput").focus(); });
$("closeKeyboardButton").addEventListener("click", () => { $("keyboardPanel").hidden = true; });
$("sendKeyButton").addEventListener("click", sendKeyboardText);
$("terminalInput").addEventListener("keydown", (event) => { if (event.key === "Enter") sendKeyboardText(); });
$("fullscreenButton").addEventListener("click", async () => {
  const target = $("screenFrame");
  try {
    if (document.fullscreenElement) await document.exitFullscreen();
    else if (target.requestFullscreen) await target.requestFullscreen();
    else setStatus("Use Safari's full-screen or Add to Home Screen mode for a larger view.");
  } catch (_) { setStatus("Full screen is not available in this browser view."); }
});
$("installButton").addEventListener("click", installPWA);
window.addEventListener("online", updateConnection);
window.addEventListener("offline", updateConnection);
window.addEventListener("beforeinstallprompt", (event) => {
  event.preventDefault();
  deferredInstall = event;
  $("installButton").hidden = false;
});

if ("serviceWorker" in navigator && (location.protocol === "https:" || location.hostname === "localhost")) {
  navigator.serviceWorker.register("./sw.js").catch(() => {});
}
updateConnection();
updateNetworkUI();
updateCacheStatus().catch(() => {});
