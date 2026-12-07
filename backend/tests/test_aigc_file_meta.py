import io
import zipfile

import pytest

from app.aigc import AI_LABEL, implicit_file_properties
from app.services.report_export import build_docx, build_pdf


def test_docx_carries_the_implicit_aigc_mark():
    props = dict(implicit_file_properties())
    assert props["AIGC"] == "1"
    assert props["Label"] == AI_LABEL
    blob = build_docx("u1", [{"type": "preference", "content": "晚饭后散步", "created_at": "2026-12-01"}])
    xml = zipfile.ZipFile(io.BytesIO(blob)).read("docProps/custom.xml").decode("utf-8")
    assert 'name="AIGC"' in xml
    assert ">1<" in xml
    assert AI_LABEL in xml


def test_pdf_info_carries_the_same_mark_when_a_font_is_present():
    pytest.importorskip("reportlab")
    from app.services.report_export import _cjk_font_path
    if _cjk_font_path() is None:
        pytest.skip("没有中文字体")
    blob = build_pdf("u1", [{"type": "preference", "content": "晚饭后散步", "created_at": "2026-12-01"}])
    assert b"AIGC=1" in blob
