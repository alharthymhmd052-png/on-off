"""
on/off PC Agent
Listens for commands via ntfy.sh and executes power actions on Windows.
"""
import json
import os
import sys
import time
import socket
import hmac
import hashlib
import subprocess
import logging
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import URLError, HTTPError

CONFIG_PATH = Path(__file__).parent / "config.json"
LOG_PATH = Path(__file__).parent / "agent.log"

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    handlers=[logging.FileHandler(LOG_PATH, encoding="utf-8"), logging.StreamHandler()],
)
log = logging.getLogger("on-off-agent")


def load_config():
    if not CONFIG_PATH.exists():
        log.error("Missing config.json. Run install.ps1 first.")
        sys.exit(1)
    with open(CONFIG_PATH, "r", encoding="utf-8") as f:
        return json.load(f)


def verify(cfg, payload):
    token = cfg.get("auth_token", "")
    if not token:
        return True
    sig = payload.get("sig", "")
    body = payload.get("cmd", "") + "|" + str(payload.get("ts", ""))
    expected = hmac.new(token.encode(), body.encode(), hashlib.sha256).hexdigest()
    if not hmac.compare_digest(sig, expected):
        log.warning("Signature mismatch, ignoring command.")
        return False
    try:
        ts = int(payload.get("ts", 0))
        if abs(time.time() - ts) > 120:
            log.warning("Stale command (ts drift > 120s), ignoring.")
            return False
    except (TypeError, ValueError):
        return False
    return True


def run_command(cmd):
    log.info("Executing command: %s", cmd)
    if cmd == "shutdown":
        subprocess.Popen(["shutdown", "/s", "/t", "5", "/c", "on/off: shutting down"])
    elif cmd == "restart":
        subprocess.Popen(["shutdown", "/r", "/t", "5", "/c", "on/off: restarting"])
    elif cmd == "sleep":
        subprocess.Popen(
            ["rundll32.exe", "powrprof.dll,SetSuspendState", "0,1,0"]
        )
    elif cmd == "lock":
        subprocess.Popen(["rundll32.exe", "user32.dll,LockWorkStation"])
    elif cmd == "cancel":
        subprocess.Popen(["shutdown", "/a"])
    elif cmd == "ping":
        pass
    else:
        log.warning("Unknown command: %s", cmd)


def publish_status(cfg, state):
    topic = cfg["topic"]
    try:
        hostname = socket.gethostname()
        body = json.dumps({"type": "status", "host": hostname, "state": state}).encode()
        req = Request(
            f"https://ntfy.sh/{topic}",
            data=body,
            headers={"Title": "on/off-status", "Tags": "status"},
            method="POST",
        )
        urlopen(req, timeout=10).read()
    except Exception as e:
        log.debug("Could not publish status: %s", e)


def stream_commands(cfg):
    topic = cfg["topic"]
    url = f"https://ntfy.sh/{topic}/json"
    log.info("Subscribing to ntfy topic: %s", topic)
    req = Request(url, headers={"Accept": "application/x-ndjson"})
    with urlopen(req, timeout=None) as resp:
        for raw in resp:
            line = raw.decode("utf-8", errors="ignore").strip()
            if not line:
                continue
            try:
                msg = json.loads(line)
            except json.JSONDecodeError:
                continue
            if msg.get("event") != "message":
                continue
            body = msg.get("message", "")
            try:
                payload = json.loads(body)
            except json.JSONDecodeError:
                continue
            if payload.get("type") != "command":
                continue
            if not verify(cfg, payload):
                continue
            run_command(payload.get("cmd", ""))


def main():
    cfg = load_config()
    publish_status(cfg, "online")
    backoff = 2
    while True:
        try:
            stream_commands(cfg)
        except (URLError, HTTPError, socket.timeout, ConnectionError) as e:
            log.warning("Connection error: %s. Retrying in %ds", e, backoff)
            time.sleep(backoff)
            backoff = min(backoff * 2, 60)
        except KeyboardInterrupt:
            log.info("Shutting down agent.")
            break
        except Exception as e:
            log.exception("Unexpected error: %s", e)
            time.sleep(5)


if __name__ == "__main__":
    main()
