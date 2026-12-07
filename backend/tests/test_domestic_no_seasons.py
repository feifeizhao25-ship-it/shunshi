import subprocess
import sys
from pathlib import Path

from app.domestic_alias import rewrite_domestic_path


def test_domestic_alias_keeps_the_old_handler_path():
    assert rewrite_domestic_path("/api/v1/shunshi/home/dashboard") == "/api/v1/seasons/home/dashboard"
    assert rewrite_domestic_path("/api/v1/shunshi") == "/api/v1/seasons"
    assert rewrite_domestic_path("/api/v1/seasons/home/dashboard") == "/api/v1/seasons/home/dashboard"


def test_domestic_build_inputs_have_no_seasons_brand():
    script = Path(__file__).resolve().parents[2] / "scripts/verify_no_seasons_domestic.py"
    result = subprocess.run([sys.executable, str(script)], check=False, capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr
