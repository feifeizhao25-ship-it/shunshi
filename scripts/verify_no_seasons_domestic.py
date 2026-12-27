#!/usr/bin/env python3
"""国内版构建输入里不能再出现 seasons / SEASONS。

包名和 Bundle ID 保持 com.shunshi.app，不在这里改写。
扫描显示名、资源文件名，以及会打进安装包的字符串（界面文案和接口路径）。
import 路径和注释不打进发布包，不在这次扫描里。
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APPS = ("android-cn", "ios-cn")
WORD = re.compile(r"seasons", re.I)
LIT = re.compile(r"""(?P<q>['"])(?P<body>(?:\\.|(?!(?P=q)).)*)(?P=q)""", re.S)
BUNDLE = "com.shunshi.app"


def _text(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="ignore")


def scan_identity(app: Path) -> list[str]:
    hits = []
    gradle = app / "android/app/build.gradle.kts"
    if gradle.exists():
        body = _text(gradle)
        if f'applicationId = "{BUNDLE}"' not in body and f"applicationId = '{BUNDLE}'" not in body:
            hits.append(f"{gradle}: applicationId 不是 {BUNDLE}")
        if WORD.search(body):
            hits.append(f"{gradle}: 含有 seasons")
    for plist in (app / "ios/Runner").glob("Info*.plist"):
        body = _text(plist)
        if WORD.search(body):
            hits.append(f"{plist}: 含有 seasons")
        if "<key>CFBundleDisplayName</key>" in body and "顺时" not in body and "shunshi" not in body.lower():
            hits.append(f"{plist}: 显示名不是顺时")
    pbx = app / "ios/Runner.xcodeproj/project.pbxproj"
    if pbx.exists():
        body = _text(pbx)
        if f"PRODUCT_BUNDLE_IDENTIFIER = {BUNDLE};" not in body:
            hits.append(f"{pbx}: Bundle ID 不是 {BUNDLE}")
        if WORD.search(body):
            hits.append(f"{pbx}: 含有 seasons")
    manifest = app / "android/app/src/main/AndroidManifest.xml"
    if manifest.exists():
        body = _text(manifest)
        if 'android:label="顺时"' not in body:
            hits.append(f"{manifest}: 显示名不是顺时")
        if WORD.search(body):
            hits.append(f"{manifest}: 含有 seasons")
    pubspec = app / "pubspec.yaml"
    if pubspec.exists() and not _text(pubspec).startswith("name: shunshi"):
        hits.append(f"{pubspec}: 包名不是 shunshi")
    return hits


def scan_resources(app: Path) -> list[str]:
    hits = []
    roots = [app / "assets", app / "android/app/src/main/res", app / "ios/Runner"]
    for root in roots:
        if not root.exists():
            continue
        for path in root.rglob("*"):
            if path.is_file() and WORD.search(path.name):
                hits.append(f"{path}: 资源文件名含有 seasons")
    return hits


def scan_literals(app: Path) -> list[str]:
    hits = []
    lib = app / "lib"
    for path in lib.rglob("*.dart"):
        raw = _text(path)
        stripped = re.sub(r"/\*.*?\*/", "", raw, flags=re.S)
        lines = stripped.splitlines()
        kept = []
        for line in lines:
            code = re.sub(r"//.*$", "", line)
            if code.strip().startswith(("import ", "export ", "part ")):
                kept.append("")
            else:
                kept.append(code)
        text = "\n".join(kept)
        for match in LIT.finditer(text):
            body = match.group("body")
            if WORD.search(body):
                line = text[: match.start()].count("\n") + 1
                hits.append(f"{path}:{line}: {body[:80]}")
    return hits


def main() -> int:
    hits = []
    for name in APPS:
        app = ROOT / name
        hits.extend(scan_identity(app))
        hits.extend(scan_resources(app))
        hits.extend(scan_literals(app))
    if hits:
        print("国内版构建输入仍有 seasons / SEASONS：")
        for hit in hits:
            print(hit)
        return 1
    print("国内版包名、显示名、资源和界面字符串没有 seasons / SEASONS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
