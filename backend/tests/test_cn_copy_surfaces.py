"""Copy gates for the 2026-11-10 leftover CN surfaces.

Profile streak matches the achievement wording, both CN login pages use the
specified slogan, constitution result pages do not present a diagnosis, and
the family skill guide describes jiahe as on sale after the 2026-12-27 pricing.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

RESULT_PAGES = [
    "android-cn/lib/presentation/pages/constitution_report",
    "ios-cn/lib/presentation/pages/constitution_report",
    "android-cn/lib/presentation/pages/constitution/constitution_test_v2.dart",
    "ios-cn/lib/presentation/pages/constitution/constitution_test_v2.dart",
    "ios-cn/lib/presentation/pages/constitution/constitution_test_page.dart",
    "android-cn/lib/presentation/pages/solar/constitution_test_page.dart",
    "ios-cn/lib/presentation/pages/solar/constitution_test_page.dart",
    "android-cn/lib/presentation/pages/body_type/body_type_essence_page.dart",
    "ios-cn/lib/presentation/pages/body_type/body_type_essence_page.dart",
    "android-cn/lib/presentation/pages/body_type/body_type_essence_v2.dart",
]

# Result screens must not title the outcome as a constitution or pattern diagnosis.
RESULT_BANNED = (
    "您的体质",
    "你的体质",
    "体质类型",
    "体质本质",
    "体质得分",
    "体质评分",
    "体质强弱",
    "证型",
)

SLOGAN = "跟着节气，把日子过得舒服一点"


def _dart_files(rel: str):
    path = ROOT / rel
    if path.is_file():
        yield path
        return
    yield from path.rglob("*.dart")


def test_achievement_tip_badges_and_milestone_are_not_streak_gamification():
    for rel in (
        "android-cn/lib/presentation/pages/achievement/achievement_page_v2.dart",
        "ios-cn/lib/presentation/pages/achievement/achievement_page_v2.dart",
    ):
        text = (ROOT / rel).read_text(encoding="utf-8")
        assert "坚持每天打卡" not in text, rel
        assert "已记下" in text, rel

    game = (ROOT / "backend/app/router/gamification.py").read_text(encoding="utf-8")
    visible = [
        line for line in game.splitlines()
        if '"description":' in line or "milestone_message =" in line
    ]
    assert visible, "expected badge descriptions and a milestone message"
    for line in visible:
        assert "连续打卡" not in line, line
        assert "坚持每天打卡" not in line, line
    assert any("已记下" in line for line in visible)

    ai = (ROOT / "backend/app/router/ai_content.py").read_text(encoding="utf-8")
    start = ai.index('"id": "tpl_milestone"')
    block = ai[start:ai.index('"tone":', start)]
    template = block[block.index('"template_cn"'):block.index('"template_en"')]
    assert "连续打卡" not in template
    assert "体质调理" not in template
    assert "已记下" in template or "记下" in template


def test_widget_catalog_uses_noted_days_not_streak_gamification():
    text = (ROOT / "backend/app/router/widget.py").read_text(encoding="utf-8")
    start = text.index('"id": "checkin_streak"')
    entry = text[start:text.index("}", start)]
    assert "连续打卡" not in entry
    assert "打卡连续天数" not in entry
    assert "已记下" in entry
    summary = text[text.index('"/data/checkin-streak"'):text.index("async def get_checkin_widget")]
    assert "连续打卡" not in summary
    assert "打卡连续天数" not in summary
    assert "已记下" in summary
    assert '"id": "checkin_streak"' in text
    assert '"/data/checkin-streak"' in text
    assert "DAILY_TIPS" in text
    assert "立春之后，宜保持心情舒畅" in text
    assert "肝气升发" not in text
    assert "胆经" not in text


def test_profile_streak_matches_achievement_wording():
    profile = (ROOT / "android-cn/lib/presentation/pages/profile/profile_page_v2.dart").read_text(encoding="utf-8")
    achievement = (ROOT / "android-cn/lib/presentation/pages/achievement/achievement_page_v2.dart").read_text(encoding="utf-8")
    assert "连续打卡" not in profile
    assert "已记下 $_checkinDays 天" in profile
    assert "已记下" in achievement


def test_cn_login_slogan():
    for rel in (
        "android-cn/lib/presentation/pages/login/login_page.dart",
        "ios-cn/lib/presentation/pages/login/login_page.dart",
    ):
        text = (ROOT / rel).read_text(encoding="utf-8")
        assert SLOGAN in text, rel
        assert "顺应时节，安排作息" not in text, rel


def test_result_pages_are_habit_tendency_not_diagnosis():
    hits = []
    for rel in RESULT_PAGES:
        for path in _dart_files(rel):
            for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                stripped = line.strip()
                if stripped.startswith("//") or stripped.startswith("///"):
                    continue
                for token in RESULT_BANNED:
                    if token in line:
                        hits.append(f"{path.relative_to(ROOT)}:{n}: {token}")
    assert hits == [], "\n".join(hits)


def test_privacy_date_follows_the_latest_body_edit():
    # Body last changed in 427160db (2026-11-10): 体质测试结果 → 节气生活习惯自测结果.
    for rel in (
        "android-cn/lib/presentation/pages/legal/privacy_policy_page.dart",
        "ios-cn/lib/presentation/pages/legal/privacy_policy_page.dart",
    ):
        text = (ROOT / rel).read_text(encoding="utf-8")
        assert "最后更新日期：2026年11月10日" in text, rel
        assert "2026年10月23日" not in text, rel
        assert "节气生活习惯自测结果" in text, rel


def test_family_guide_says_jiahe_is_on_sale():
    sub = (ROOT / "backend/app/router/subscription.py").read_text(encoding="utf-8")
    marker = '"id": "jiahe"'
    start = sub.index(marker)
    block = sub[start:start + 400]
    assert '"on_sale": True' in block
    assert '"price": 128' in block
    assert '"price_yearly": 1280' in block
    for rel in (
        "android-cn/docs/SKILLS_USER_GUIDE.md",
        "ios-cn/docs/SKILLS_USER_GUIDE.md",
    ):
        text = (ROOT / rel).read_text(encoding="utf-8")
        assert "尚未开售" not in text, rel
        assert "家和版" in text, rel
        assert "¥128/月" in text, rel
        assert "¥1280/年" in text, rel
        assert "3 人（含购买人）" in text, rel
