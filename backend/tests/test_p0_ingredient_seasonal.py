"""拍照识食材后的当季节气搭配，并保留审核与禁忌护栏。"""
import pytest

pytestmark = pytest.mark.signed_in

CLOCK = {"X-Shunshi-Test-Now": "2026-12-23T08:00:00+08:00"}


def test_scan_by_name_includes_seasonal_pairing(client):
    data = client.post(
        "/api/v1/ingredient-scan/scan",
        json={"ingredient_name": "枸杞"},
        headers=CLOCK,
    ).json()["data"]
    pairing = data["seasonal_pairing"]
    assert pairing["title"] == "当季节气搭配"
    assert pairing["term"]
    assert pairing["advice"]
    assert pairing["alternatives"]
    assert pairing["recipe"]["id"]
    assert pairing["recipe"]["path"].startswith("/recipe-detail/")
    assert pairing["review_status"] == "待审核"
    assert "不构成医疗诊断" in pairing["disclaimer"]
    assert pairing["ai_generated"] is False


def test_pregnancy_pairing_filters_hawthorn(client):
    data = client.post(
        "/api/v1/ingredient-scan/scan",
        json={"ingredient_name": "山楂", "life_stage": "孕期"},
        headers=CLOCK,
    ).json()["data"]
    pairing = data["seasonal_pairing"]
    blob = str(pairing)
    assert "山楂" not in "".join(pairing["alternatives"])
    recipe = pairing.get("recipe") or {}
    assert "山楂" not in str(recipe.get("name") or "")
    assert "孕" in blob or pairing["audience_notes"]


def test_chronic_pairing_keeps_caution(client):
    data = client.post(
        "/api/v1/ingredient-scan/scan",
        json={"ingredient_name": "山药", "life_stage": "慢性病"},
        headers=CLOCK,
    ).json()["data"]
    notes = " ".join(data["seasonal_pairing"]["audience_notes"])
    assert "医生" in notes


def test_image_scan_still_fail_closed_without_moderation(client, monkeypatch):
    monkeypatch.delenv("SHUNSHI_MINIMAX_API_KEY", raising=False)
    monkeypatch.delenv("MINIMAX_API_KEY", raising=False)
    monkeypatch.delenv("MINIMAX_CN_API_KEY", raising=False)
    monkeypatch.delenv("SHUNSHI_MINIMAX_CN_API_KEY", raising=False)
    response = client.post(
        "/api/v1/ingredient-scan/scan",
        json={"image_url": "https://example.com/ingredient.jpg"},
    )
    assert response.status_code == 503


def test_pairing_helper_does_not_call_model():
    from app.services.multimodal.image import pairing_after_recognition

    pairing = pairing_after_recognition("山药")
    assert pairing["title"] == "当季节气搭配"
    assert pairing["ai_generated"] is False
