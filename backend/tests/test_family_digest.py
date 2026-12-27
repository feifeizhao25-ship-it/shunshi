import ast
from datetime import datetime, timezone
from pathlib import Path

from app.family_digest import family_digest


def test_digest_lists_names_and_does_not_send_or_diagnose():
    digest = family_digest(
        [{"name": "甲", "relation": "母亲"}, {"member_name": "乙", "relation": ""}],
        now=datetime(2026, 12, 7, tzinfo=timezone.utc),
    )
    assert digest["text"] == "已记下的家人：甲（母亲）、乙。这是名单，不是健康结论。"
    assert digest["pushed"] is False
    assert digest["channel"] == "in_app"
    assert digest["review_status"] == "待审核"
    assert "健康趋势" not in digest["text"]
    empty = family_digest([])
    assert empty["text"].startswith("还没有记下家人")
    assert empty["pushed"] is False


def test_family_skill_does_not_call_the_model():
    path = Path(__file__).resolve().parents[1] / "app/skills/core_skills.py"
    tree = ast.parse(path.read_text(encoding="utf-8"))
    for node in tree.body:
        if not isinstance(node, ast.ClassDef):
            continue
        for item in node.body:
            if isinstance(item, ast.AsyncFunctionDef) and item.name == "_execute_family_care":
                source = ast.get_source_segment(path.read_text(encoding="utf-8"), item)
                assert "_call_orchestrator" not in source
                assert "family_digest" in source
                return
    raise AssertionError("missing _execute_family_care")
