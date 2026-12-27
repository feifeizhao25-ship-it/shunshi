"""Phase-1 dedicated image mapping for CN 顺时 seed data."""
from pathlib import Path
import sqlite3
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

from dedicated_image_map import (  # noqa: E402
    IMAGE_BY_ID,
    IMAGE_BY_TITLE,
    PHASE1_DEDICATED_FILES,
    image_for,
)


def test_phase1_has_71_dedicated_files():
    assert len(PHASE1_DEDICATED_FILES) == 71
    static_dir = ROOT / "app" / "static" / "images" / "dedicated"
    android_dir = ROOT.parent / "android-cn" / "assets" / "images" / "dedicated"
    ios_dir = ROOT.parent / "ios-cn" / "assets" / "images" / "dedicated"
    for name in PHASE1_DEDICATED_FILES:
        assert (static_dir / name).is_file(), name
        assert (android_dir / name).is_file(), name
        assert (ios_dir / name).is_file(), name


def test_core_food_tea_and_hegu_mappings():
    assert image_for("food-002", "红枣桂圆粥").endswith("food_jujube_longan_porridge.jpg")
    assert image_for("seed-ft-001", "山药枸杞粥").endswith("food_yam_goji_porridge.jpg")
    assert image_for("seed_tea_001", "菊花茶").endswith("tea_001.jpg")
    assert image_for(title="薏米红豆茶").endswith("tea_022.jpg")
    assert image_for(title="合谷穴").endswith("acu_003.jpg")
    assert image_for(title="合谷").endswith("acu_003.jpg")
    assert "cat_acu_hegu" not in image_for(title="合谷穴")


def test_pending_phase2_items_are_not_mapped_to_missing_files():
    assert image_for("food-005", "生姜红糖水") == ""
    mapped_paths = set(IMAGE_BY_ID.values()) | set(IMAGE_BY_TITLE.values())
    repo = ROOT.parent
    for path in mapped_paths:
        if path.startswith("assets/images/dedicated/"):
            name = path.rsplit("/", 1)[-1]
            assert name in PHASE1_DEDICATED_FILES
            assert (repo / "android-cn" / path).is_file()


def test_seed_contents_writes_image_url(tmp_path):
    db_path = tmp_path / "shunshi.db"
    conn = sqlite3.connect(db_path)
    conn.execute(
        """
        CREATE TABLE contents (
            id TEXT PRIMARY KEY,
            title TEXT,
            description TEXT,
            type TEXT,
            category TEXT,
            tags TEXT,
            difficulty TEXT,
            time TEXT,
            duration TEXT,
            ingredients TEXT,
            steps TEXT,
            location TEXT,
            method TEXT,
            effect TEXT,
            benefits TEXT,
            best_time TEXT,
            season_tag TEXT,
            locale TEXT,
            view_count INTEGER,
            like_count INTEGER,
            is_premium INTEGER,
            created_at TEXT,
            image_url TEXT
        )
        """
    )
    conn.commit()
    conn.close()

    import importlib.util

    spec = importlib.util.spec_from_file_location(
        "seed_contents", ROOT / "scripts" / "seed_contents.py"
    )
    seed_contents = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(seed_contents)
    seed_contents.DB_PATH = db_path
    seed_contents.seed()

    conn = sqlite3.connect(db_path)
    rows = dict(conn.execute("SELECT id, image_url FROM contents").fetchall())
    conn.close()
    assert rows["seed-ft-001"].endswith("food_yam_goji_porridge.jpg")
    assert rows["seed-ft-005"].endswith("food_angelica_ginger_lamb_soup.jpg")
    assert rows["seed-tea-001"].endswith("cat_tea_juhua.webp")
    assert rows["seed-sleep-002"].endswith("food_lily_lotus_porridge.jpg")
    # Phase 2 items stay empty rather than reusing another dish photo.
    assert rows["seed-ex-001"] in ("", None)
