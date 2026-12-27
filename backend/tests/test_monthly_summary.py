import io
import zipfile

from app.services.monthly_summary import build_monthly_csv, build_monthly_docx


def test_monthly_csv_and_docx_use_the_callers_notes():
    notes = [{"date": "2026-12-01", "note": "晚饭后散步"}]
    csv_text = build_monthly_csv("u1", "2026-12", notes).decode("utf-8-sig")
    assert "顺时 · 2026-12 月度小结" in csv_text
    assert "晚饭后散步" in csv_text
    assert "不是诊断或处方" in csv_text
    empty = build_monthly_csv("u1", "2026-12", []).decode("utf-8-sig")
    assert "本月没有记录" in empty
    docx = build_monthly_docx("u1", "2026-12", notes)
    assert docx[:2] == b"PK"
    xml = zipfile.ZipFile(io.BytesIO(docx)).read("word/document.xml").decode("utf-8")
    assert "晚饭后散步" in xml
    assert "2026-12 月度小结" in xml
