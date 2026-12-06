#!/usr/bin/env python3
"""核对节气表：客户端写死的日期必须和 backend/app/data/solar_terms.json 一致。

这个脚本只读仓库里的表，不访问香港天文台，也不改任何文件。
线上和天文台公报对一次，仍需要另做，这里不编那个结果。
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
JSON_PATH = ROOT / "backend" / "app" / "data" / "solar_terms.json"
DART_PATHS = (
    ROOT / "android-cn" / "lib" / "core" / "solar_term" / "solar_term_table.dart",
    ROOT / "ios-cn" / "lib" / "core" / "solar_term" / "solar_term_table.dart",
)
ROW = re.compile(r"SolarTermDate\('(\d{4}-\d{2}-\d{2})',\s*'([^']+)'\)")


def json_rows() -> list[tuple[str, str]]:
    payload = json.loads(JSON_PATH.read_text(encoding="utf-8"))
    return [(item["date"], item["name"]) for item in payload["terms"]]


def dart_rows(path: Path) -> list[tuple[str, str]]:
    return ROW.findall(path.read_text(encoding="utf-8"))


def main() -> int:
    expected = json_rows()
    problems: list[str] = []
    if len(expected) < 24:
        problems.append(f"{JSON_PATH}: 条目少于 24")
    for path in DART_PATHS:
        got = dart_rows(path)
        if got != expected:
            problems.append(f"{path.relative_to(ROOT)}: 与 {JSON_PATH.name} 不一致（json {len(expected)} 条，dart {len(got)} 条）")
    if problems:
        print("节气核对没有通过：")
        for line in problems:
            print(f"- {line}")
        return 1
    print(f"节气核对通过：{len(expected)} 条，安卓和 iOS 与 solar_terms.json 一致。未连接香港天文台。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
