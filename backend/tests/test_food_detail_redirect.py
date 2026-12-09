"""REQ-D4S-16: international food detail no longer opens the hardcoded recipe page."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_international_food_detail_redirects_to_category():
    for app in ("android-global", "ios-global"):
        text = (ROOT / app / "lib/core/router/app_router.dart").read_text(encoding="utf-8")
        assert "path: '/food-detail', redirect: (context, state) => '/wellness-category/food_therapy'" in text
        assert "FoodDetailPage(" not in text
