#!/usr/bin/env python3
"""WCAG 自查的一小段：新页面的返回按钮要有名字，主按钮点击高度至少 48。

这不是 WCAG 2.2 AA 认证。对比度、焦点环和真机朗读仍要另查，这里不编认证结果。
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PAGES = (
    ROOT / "android-cn" / "lib" / "presentation" / "pages" / "profile" / "portrait_page.dart",
    ROOT / "ios-cn" / "lib" / "presentation" / "pages" / "profile" / "portrait_page.dart",
)


def main() -> int:
    problems: list[str] = []
    for path in PAGES:
        text = path.read_text(encoding="utf-8")
        if "tooltip: '返回'" not in text:
            problems.append(f"{path.relative_to(ROOT)}: 返回按钮没有 tooltip")
        if "height: 48" not in text or "portrait-save" not in text:
            problems.append(f"{path.relative_to(ROOT)}: 保存按钮点击高度不到 48")
    if problems:
        print("WCAG 自查没有通过：")
        for line in problems:
            print(f"- {line}")
        return 1
    print("WCAG 自查通过画像页的返回名称和 48 点保存按钮。这不是认证。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
