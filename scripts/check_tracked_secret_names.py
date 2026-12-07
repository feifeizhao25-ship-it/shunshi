#!/usr/bin/env python3
"""被 git 跟踪的密钥文件名。只看文件名，不打开文件。"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def tracked_secret_names() -> list[str]:
    out = subprocess.check_output(["git", "ls-files"], cwd=ROOT, text=True)
    hits: list[str] = []
    for line in out.splitlines():
        name = Path(line).name
        if name.endswith(".env.example") or name.endswith(".env.sample"):
            continue
        if name == ".env" or name.startswith(".env.") or name.endswith(".env"):
            hits.append(line)
        elif name.endswith((".jks", ".keystore", ".p12", ".pem")):
            hits.append(line)
        elif name in {"credentials.json", "service-account.json"}:
            hits.append(line)
        elif "DO_NOT_COMMIT" in name or "SECRETS_DO_NOT_SHARE" in name:
            hits.append(line)
    return hits


def main() -> int:
    hits = tracked_secret_names()
    if hits:
        print("跟踪了密钥文件名：")
        for hit in hits:
            print(hit)
        return 1
    print("没有跟踪密钥文件名。没有打开这些文件。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
