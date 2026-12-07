# on/off — Setup Guide

A beautiful iOS app that turns your Windows PC **on** (Wake-on-LAN) and **off / restart / sleep / lock** from anywhere in the world, with no port forwarding.

---

## How it works

```
 iPhone  ──HTTPS──▶  ntfy.sh (free cloud relay)  ◀──stream──  PC Agent  ──executes──▶  shutdown / sleep / lock
   │
   └──UDP magic packet──▶  PC NIC (Wake-on-LAN) — works when both are on the same WiFi
```

* **Shutdown / restart / sleep / lock** work from anywhere (cell data, hotel WiFi, etc.) because the PC agent keeps an outbound connection open to ntfy.sh.
* **Wake (turn on)** needs either:
  * Same WiFi as the PC, **or**
  * Any always-on device on your home network (another PC, router with WOL, Raspberry Pi) running the same agent — in that case add the "wake" command to the agent (not included by default to keep things simple).

Commands are signed with HMAC-SHA256 using a secret token, so even though the ntfy topic is public, nobody else can trigger your PC.

---

## 1) Install the PC Agent (Windows)

**Requires Python 3.9+.** Download from https://python.org and tick "Add to PATH" during install.

1. Copy the `pc-agent` folder onto the target PC.
2. Open PowerShell inside that folder.
3. Run:
   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass -Force
   .\install.ps1
   ```
4. The script prints a **Topic** and an **Auth token**. Save them — you'll paste them into the iPhone app.
5. The agent now runs automatically on every login (Scheduled Task `OnOffAgent`).

To remove later: `.\uninstall.ps1`.

### Enable Wake-on-LAN on the PC

So the "Wake" button can bring the PC back from off/sleep:

1. **BIOS/UEFI** — enable *Wake on LAN* / *Power On by PCIe* / *ErP = Disabled*.
2. **Windows** — Device Manager → your Ethernet adapter → Properties:
   * *Advanced* tab: enable **Wake on Magic Packet**.
   * *Power Management* tab: tick **Allow this device to wake the computer**.
3. Shut down with `shutdown /s /t 0` once to make sure Fast Startup doesn't interfere; or disable Fast Startup in Power Options.
4. Note the MAC address: `ipconfig /all` → *Physical Address* of your Ethernet NIC.

> Wake-on-LAN usually only works over **Ethernet**. Most WiFi cards don't support it.

---

## 2) Build the iOS IPA (free, without a Mac)

The repo includes a GitHub Actions workflow that builds an unsigned IPA on Apple's free macOS runners.

1. Push this repo to **GitHub** (any account, public or private).
2. Open the repo → **Actions** → **Build unsigned IPA** → *Run workflow*.
3. When it finishes (≈ 3 min), download the artifact **OnOff-unsigned-ipa** → unzip → you get `OnOff-unsigned.ipa`.

---

## 3) Install the IPA on your iPhone 12 Pro Max

An unsigned IPA cannot be installed as-is. Use one of these free methods:

### Option A — Sideloadly (easiest from Windows)

1. Download **Sideloadly** from https://sideloadly.io (Windows build).
2. Install **iTunes** from Apple (not from Microsoft Store — needs the full version for device drivers).
3. Open Sideloadly, drag `OnOff-unsigned.ipa` in, plug your iPhone, sign in with your free Apple ID.
4. Click **Start**. Sideloadly signs and installs the app.
5. On iPhone: **Settings → General → VPN & Device Management** → trust your Apple ID.
6. Every 7 days you'll need to re-sign (free Apple ID limit). With a paid developer account ($99/yr) it lasts 1 year.

### Option B — AltStore

Same idea, slightly fancier UI, supports auto-refresh over WiFi. See https://altstore.io.

---

## 4) Configure the iPhone app

Open **on/off** → gear icon:

| Field | Value |
|-------|-------|
| Name | Any label, e.g. `Gaming PC` |
| MAC address | From `ipconfig /all` on the PC |
| Broadcast IP | Leave as `255.255.255.255` unless your router blocks it |
| Topic | From the `install.ps1` output |
| Auth Token | From the `install.ps1` output |

Save → tap the big power button → pick an action.

---

## Troubleshooting

| Problem | Fix |
|---------|-----|
| "Wake" sends but PC doesn't turn on | BIOS WOL off, or WiFi NIC (WOL needs Ethernet), or Fast Startup eating the shutdown. |
| Shutdown command doesn't fire | Check `pc-agent\agent.log`. Make sure `OnOffAgent` task is running. |
| App says "Server returned 429" | ntfy.sh rate-limit — wait a minute or use your own ntfy server. |
| Lost topic/token | Delete `pc-agent\config.json` and rerun `install.ps1` to get new ones. |

---

## Security notes

* ntfy.sh topics are public. Anyone who guesses your topic can *see* the signed messages, but cannot forge new ones without the auth token.
* Keep the auth token secret. If it leaks, rerun `install.ps1` after deleting `config.json` to rotate it.
* The agent only accepts commands under 2 minutes old (replay protection).
