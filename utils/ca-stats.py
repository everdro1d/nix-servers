#!/usr/bin/env python3

import datetime
import json
import os
import re
import ssl
import subprocess
import sys
import tempfile
import urllib.request

OUT_DIR = "/var/lib/ca-stats"
OUT_FILE = os.path.join(OUT_DIR, "stats.json")
HIST_FILE = os.path.join(OUT_DIR, "history.json")

METRICS_URL = "http://127.0.0.1:9100/metrics"
CRL_DIRECT_URL = "http://ca.srv/crl"
ROOT_CA_FILE = sys.argv[1] if len(sys.argv) > 1 else "/etc/ssl/certs/ca-certificates.crt"

now = datetime.datetime.now(datetime.timezone.utc)
now_ts = now.timestamp()
cutoff_24h = now_ts - 86400
cutoff_48h = now_ts - 172800

# scrape step-ca /metrics
x509_signed = 0
kms_signed = 0
has_x509_metric = False
uptime_seconds = None

try:
    with urllib.request.urlopen(METRICS_URL, timeout=5) as resp:
        metrics_text = resp.read().decode("utf-8", errors="replace")

    for line in metrics_text.splitlines():
        if line.startswith("#") or not line.strip():
            continue
        if line.startswith("step_ca_x509_signed_total") and 'success="true"' in line:
            has_x509_metric = True
            x509_signed += int(float(line.rsplit(" ", 1)[-1]))
        # elif line.startswith("step_ca_kms_signed"):
        #     kms_signed = int(float(line.rsplit(" ", 1)[-1])) # total of all things signed
        elif line.startswith("step_ca_uptime_seconds"):
            uptime_seconds = int(float(line.rsplit(" ", 1)[-1]))
except Exception as e:
    print(f"metrics error: {e}", file=sys.stderr)

# rolling history to calculate 24h delta
history = []
if os.path.exists(HIST_FILE):
    try:
        with open(HIST_FILE, "r") as f:
            history = json.load(f)
    except Exception:
        history = []

history = [h for h in history if h.get("ts", 0) >= cutoff_48h]
history.append({"ts": now_ts, "signed": x509_signed})

recent = [h for h in history if h["ts"] >= cutoff_24h]
issued_24h = 0
if recent:
    issued_24h = recent[0]["signed"]
    for prev, curr in zip(recent, recent[1:]):
        diff = curr["signed"] - prev["signed"]
        if diff >= 0:
            issued_24h += diff
        else:
            issued_24h += curr["signed"]

# get live DER CRL directly (10.233.0.1:8443/1.0/crl)
last_crl = "Unavailable"
revoked_count = 0
try:
    ctx = ssl.create_default_context(cafile=ROOT_CA_FILE)
    with urllib.request.urlopen(CRL_DIRECT_URL, context=ctx, timeout=5) as resp:
        crl_der = resp.read()

    crl_text = subprocess.check_output(
        ["openssl", "crl", "-inform", "DER", "-noout", "-lastupdate", "-text"],
        input=crl_der,
        timeout=5,
    ).decode("utf-8", errors="replace")

    for line in crl_text.splitlines():
        if line.startswith("lastUpdate="):
            last_crl = line.split("=", 1)[-1].strip()
            break

    revoked_count = len(re.findall(r"^\s*Serial Number:", crl_text, flags=re.MULTILINE))
except Exception as e:
    print(f"crl error: {e}", file=sys.stderr)

outstanding = max(0, issued_24h - revoked_count)

def fmt_uptime(sec):
    if sec is None:
        return "Unknown"
    days, rem = divmod(sec, 86400)
    hours, rem = divmod(rem, 3600)
    mins, _ = divmod(rem, 60)
    if days > 0:
        return f"{days}d {hours}h {mins}m"
    return f"{hours}h {mins}m"

payload = {
    "updated_at": now.strftime("%Y-%m-%d %H:%M:%S UTC"),
    "ca_uptime": fmt_uptime(uptime_seconds),
    "last_crl_refresh": last_crl,
    "issued_last_24h": issued_24h,
    "revoked_certs": revoked_count,
    "currently_outstanding": outstanding,
}

os.makedirs(OUT_DIR, exist_ok=True)

fd_h, tmp_h = tempfile.mkstemp(dir=OUT_DIR, prefix=".hist-")
with os.fdopen(fd_h, "w") as f:
    json.dump(history, f)
os.chmod(tmp_h, 0o600)
os.replace(tmp_h, HIST_FILE)

fd_s, tmp_s = tempfile.mkstemp(dir=OUT_DIR, prefix=".stats-")
with os.fdopen(fd_s, "w") as f:
    json.dump(payload, f, indent=2)
os.chmod(tmp_s, 0o644)
os.replace(tmp_s, OUT_FILE)
