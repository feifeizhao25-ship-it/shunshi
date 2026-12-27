"""REQ-D4S-19: this repository must not carry another product's tree or a secret file.

The energy repository's old directory is not in this checkout, so it is not inspected here.
"""
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def test_this_repo_has_no_other_product_tree_or_secret_file():
    for name in ("energy", "jianji"):
        assert not (ROOT / name).exists(), name
    tracked = subprocess.check_output(["git", "ls-files"], cwd=ROOT, text=True).splitlines()
    bad = []
    for path in tracked:
        low = path.lower()
        if low.endswith((".jks", ".keystore")) or low.endswith("_do_not_commit"):
            bad.append(path)
        if path == ".env" or (path.startswith(".env.") and path != ".env.example"):
            bad.append(path)
    assert bad == []
