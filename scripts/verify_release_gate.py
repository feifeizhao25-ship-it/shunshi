#!/usr/bin/env python3
"""Mobile release gate (P0 week 1, release pipeline step 1).

Without arguments it scans the repository's mobile apps and fails when:
  * an Android app's src/main/AndroidManifest.xml lacks android.permission.INTERNET
    (debug/profile manifests are not merged into release builds);
  * app source hard-codes a local/tunnel API address (127.0.0.1, localhost, 10.0.2.2,
    :18490, ngrok) or bakes a default production API origin into API_BASE_URL.

With --apk <file> it inspects a built APK with aapt: the merged manifest must contain
INTERNET, the package must not be debuggable, and no certificate/keystore files may be
bundled (self-signed certificates must not ship in release builds).
"""
from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
INTERNET = "android.permission.INTERNET"
SKIP_DIRS = {"node_modules", "build", ".dart_tool", ".gradle", "Pods", ".git", "test", "tests",
             "integration_test", "__tests__", "e2e", "docs"}
SOURCE_SUFFIXES = {".dart", ".ts", ".tsx", ".js", ".jsx", ".kt", ".swift", ".json"}
LOCAL_ADDRESS = re.compile(r"127\.0\.0\.1|localhost|10\.0\.2\.2|:18490|ngrok", re.I)
BAKED_DEFAULT = re.compile(r"API_BASE_URL['\"]?\s*,\s*defaultValue:\s*['\"]https?://", re.S)
CERT_SUFFIXES = (".pem", ".crt", ".cer", ".der", ".p12", ".pfx", ".bks", ".jks", ".keystore")
ALLOW_MARK = "release-gate:allow"


def walk(base: Path):
    for dirpath, dirnames, filenames in os.walk(base):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS and not d.startswith(".")]
        for name in filenames:
            yield Path(dirpath) / name


def main_manifests() -> list[Path]:
    return sorted(p for p in ROOT.glob("**/android/app/src/main/AndroidManifest.xml")
                  if not (set(p.relative_to(ROOT).parts) & SKIP_DIRS))


def mobile_source_roots() -> list[Path]:
    roots = set()
    for manifest in main_manifests():
        roots.add(manifest.parents[4])  # <app>/android/app/src/main -> <app>
    for pubspec in ROOT.glob("**/pubspec.yaml"):
        if not (set(pubspec.relative_to(ROOT).parts) & SKIP_DIRS) and (pubspec.parent / "lib").is_dir():
            roots.add(pubspec.parent)
    return sorted(roots)


def check_sources() -> list[str]:
    errors = []
    manifests = main_manifests()
    if not manifests:
        errors.append("no android/app/src/main/AndroidManifest.xml found")
    for m in manifests:
        if INTERNET not in m.read_text(encoding="utf-8"):
            errors.append(f"{m.relative_to(ROOT)}: missing {INTERNET}; the release build cannot reach the network")
    for app in mobile_source_roots():
        for sub in ("lib", "src", "app", "components", "constants", "config", "services"):
            base = app / sub
            if not base.is_dir():
                continue
            for f in walk(base):
                if f.suffix not in SOURCE_SUFFIXES:
                    continue
                text = f.read_text(encoding="utf-8", errors="ignore")
                for no, line in enumerate(text.splitlines(), 1):
                    if ALLOW_MARK in line or line.lstrip().startswith(("//", "#", "*", "/*")):
                        continue
                    if LOCAL_ADDRESS.search(line):
                        errors.append(f"{f.relative_to(ROOT)}:{no}: local/tunnel address in app source: {line.strip()[:120]}")
                if BAKED_DEFAULT.search(text):
                    errors.append(f"{f.relative_to(ROOT)}: API_BASE_URL has a baked-in default; inject it at build time")
    return errors


def find_aapt() -> str | None:
    if shutil.which("aapt"):
        return shutil.which("aapt")
    bases = [os.environ.get("ANDROID_HOME"), os.environ.get("ANDROID_SDK_ROOT"),
             str(Path.home() / "Library/Android/sdk"), str(Path.home() / "Android/Sdk")]
    for base in filter(None, bases):
        tools = sorted((Path(base) / "build-tools").glob("*/aapt"))
        if tools:
            return str(tools[-1])
    return None


def check_apk(apk: Path) -> list[str]:
    if not apk.is_file():
        return [f"{apk}: APK not found"]
    aapt = find_aapt()
    if not aapt:
        return ["aapt (Android build-tools) not found; cannot inspect the release APK"]
    errors = []
    perms = subprocess.run([aapt, "dump", "permissions", str(apk)], capture_output=True, text=True, check=True).stdout
    badging = subprocess.run([aapt, "dump", "badging", str(apk)], capture_output=True, text=True, check=True).stdout
    if INTERNET not in perms:
        errors.append(f"{apk.name}: merged manifest lacks {INTERNET}")
    if "application-debuggable" in badging:
        errors.append(f"{apk.name}: debuggable package cannot be a release build")
    with zipfile.ZipFile(apk) as zf:
        certs = [n for n in zf.namelist() if n.lower().endswith(CERT_SUFFIXES) and not n.startswith("META-INF/")]
    if certs:
        errors.append(f"{apk.name}: bundles certificate/key files {certs[:5]}")
    if not errors:
        pkg = next((l for l in badging.splitlines() if l.startswith("package:")), "")
        print(f"OK {apk.name}: INTERNET in merged manifest; not debuggable; no bundled certificates; {pkg}")
    return errors


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apk", type=Path)
    args = ap.parse_args()
    errors = check_apk(args.apk) if args.apk else check_sources()
    for e in errors:
        print(f"FAIL {e}", file=sys.stderr)
    if not errors and not args.apk:
        print(f"OK release gate: {len(main_manifests())} Android main manifests declare INTERNET; "
              f"no local/tunnel or baked-in API addresses in {len(mobile_source_roots())} app source trees")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
