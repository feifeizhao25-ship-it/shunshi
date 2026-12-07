import io
import zipfile

from app.aigc import AI_LABEL, implicit_file_properties
from app.services.report_export import build_docx


def test_docx_carries_the_implicit_aigc_mark():
    props = dict(implicit_file_properties())
    assert props["AIGC"] == "1"
    assert props["Label"] == AI_LABEL
    blob = build_docx("u1", [{"type": "preference", "content": "晚饭后散步", "created_at": "2026-12-01"}])
    xml = zipfile.ZipFile(io.BytesIO(blob)).read("docProps/custom.xml").decode("utf-8")
    assert 'name="AIGC"' in xml
    assert ">1<" in xml
    assert AI_LABEL in xml
