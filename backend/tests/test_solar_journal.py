import io
import zipfile

import pytest

from app.services.solar_journal import build_journal_docx, build_journal_pdf, journal_lines


def test_journal_lists_twenty_four_dates_and_no_advice():
    lines = journal_lines(2026)
    body = "\n".join(lines)
    assert lines[0] == "顺时 · 2026 节气手账"
    assert body.count("2026-") == 24
    assert "小雪" in body
    assert "大雪" in body
    assert "不是养生建议" in body
    assert "近似" not in body
    for banned in ("宜", "忌", "温肾", "进补"):
        assert banned not in body
    xml = zipfile.ZipFile(io.BytesIO(build_journal_docx(2026))).read("word/document.xml").decode("utf-8")
    assert "节气手账" in xml
    assert "小雪" in xml


def test_year_outside_the_table_is_marked_approximate():
    lines = journal_lines(2036)
    assert any("近似" in line for line in lines)


def test_pdf_embeds_the_cjk_font_when_reportlab_is_present():
    pytest.importorskip("reportlab")
    blob = build_journal_pdf(2026)
    assert blob.startswith(b"%PDF")
    assert b"NotoSansSC" in blob or b"ShunShiCJK" in blob
