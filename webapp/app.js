const KEY = "onoff.cfg.v1";
const defaultCfg = { name: "", topic: "", authToken: "" };

const $ = sel => document.querySelector(sel);
const body = document.body;

let cfg = loadConfig();
updateDeviceName();

const powerBtn = $("#powerBtn");
const settingsBtn = $("#settingsBtn");
const sheet = $("#settingsSheet");
const form = $("#settingsForm");
const toast = $("#toast");

function loadConfig() {
  try {
    const raw = localStorage.getItem(KEY);
    if (!raw) return { ...defaultCfg };
    return { ...defaultCfg, ...JSON.parse(raw) };
  } catch {
    return { ...defaultCfg };
  }
}

function saveConfig(next) {
  cfg = { ...cfg, ...next };
  localStorage.setItem(KEY, JSON.stringify(cfg));
  updateDeviceName();
}

function updateDeviceName() {
  const el = $("#deviceName");
  el.textContent = cfg.name || (cfg.topic ? "جاهز" : "لم يُضبط");
}

function showToast(text, kind = "success") {
  toast.className = "toast " + kind;
  toast.textContent = text;
  toast.hidden = false;
  clearTimeout(showToast._t);
  showToast._t = setTimeout(() => { toast.hidden = true; }, 2600);
}

settingsBtn.addEventListener("click", openSettings);
sheet.querySelectorAll("[data-close]").forEach(el => el.addEventListener("click", closeSettings));

function openSettings() {
  form.name.value = cfg.name || "";
  form.topic.value = cfg.topic || "";
  form.authToken.value = cfg.authToken || "";
  sheet.hidden = false;
}
function closeSettings() { sheet.hidden = true; }

const toggleAuth = document.getElementById("toggleAuth");
toggleAuth.addEventListener("click", () => {
  const input = form.authToken;
  const show = toggleAuth.querySelector(".eye-show");
  const hide = toggleAuth.querySelector(".eye-hide");
  if (input.type === "password") {
    input.type = "text";
    show.hidden = true;
    hide.hidden = false;
  } else {
    input.type = "password";
    show.hidden = false;
    hide.hidden = true;
  }
});

form.addEventListener("submit", e => {
  e.preventDefault();
  const data = Object.fromEntries(new FormData(form).entries());
  if (!data.topic || !data.authToken) {
    showToast("عبي Topic و Auth Token", "warn");
    return;
  }
  saveConfig(data);
  closeSettings();
  showToast("تم الحفظ", "success");
});

// HMAC-SHA256 hex
async function hmacHex(key, body) {
  const enc = new TextEncoder();
  const k = await crypto.subtle.importKey(
    "raw", enc.encode(key),
    { name: "HMAC", hash: "SHA-256" },
    false, ["sign"]
  );
  const sig = await crypto.subtle.sign("HMAC", k, enc.encode(body));
  return Array.from(new Uint8Array(sig))
    .map(b => b.toString(16).padStart(2, "0"))
    .join("");
}

async function sendCommand(cmd) {
  if (!cfg.topic || !cfg.authToken) {
    openSettings();
    return;
  }
  const ts = Math.floor(Date.now() / 1000);
  const sig = await hmacHex(cfg.authToken, `${cmd}|${ts}`);
  const payload = { type: "command", cmd, ts, sig };

  body.classList.add("is-sending");
  try {
    const res = await fetch(`https://ntfy.sh/${encodeURIComponent(cfg.topic)}`, {
      method: "POST",
      headers: { "Title": "on-off", "Tags": "power" },
      body: JSON.stringify(payload),
    });
    if (!res.ok) throw new Error("HTTP " + res.status);
    showToast(labelOf(cmd) + " — أُرسل", "success");
    if (cmd === "shutdown" || cmd === "sleep") body.classList.remove("is-on");
    if (cmd === "__wake") body.classList.add("is-on");
  } catch (err) {
    showToast("فشل: " + err.message, "error");
  } finally {
    body.classList.remove("is-sending");
  }
}

function labelOf(cmd) {
  return {
    shutdown: "إطفاء",
    restart: "إعادة تشغيل",
    sleep: "نوم",
    lock: "قفل",
    cancel: "إلغاء الإطفاء",
    __wake: "تشغيل",
  }[cmd] || cmd;
}

// Power button opens action menu
powerBtn.addEventListener("click", showPowerMenu);

function showPowerMenu() {
  if (!cfg.topic || !cfg.authToken) { openSettings(); return; }
  const actions = [
    { label: "تشغيل (Wake)", cmd: "__wake" },
    { label: "إطفاء", cmd: "shutdown", destructive: true },
    { label: "إعادة تشغيل", cmd: "restart" },
    { label: "نوم", cmd: "sleep" },
    { label: "قفل الشاشة", cmd: "lock" },
    { label: "إلغاء الإطفاء المعلق", cmd: "cancel" },
  ];
  const el = document.createElement("div");
  el.className = "action-sheet";
  el.innerHTML = `<div class="bg"></div><div class="items"></div>`;
  const items = el.querySelector(".items");
  actions.forEach(a => {
    const b = document.createElement("button");
    b.textContent = a.label;
    if (a.destructive) b.className = "destructive";
    b.onclick = () => { el.remove(); sendCommand(a.cmd); };
    items.appendChild(b);
  });
  const cancel = document.createElement("button");
  cancel.textContent = "إلغاء";
  cancel.className = "cancel";
  cancel.onclick = () => el.remove();
  items.appendChild(cancel);
  el.querySelector(".bg").onclick = () => el.remove();
  document.body.appendChild(el);
}

// Quick action buttons
document.querySelectorAll(".qa").forEach(btn => {
  btn.addEventListener("click", () => sendCommand(btn.dataset.cmd));
});

// Register service worker for offline / PWA install
if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("sw.js").catch(() => {});
}
