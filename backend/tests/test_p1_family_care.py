"""家庭成员档案、节气关怀、数据隔离与席位上限。"""
import pytest

from app.entitlements import get_registry

pytestmark = pytest.mark.signed_in

CLOCK = {"X-Shunshi-Test-Now": "2026-12-23T08:00:00+08:00"}


def test_registry_family_people_limit_stays_three():
    assert get_registry()["tiers"]["family"]["collaboration"]["family_members"] == 3


def test_empty_family_returns_chinese_hint(client):
    data = client.get("/api/v1/family").json()
    assert data["members"] == []
    assert data["people_limit"] == 3
    assert data["relation_cap"] == 2
    hint = data["empty_hint"] or ""
    assert hint
    assert "家庭" in hint
    assert "示例" not in hint
    assert "妈妈" not in hint


def test_member_profile_and_seasonal_care_are_isolated(client):
    first = client.post("/api/v1/family/members", json={"name": "家人甲", "relation": "parent", "age": 60})
    second = client.post("/api/v1/family/members", json={"name": "家人乙", "relation": "child", "age": 12})
    assert first.status_code == 200, first.text
    assert second.status_code == 200, second.text
    a = first.json()["id"]
    b = second.json()["id"]

    saved = client.patch(
        f"/api/v1/family/members/{a}/profile",
        json={"diet_notes": "晚饭清淡", "rest_notes": "晚上十点前休息", "taboo_notes": "不吃香菜"},
    )
    assert saved.status_code == 200, saved.text
    other = client.patch(
        f"/api/v1/family/members/{b}/profile",
        json={"diet_notes": "午饭多一点青菜", "rest_notes": "按时睡觉", "taboo_notes": "少喝甜饮料"},
    )
    assert other.status_code == 200, other.text

    care_a = client.get(f"/api/v1/family/members/{a}/seasonal-care", headers=CLOCK).json()["data"]
    care_b = client.get(f"/api/v1/family/members/{b}/seasonal-care", headers=CLOCK).json()["data"]
    assert care_a["member_id"] == a
    assert care_b["member_id"] == b
    assert "晚饭清淡" in care_a["diet"]
    assert "不吃香菜" in care_a["taboo"]
    assert "晚饭清淡" not in care_b["diet"]
    assert "不吃香菜" not in care_b["taboo"]
    assert "午饭多一点青菜" in care_b["diet"]
    assert "不构成医疗诊断" in care_a["disclaimer"]
    blob = str(care_a) + str(care_b)
    for banned in ("排毒", "祛湿", "调理", "治疗", "体质诊断"):
        assert banned not in blob

    missing = client.get("/api/v1/family/members/member_not_owned/seasonal-care")
    assert missing.status_code == 404


def test_cannot_read_another_users_member(client):
    created = client.post("/api/v1/family/members", json={"name": "家人丙", "relation": "spouse"})
    assert created.status_code == 200, created.text
    member_id = created.json()["id"]

    from app.main import app
    from tests.signed_in_client import SignedInClient

    other = SignedInClient(app)
    stolen = other.get(
        f"/api/v1/family/members/{member_id}",
        params={"user_id": "family-care-other-user"},
    )
    assert stolen.status_code == 404
    stolen_care = other.get(
        f"/api/v1/family/members/{member_id}/seasonal-care",
        params={"user_id": "family-care-other-user"},
    )
    assert stolen_care.status_code == 404
