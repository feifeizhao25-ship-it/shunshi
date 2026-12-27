from pathlib import Path

from app.wearable_gate import wearable_routes_open

ROOT = Path(__file__).resolve().parents[2]


def test_wearable_routes_stay_off(monkeypatch):
    monkeypatch.delenv("WEARABLE_ROUTES", raising=False)
    assert wearable_routes_open() is False
    monkeypatch.setenv("WEARABLE_ROUTES", "true")
    assert wearable_routes_open() is True


def test_app_main_does_not_mount_the_wearable_router():
    text = (ROOT / "backend" / "app" / "main.py").read_text(encoding="utf-8")
    assert "wearable" not in text
