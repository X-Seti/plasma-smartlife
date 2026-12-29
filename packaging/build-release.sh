#!/usr/bin/env bash
# X-Seti - Dec 2026 - SmartLife Controller: build the .plasmoid for GitHub and the KDE Store, into dist/
#this belongs in packaging/build-release.sh - Version: 1
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
python3 - <<'P'
import hashlib, json, os, sys, zipfile
k = json.load(open("metadata.json"))["KPlugin"]; ver = k["Version"]; out = f"dist/{k['Id']}-{ver}.plasmoid"
files = ["metadata.json", "LICENSE"] + sorted(os.path.join(r, f) for r, d, fs in os.walk("contents") if "__pycache__" not in r for f in fs)
os.makedirs("dist", exist_ok=True)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for f in files: z.write(f, f)
names = zipfile.ZipFile(out).namelist()
for need in ("metadata.json", "contents/ui/main.qml", "contents/config/main.xml", "contents/code/smartlife.py", "contents/code/setup.sh"):
    if need not in names: sys.exit(f"missing: {need}")
# nothing private may ever be packed
bad = [n for n in names if os.path.basename(n) in ("devices.json", "session.json", "buttons.json", "cloud.json", "request.ini")]
if bad: sys.exit(f"private files in the package: {bad}")
sha = hashlib.sha256(open(out, "rb").read()).hexdigest()
open(out.replace(".plasmoid", ".sha256"), "w").write(f"{sha}  {os.path.basename(out)}\n")
print(f"{out}: {len(names)} files, {os.path.getsize(out) // 1024} kB\nTry it: kpackagetool6 -t Plasma/Applet -i {out}   (-u to update)")
P
