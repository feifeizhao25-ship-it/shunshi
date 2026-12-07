"""节气手账：只列交节日期。不写宜忌，也不写养生建议。"""
from __future__ import annotations

import io
import zipfile
from xml.sax.saxutils import escape

from app.utils.solar_term_calendar import term_dates


def journal_lines(year: int) -> list[str]:
    rows = term_dates(year)
    if len(rows) != 24:
        raise ValueError("节气手账必须是 24 个交节日期")
    lines = [f"顺时 · {year} 节气手账", "交节日期按北京时间。"]
    if any(item.get("approximate") for item in rows):
        lines.append("这一年不在节气表覆盖范围内，日期是近似的。")
    for item in rows:
        lines.append(f"{item['date']} {item['name']}")
    lines.append("这是交节日期，不是养生建议。")
    return lines


def build_journal_docx(year: int) -> bytes:
    paras = "".join(
        f'<w:p><w:r><w:t xml:space="preserve">{escape(line)}</w:t></w:r></w:p>'
        for line in journal_lines(year)
    )
    document = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
        f"<w:body>{paras}</w:body></w:document>"
    )
    content_types = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/word/document.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        "</Types>"
    )
    rels = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
        'Target="word/document.xml"/></Relationships>'
    )
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr("[Content_Types].xml", content_types)
        archive.writestr("_rels/.rels", rels)
        archive.writestr("word/document.xml", document)
    return buf.getvalue()


def build_journal_pdf(year: int) -> bytes:
    from reportlab.lib.pagesizes import A4
    from reportlab.pdfbase import pdfmetrics
    from reportlab.pdfbase.ttfonts import TTFont
    from reportlab.pdfgen import canvas

    from app.services.report_export import _cjk_font_path

    font_path = _cjk_font_path()
    if not font_path:
        raise RuntimeError("服务器未找到中文字体，无法生成节气手账 PDF")
    pdfmetrics.registerFont(TTFont("ShunShiCJK", font_path, subfontIndex=0))
    buf = io.BytesIO()
    page = canvas.Canvas(buf, pagesize=A4)
    page.setFont("ShunShiCJK", 13)
    y = A4[1] - 56
    for line in journal_lines(year):
        page.drawString(48, y, line)
        y -= 22
        if y < 56:
            page.showPage()
            page.setFont("ShunShiCJK", 13)
            y = A4[1] - 56
    page.save()
    return buf.getvalue()
