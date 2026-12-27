"""List static app routes for a manual screenshot run.

Capture itself is ui-tests/playwright/route-screenshots.spec.ts.
This file does not write images. A route that does not render is a failed test,
not a stand-in picture. There is no nightly schedule and no invented sign-in.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APPS = ("android-cn", "android-global")
_PATH = re.compile(r"path:\s*'([^']*)'")


def static_routes(app: str) -> list[str]:
    text = (ROOT / app / "lib/core/router/app_router.dart").read_text(encoding="utf-8")
    seen: list[str] = []
    for match in _PATH.finditer(text):
        path = match.group(1)
        if not path.startswith("/") or ":" in path:
            continue
        if path not in seen:
            seen.append(path)
    return seen


def route_rows() -> list[dict[str, str]]:
    rows = []
    for app in APPS:
        for route in static_routes(app):
            rows.append({"app": app, "route": route})
    return rows


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args(argv)
    rows = route_rows()
    if args.json:
        json.dump(rows, sys.stdout, ensure_ascii=False)
        sys.stdout.write("\n")
        return 0 if rows else 1
    if args.check:
        workflow = (ROOT / ".github/workflows/route-screenshots.yml").read_text(encoding="utf-8")
        spec = (ROOT / "ui-tests/playwright/route-screenshots.spec.ts").read_text(encoding="utf-8")
        if "workflow_dispatch" not in workflow:
            print("workflow is not manually triggered", file=sys.stderr)
            return 1
        if re.search(r"^\s*schedule\s*:", workflow, re.M):
            print("nightly schedule is not part of this gate", file=sys.stderr)
            return 1
        if "test.skip" in spec:
            print("screenshot test skips instead of failing", file=sys.stderr)
            return 1
        if not rows:
            print("no routes", file=sys.stderr)
            return 1
        print(f"{len(rows)} static routes")
        return 0
    for row in rows:
        print(f"{row['app']}\t{row['route']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
