"""REQ-D4S-18 / B2-D4-SS-16-1: manual screenshot gate fails closed and is not nightly."""
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts/capture_route_screenshots.py"


def _run(*args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [sys.executable, str(SCRIPT), *args],
        cwd=ROOT,
        text=True,
        capture_output=True,
        check=False,
    )


def test_static_routes_come_from_both_apps():
    result = _run("--json")
    assert result.returncode == 0, result.stderr
    rows = json.loads(result.stdout)
    apps = {row["app"] for row in rows}
    assert apps == {"android-cn", "android-global"}
    for row in rows:
        assert row["route"].startswith("/")
        assert ":" not in row["route"]
    assert any(row["route"] == "/login" and row["app"] == "android-cn" for row in rows)
    assert any(row["route"] == "/login" and row["app"] == "android-global" for row in rows)


def test_gate_is_manual_and_does_not_skip():
    result = _run("--check")
    assert result.returncode == 0, result.stderr
    workflow = (ROOT / ".github/workflows/route-screenshots.yml").read_text(encoding="utf-8")
    assert "workflow_dispatch" in workflow
    assert "schedule:" not in workflow
    assert "upload-artifact" in workflow
    spec = (ROOT / "ui-tests/playwright/route-screenshots.spec.ts").read_text(encoding="utf-8")
    assert "test.skip" not in spec
    assert "#app-readable-copy" in spec
