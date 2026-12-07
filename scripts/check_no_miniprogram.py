#!/usr/bin/env python3
"""本轮不做微信小程序。仓库里不能出现小程序工程。"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
NAMES = {"project.config.json", "project.private.config.json"}


def main() -> int:
    hits: list[str] = []
    for path in ROOT.rglob("*"):
        if any(part in {".git", "node_modules", ".dart_tool"} for part in path.parts):
            continue
        if path.is_dir() and path.name == "miniprogram":
            hits.append(str(path.relative_to(ROOT)))
        elif path.is_file() and path.name in NAMES:
            hits.append(str(path.relative_to(ROOT)))
    if hits:
        print("发现小程序工程：")
        for hit in hits:
            print(f"- {hit}")
        return 1
    print("没有微信小程序工程。本轮不做小程序。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
