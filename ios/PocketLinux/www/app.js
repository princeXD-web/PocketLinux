"use strict";

const ASSETS = [
  // v86's build directory is generated, not committed to its Git repository.
  // Use the published npm package for the actual browser runtime and WebAssembly.
  { key: "runtime", url: "https://cdn.jsdelivr.net/npm/v86@0.5.494/build/libv86.js", name: "Linux emulator" },
  { key: "wasm", url: "https://cdn.jsdelivr.net/npm/v86@0.5.494/build/v86.wasm", name: "CPU engine" },
  { key: "bios", url: "https://cdn.jsdelivr.net/gh/copy/v86@master/bios/seabios.bin", name: "system BIOS" },
  { key: "vga", url: "https://cdn.jsdelivr.net/gh/copy/v86@master/bios/vgabios.bin", name: "display BIOS" },
  // The Linux disk image is bundled in the IPA and served from the app origin.
  // This avoids cross-origin fetch failures in WKWebView when loading from an app bundle.
  { key: "linux-slitaz", url: "pocketlinux://app/assets/slitaz-core.iso", name: "SliTaz graphical Linux desktop" }
];
const CACHE_NAME = "pocketlinux-assets-v6";
const DB_NAME = "PocketLinuxAssets";
const $ = (id) => document.getElementById(id);
let vm = null;
let objectUrls = [];
let starting = false;
let assetDbPromise;

function setBoot(title, message, percent, failed = false) {
  $("bootTitle").textContent = title;
  $("bootMessage").textContent = message;
  $("progressBar").style.width = percent + "%";
  $("bootOverlay").hidden = false;
  $("retryButton").hidden = !failed;
  $("runningDot").classList.toggle("active", !failed && percent >= 100);
}
function updateConnection() {
  const connected = navigator.onLine;
  $("connectionDot").classList.toggle("online", connected);
  $("connectionText").textContent = connected ? "Internet connected" : "No internet · offline";
}
function openAssetDb() {
  if (!("indexedDB" in window)) return Promise.reject(new Error("Persistent offline storage is unavailable on this device."));
  if (!assetDbPromise) {
    assetDbPromise = new Promise((resolve, reject) => {
      const request = indexedDB.open(DB_NAME, 1);
      request.onupgradeneeded = () => {
        if (!request.result.objectStoreNames.contains("assets")) request.result.createObjectStore("assets");
      };
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error || new Error("Could not open offline storage."));
    });
  }
  return assetDbPromise;
}
async function readSavedAsset(key) {
  if ("caches" in window) {
    try {
      const cache = await caches.open(CACHE_NAME);
      const response = await cache.match(key);
      if (response) return await response.blob();
    } catch (_) {}
  }
  const db = await openAssetDb();
  return new Promise((resolve, reject) => {
    const request = db.transaction("assets", "readonly").objectStore("assets").get(key);
    request.onsuccess = () => resolve(request.result || null);
    request.onerror = () => reject(request.error);
  });
}
async function saveAsset(key, blob) {
  if ("caches" in window) {
    try {
      const cache = await caches.open(CACHE_NAME);
      await cache.put(key, new Response(blob));
    } catch (_) {}
  }
  const db = await openAssetDb();
  return new Promise((resolve, reject) => {
    const transaction = db.transaction("assets", "readwrite");
    transaction.objectStore("assets").put(blob, key);
    transaction.oncomplete = resolve;
    transaction.onerror = () => reject(transaction.error);
    transaction.onabort = () => reject(transaction.error || new Error("Could not save an offline Linux file."));
  });
}
async function localAsset(asset, index) {
  let blob = await readSavedAsset(asset.key);
  if (!blob) {
    const nativeCachedISO = asset.key === "linux-slitaz";
    if (!navigator.onLine && !nativeCachedISO) {
      throw new Error("The " + asset.name + " has not been downloaded yet. Connect to Wi-Fi once and open PocketLinux; it will save the Linux files for offline use.");
    }
    setBoot("Preparing Linux", "Downloading " + asset.name + "…", Math.round(index / ASSETS.length * 85));
    let response;
    try {
      response = await fetch(asset.url, { mode: "cors", cache: "no-store" });
    } catch (networkError) {
      throw new Error("Network request failed for " + asset.name + " (" + new URL(asset.url).hostname + "). " + (networkError && networkError.message ? networkError.message : "Check the connection and retry."));
    }
    if (!response.ok || response.type === "opaque") throw new Error("Could not download " + asset.name + " (HTTP " + response.status + "). Check the connection and retry.");
    blob = await response.blob();
    // The native iOS URL handler stores the large ISO in the app's Caches
    // directory. Avoid duplicating ~55 MB in IndexedDB/Cache Storage.
    if (asset.key !== "linux-slitaz") await saveAsset(asset.key, blob);
  }
  const objectUrl = URL.createObjectURL(blob);
  objectUrls.push(objectUrl);
  return objectUrl;
}
async function loadV86(runtimeUrl) {
  if (typeof window.V86 === "function") return;
  await new Promise((resolve, reject) => {
    const script = document.createElement("script");
    script.src = runtimeUrl;
    script.onload = resolve;
    script.onerror = () => reject(new Error("The Linux emulator could not be loaded. Check your connection and retry."));
    document.head.appendChild(script);
  });
  if (typeof window.V86 !== "function") throw new Error("The emulator loaded incorrectly. Please retry.");
}
async function bootLinux() {
  if (starting || (vm && vm.is_running())) return;
  starting = true;
  document.body.classList.remove("linux-ready");
  $("retryButton").hidden = true;
  $("keyboardPanel").hidden = true;
  setBoot("Starting PocketLinux", "Loading Linux directly on this device…", 2);
  try {
    const files = {};
    let completedAssets = 0;
    const totalAssets = ASSETS.length;
    // v86 can fetch the ISO directly from the native URL scheme. Do not first
    // copy a 55 MB ISO into a JavaScript Blob and then into another object URL.
    // The native handler keeps the ISO on disk and streams it to v86 on demand.
    const assetTasks = ASSETS.map(async (asset, index) => {
      if (asset.key === "linux-slitaz") {
        files[asset.key] = asset.url;
        return;
      }
      files[asset.key] = await localAsset(asset, index);
      completedAssets += 1;
      const percent = 8 + Math.round(completedAssets / (totalAssets - 1) * 42);
      setBoot("Preparing Linux", "Loaded " + completedAssets + " of " + (totalAssets - 1) + " emulator components…", percent);
    });
    await Promise.all(assetTasks);
    setBoot("Loading emulator", "Preparing the virtual CPU…", 54);
    await loadV86(files.runtime);
    setBoot("Booting Linux", "Starting the virtual computer…", 92);
    const screen = $("screenContainer");
    const textScreen = document.createElement("div");
    textScreen.style.cssText = "white-space:pre;font:14px monospace;line-height:14px";
    const canvasScreen = document.createElement("canvas");
    canvasScreen.style.display = "block";
    canvasScreen.style.maxWidth = "100%";
    canvasScreen.style.maxHeight = "100%";
    screen.replaceChildren(textScreen, canvasScreen);
    setBoot("Initializing virtual computer", "Preparing the CPU and Linux devices…", 92);
    // Keep the VM memory modest for older iPads. The bundled v86 Linux image
    // is a lightweight 32-bit guest and does not need 128 MiB to start.
    vm = new window.V86({
      wasm_path: files.wasm,
      memory_size: 256 * 1024 * 1024,
      vga_memory_size: 8 * 1024 * 1024,
      screen_container: screen,
      bios: { url: files.bios },
      vga_bios: { url: files.vga },
      cdrom: { url: files["linux-slitaz"] },
      net_device: { type: "ne2k", relay_url: "wss://relay.widgetry.org/" },
      autostart: false,
      disable_speaker: true
    });

    let vmReady = false;
    let vmStarted = false;
    let firstScreenOutput = false;
    const bootTimeout = window.setTimeout(() => {
      if (!vmStarted) {
        setBoot(
          "Linux startup timed out",
          vmReady
            ? "The virtual computer initialized, but Linux did not begin running. Restart and try again."
            : "The emulator did not finish initializing. This may be a WebAssembly memory or compatibility issue on this iPad.",
          0,
          true
        );
        starting = false;
        try { if (vm) vm.stop(); } catch (_) {}
      }
    }, 60000);

    vm.add_listener("emulator-loaded", () => {
      setBoot("Initializing virtual computer", "Emulator files loaded; preparing virtual hardware…", 93);
    });
    vm.add_listener("emulator-ready", () => {
      vmReady = true;
      setBoot("Booting Linux", "Virtual computer ready; starting the Linux system…", 95);
      try {
        vm.run();
      } catch (error) {
        window.clearTimeout(bootTimeout);
        setBoot("Could not start Linux", error && error.message ? error.message : "The virtual CPU could not start.", 0, true);
        starting = false;
      }
    });
    vm.add_listener("emulator-started", () => {
      vmStarted = true;
      window.clearTimeout(bootTimeout);
      setBoot("Booting Linux", "Linux is starting. Waiting for its display…", 98);
    });
    vm.add_listener("screen-set-size", () => {
      firstScreenOutput = true;
      $("bootOverlay").hidden = true;
      $("runningDot").classList.add("active");
      document.body.classList.add("linux-ready");
      $("storageHint").textContent = "Linux is running locally. Internet inside Linux follows your iPad's connection.";
    });
    vm.add_listener("screen-put-char", () => {
      if (firstScreenOutput) return;
      firstScreenOutput = true;
      $("bootOverlay").hidden = true;
      $("runningDot").classList.add("active");
      document.body.classList.add("linux-ready");
      $("storageHint").textContent = "Linux is running locally. Internet inside Linux follows your iPad's connection.";
    });
    vm.add_listener("download-error", (event) => {
      window.clearTimeout(bootTimeout);
      setBoot("Linux resource error", "Could not load " + (event.file_name || "a virtual machine resource") + ".", 0, true);
      starting = false;
    });
  } catch (error) {
    setBoot("PocketLinux could not start", error && error.message ? error.message : "An unexpected error occurred.", 0, true);
  } finally {
    starting = false;
  }
}
async function restartLinux() {
  if (vm) {
    try { await vm.stop(); await vm.destroy(); } catch (_) {}
    vm = null;
  }
  objectUrls.forEach(URL.revokeObjectURL);
  objectUrls = [];
  await bootLinux();
}
// Semantic shortcut IDs are shared by every OS frontend. Each VM backend
// translates these actions to its native guest-key API.
const GUEST_SHORTCUTS = {
  esc: [0x01, 0x81],
  tab: [0x0f, 0x8f],
  enter: [0x1c, 0x9c],
  "ctrl-c": [0x1d, 0x2e, 0xae, 0x9d],
  "ctrl-d": [0x1d, 0x20, 0xa0, 0x9d],
  "ctrl-z": [0x1d, 0x2c, 0xac, 0x9d],
  "ctrl-l": [0x1d, 0x26, 0xa6, 0x9d],
  up: [0xe0, 0x48, 0xe0, 0xc8],
  down: [0xe0, 0x50, 0xe0, 0xd0],
  left: [0xe0, 0x4b, 0xe0, 0xcb],
  right: [0xe0, 0x4d, 0xe0, 0xcd],
  home: [0xe0, 0x47, 0xe0, 0xc7],
  end: [0xe0, 0x4f, 0xe0, 0xcf],
  pageup: [0xe0, 0x49, 0xe0, 0xc9],
  pagedown: [0xe0, 0x51, 0xe0, 0xd1],
  backspace: [0x0e, 0x8e],
  delete: [0xe0, 0x53, 0xe0, 0xd3],
  f1: [0x3b, 0xbb], f2: [0x3c, 0xbc], f3: [0x3d, 0xbd],
  f4: [0x3e, 0xbe], f5: [0x3f, 0xbf], f6: [0x40, 0xc0],
  f7: [0x41, 0xc1], f8: [0x42, 0xc2], f9: [0x43, 0xc3],
  f10: [0x44, 0xc4], f11: [0x57, 0xd7], f12: [0x58, 0xd8]
};

function sendGuestShortcut(shortcut) {
  if (!vm || !vm.is_running()) return;
  const scanCodes = GUEST_SHORTCUTS[shortcut];
  if (!scanCodes) return;
  // v86 uses PC/AT set-1 scan codes. The same semantic shortcut IDs can be
  // mapped by future QEMU/macOS/Windows backends without changing this dock.
  if (typeof vm.keyboard_send_scancodes === "function") {
    vm.keyboard_send_scancodes(scanCodes);
    $("screenContainer").focus({ preventScroll: true });
  }
}

function sendText() {
  const input = $("commandInput");
  if (!vm || !vm.is_running() || !input.value.trim()) return;
  vm.keyboard_send_text(input.value + "\n");
  input.value = "";
  input.blur();
}
$("commandDock").addEventListener("pointerdown", (event) => {
  if (event.target.closest("button")) event.preventDefault();
});
$("commandDock").addEventListener("click", (event) => {
  const button = event.target.closest("button[data-shortcut]");
  if (!button) return;
  sendGuestShortcut(button.dataset.shortcut);
});
$("retryButton").addEventListener("click", restartLinux);
$("restartButton").addEventListener("click", restartLinux);
$("keyboardButton").addEventListener("click", () => {
  $("keyboardPanel").hidden = !$("keyboardPanel").hidden;
  if (!$("keyboardPanel").hidden) $("commandInput").focus();
});
$("closeKeyboard").addEventListener("click", () => { $("keyboardPanel").hidden = true; });
$("sendButton").addEventListener("click", sendText);
$("commandInput").addEventListener("keydown", (event) => { if (event.key === "Enter") sendText(); });
$("fullscreenButton").addEventListener("click", async () => {
  const target = $("screenFrame");
  try {
    if (document.fullscreenElement) await document.exitFullscreen();
    else if (target.requestFullscreen) await target.requestFullscreen();
  } catch (_) {}
});
async function showLinux() {
  $("osLauncher").hidden = true;
  document.querySelector(".machine").hidden = false;
  document.body.classList.remove("linux-ready");
  await bootLinux();
}
async function returnToLauncher() {
  if (vm) {
    try { await vm.stop(); await vm.destroy(); } catch (_) {}
    vm = null;
  }
  objectUrls.forEach(URL.revokeObjectURL);
  objectUrls = [];
  starting = false;
  document.body.classList.remove("linux-ready");
  $("keyboardPanel").hidden = true;
  document.querySelector(".machine").hidden = true;
  $("osLauncher").hidden = false;
}
$("runLinuxButton").addEventListener("click", showLinux);
$("exitLauncherButton").addEventListener("click", returnToLauncher);
$("backToOSButton").addEventListener("click", returnToLauncher);
window.addEventListener("online", updateConnection);
window.addEventListener("offline", updateConnection);
updateConnection();
