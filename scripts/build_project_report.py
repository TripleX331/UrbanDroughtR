from __future__ import annotations

import json
import sys
from pathlib import Path

import pandas as pd
from docx import Document
from docx.enum.style import WD_STYLE_TYPE
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT, WD_ROW_HEIGHT_RULE, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_TAB_ALIGNMENT, WD_TAB_LEADER
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

SCRIPT_DIR = Path(__file__).resolve().parent
ROOT = SCRIPT_DIR.parent
DOCS = ROOT / "docs"
ASSETS = DOCS / "assets"
OUT_DOCX = DOCS / "UrbanDroughtR_项目报告.docx"
TOC_PAGE_MAP = ASSETS / "toc_pages.json"

sys.path.insert(0, str(SCRIPT_DIR))
from make_workflow_diagram import make_diagram  # noqa: E402

FONT_BODY_LATIN = "Times New Roman"
FONT_BODY_EAST = "宋体"
FONT_HEAD = "Microsoft YaHei"
FONT_CODE = "Consolas"

NAVY = "1F3A5F"
TEAL = "2E6E8E"
DARK = "1F2937"
GREY = "6B7280"
LIGHT_NAVY = "EAF2F8"
LIGHT_GREY = "F7F9FB"
LIGHT_BLUE = "F1F7FB"

ZONE_CN = {"urban": "城市", "surrounding": "周边"}
SITE_CN = {"urban": "城市站", "suburban": "郊区站", "rural": "乡村站"}

TOC_KEYS = [
    "摘要",
    "Abstract",
    "1 项目概述",
    "2 需求分析与技术路线",
    "3 数据与预处理",
    "4 方法设计与实现",
    "5 系统实现",
    "6 结果与分析",
    "7 测试与验证",
    "8 项目亮点与特色",
    "9 不足与改进",
    "10 结论",
    "参考文献",
    "附录 A 函数清单",
    "附录 B 数据字典",
    "附录 C 运行与输出",
    "附录 D 简历表述",
]


def load_page_map():
    if TOC_PAGE_MAP.exists():
        try:
            return json.loads(TOC_PAGE_MAP.read_text(encoding="utf-8"))
        except Exception:
            return {}
    return {}


PAGE_MAP = load_page_map()

QA_STATION = pd.read_csv(ROOT / "output/tables/station_quality.csv")
QA_GRID = pd.read_csv(ROOT / "output/tables/grid_quality_by_zone.csv")
MK_STATION = pd.read_csv(ROOT / "output/tables/mann_kendall_spi_station.csv")
PETTITT_STATION = pd.read_csv(ROOT / "output/tables/pettitt_change_spi_station.csv")
MK_PRECIP_STATION = pd.read_csv(ROOT / "output/tables/mann_kendall_precip_station.csv")
MK_GRID = pd.read_csv(ROOT / "output/tables/mann_kendall_spi_grid.csv")
URBAN_PRECIP_SUMMARY = pd.read_csv(ROOT / "output/tables/urban_rural_precip_summary.csv")
URBAN_PRECIP_TEST = pd.read_csv(ROOT / "output/tables/urban_rural_precip_test.csv")
URBAN_SPI_SUMMARY = pd.read_csv(ROOT / "output/tables/urban_rural_spi_summary.csv")
URBAN_SPI_TEST = pd.read_csv(ROOT / "output/tables/urban_rural_spi_test.csv")


def fmt_p(value):
    if pd.isna(value):
        return "—"
    return "<0.001" if float(value) < 0.001 else f"{float(value):.3f}"


def fmt_num(value, digits=3):
    if pd.isna(value):
        return "—"
    return f"{float(value):.{digits}f}"


def set_run_font(run, latin=FONT_BODY_LATIN, east=FONT_BODY_EAST, size=None,
                 bold=None, italic=None, color=None):
    run.font.name = latin
    if size is not None:
        run.font.size = Pt(size)
    if bold is not None:
        run.bold = bold
    if italic is not None:
        run.italic = italic
    if color is not None:
        run.font.color.rgb = RGBColor.from_string(color)
    rpr = run._element.get_or_add_rPr()
    rfonts = rpr.find(qn("w:rFonts"))
    if rfonts is None:
        rfonts = OxmlElement("w:rFonts")
        rpr.append(rfonts)
    rfonts.set(qn("w:eastAsia"), east)


def set_style_font(style, latin, east, size, bold=False, italic=False, color=None):
    style.font.name = latin
    style.font.size = Pt(size)
    style.font.bold = bold
    style.font.italic = italic
    if color is not None:
        style.font.color.rgb = RGBColor.from_string(color)
    rpr = style.element.get_or_add_rPr()
    rfonts = rpr.find(qn("w:rFonts"))
    if rfonts is None:
        rfonts = OxmlElement("w:rFonts")
        rpr.append(rfonts)
    rfonts.set(qn("w:eastAsia"), east)


def add_paragraph_bottom_border(paragraph, color=NAVY, size=8, space=2):
    ppr = paragraph._p.get_or_add_pPr()
    pbdr = OxmlElement("w:pBdr")
    bottom = OxmlElement("w:bottom")
    bottom.set(qn("w:val"), "single")
    bottom.set(qn("w:sz"), str(size))
    bottom.set(qn("w:space"), str(space))
    bottom.set(qn("w:color"), color)
    pbdr.append(bottom)
    ppr.append(pbdr)


def add_style_bottom_border(style, color=NAVY, size=8, space=4):
    ppr = style.element.get_or_add_pPr()
    pbdr = OxmlElement("w:pBdr")
    bottom = OxmlElement("w:bottom")
    bottom.set(qn("w:val"), "single")
    bottom.set(qn("w:sz"), str(size))
    bottom.set(qn("w:space"), str(space))
    bottom.set(qn("w:color"), color)
    pbdr.append(bottom)
    ppr.append(pbdr)


def shade_cell(cell, fill):
    tcpr = cell._tc.get_or_add_tcPr()
    shd = tcpr.find(qn("w:shd"))
    if shd is None:
        shd = OxmlElement("w:shd")
        tcpr.append(shd)
    shd.set(qn("w:fill"), fill)


def set_cell_margins(cell, top=30, bottom=30, left=100, right=100):
    tcpr = cell._tc.get_or_add_tcPr()
    tcmar = tcpr.find(qn("w:tcMar"))
    if tcmar is None:
        tcmar = OxmlElement("w:tcMar")
        tcpr.append(tcmar)
    for tag, val in (("top", top), ("bottom", bottom), ("left", left), ("right", right)):
        node = tcmar.find(qn(f"w:{tag}"))
        if node is None:
            node = OxmlElement(f"w:{tag}")
            tcmar.append(node)
        node.set(qn("w:w"), str(val))
        node.set(qn("w:type"), "dxa")


def set_table_three_line(table, color=NAVY):
    tblpr = table._tbl.tblPr
    existing = tblpr.find(qn("w:tblBorders"))
    if existing is not None:
        tblpr.remove(existing)
    borders = OxmlElement("w:tblBorders")
    for edge in ("top", "left", "bottom", "right", "insideH", "insideV"):
        el = OxmlElement(f"w:{edge}")
        if edge in ("top", "bottom"):
            el.set(qn("w:val"), "single")
            el.set(qn("w:sz"), "10")
            el.set(qn("w:space"), "0")
            el.set(qn("w:color"), color)
        else:
            el.set(qn("w:val"), "none")
            el.set(qn("w:sz"), "0")
            el.set(qn("w:space"), "0")
            el.set(qn("w:color"), "auto")
        borders.append(el)
    tblpr.append(borders)


def set_repeat_header(row):
    trpr = row._tr.get_or_add_trPr()
    header = OxmlElement("w:tblHeader")
    header.set(qn("w:val"), "true")
    trpr.append(header)


def set_row_cant_split(row):
    trpr = row._tr.get_or_add_trPr()
    cant = OxmlElement("w:cantSplit")
    cant.set(qn("w:val"), "true")
    trpr.append(cant)


def configure_styles(doc):
    normal = doc.styles["Normal"]
    set_style_font(normal, FONT_BODY_LATIN, FONT_BODY_EAST, 10.5, color=DARK)
    pf = normal.paragraph_format
    pf.line_spacing = 1.4
    pf.space_after = Pt(4)
    pf.space_before = Pt(0)
    pf.first_line_indent = Pt(21)
    pf.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    pf.widow_control = True

    h1 = doc.styles["Heading 1"]
    set_style_font(h1, FONT_HEAD, FONT_HEAD, 18, bold=True, color=NAVY)
    h1.paragraph_format.space_before = Pt(4)
    h1.paragraph_format.space_after = Pt(10)
    h1.paragraph_format.line_spacing = 1.15
    h1.paragraph_format.keep_with_next = True
    h1.paragraph_format.first_line_indent = Cm(0)
    add_style_bottom_border(h1, color="D9E2EC", size=6, space=5)

    h2 = doc.styles["Heading 2"]
    set_style_font(h2, FONT_HEAD, FONT_HEAD, 13, bold=True, color=TEAL)
    h2.paragraph_format.space_before = Pt(12)
    h2.paragraph_format.space_after = Pt(4)
    h2.paragraph_format.line_spacing = 1.15
    h2.paragraph_format.keep_with_next = True
    h2.paragraph_format.first_line_indent = Cm(0)

    h3 = doc.styles["Heading 3"]
    set_style_font(h3, FONT_HEAD, FONT_HEAD, 11.5, bold=True, color=NAVY)
    h3.paragraph_format.space_before = Pt(8)
    h3.paragraph_format.space_after = Pt(2)
    h3.paragraph_format.keep_with_next = True
    h3.paragraph_format.first_line_indent = Cm(0)

    bullet = doc.styles["List Bullet"]
    set_style_font(bullet, FONT_BODY_LATIN, FONT_BODY_EAST, 10.5, color=DARK)
    bullet.paragraph_format.left_indent = Cm(0.75)
    bullet.paragraph_format.first_line_indent = Cm(-0.35)
    bullet.paragraph_format.space_after = Pt(2)
    bullet.paragraph_format.line_spacing = 1.3

    def add_para_style(name, latin, east, size, bold=False, color=DARK,
                       align=WD_ALIGN_PARAGRAPH.LEFT, before=0, after=3,
                       line=1.25, keep_next=False):
        style = doc.styles.add_style(name, WD_STYLE_TYPE.PARAGRAPH)
        style.base_style = doc.styles["Normal"]
        set_style_font(style, latin, east, size, bold=bold, color=color)
        pf = style.paragraph_format
        pf.alignment = align
        pf.first_line_indent = Cm(0)
        pf.space_before = Pt(before)
        pf.space_after = Pt(after)
        pf.line_spacing = line
        pf.keep_with_next = keep_next
        return style

    add_para_style("Figure Caption", FONT_HEAD, FONT_HEAD, 9, color=GREY,
                   align=WD_ALIGN_PARAGRAPH.CENTER, before=3, after=2)
    add_para_style("Figure Source", FONT_BODY_LATIN, FONT_BODY_EAST, 8, color=GREY,
                   align=WD_ALIGN_PARAGRAPH.CENTER, before=0, after=8)
    add_para_style("Table Caption", FONT_HEAD, FONT_HEAD, 9.5, bold=True, color=DARK,
                   align=WD_ALIGN_PARAGRAPH.LEFT, before=6, after=3, keep_next=True)
    add_para_style("Table Note", FONT_BODY_LATIN, FONT_BODY_EAST, 8.5, color=GREY,
                   align=WD_ALIGN_PARAGRAPH.LEFT, before=2, after=8)
    add_para_style("TOC Entry", FONT_BODY_LATIN, FONT_BODY_EAST, 11, color=DARK,
                   align=WD_ALIGN_PARAGRAPH.LEFT, before=0, after=4, line=1.25)
    add_para_style("Code Block", FONT_CODE, FONT_HEAD, 8.5, color=DARK,
                   align=WD_ALIGN_PARAGRAPH.LEFT, before=4, after=8, line=1.05)
    add_para_style("Small Note", FONT_BODY_LATIN, FONT_BODY_EAST, 9, color=GREY,
                   align=WD_ALIGN_PARAGRAPH.LEFT, before=0, after=4, line=1.2)
    add_para_style("Cover Label", FONT_HEAD, FONT_HEAD, 10, bold=True, color=TEAL,
                   before=0, after=0, line=1.0)
    add_para_style("Cover Meta", FONT_BODY_LATIN, FONT_BODY_EAST, 10.5, color=GREY,
                   before=0, after=4, line=1.3)
    add_para_style("Callout Title", FONT_HEAD, FONT_HEAD, 10.5, bold=True,
                   color=NAVY, before=0, after=2)
    add_para_style("Callout Text", FONT_BODY_LATIN, FONT_BODY_EAST, 9.5,
                   color=DARK, before=0, after=2, line=1.25)


def add_h1(doc, text, page_break=True):
    p = doc.add_paragraph(text, style="Heading 1")
    p.paragraph_format.page_break_before = page_break
    return p


def add_h2(doc, text):
    return doc.add_paragraph(text, style="Heading 2")


def add_h3(doc, text):
    return doc.add_paragraph(text, style="Heading 3")


def add_inline_runs(p, text, size=None, color=None, bold=False):
    parts = text.split("`")
    for i, part in enumerate(parts):
        if not part:
            continue
        if i % 2 == 1:
            run = p.add_run(part)
            set_run_font(
                run, latin=FONT_CODE, east=FONT_HEAD,
                size=(size - 1) if size is not None else 9.5,
                color=DARK,
            )
        else:
            run = p.add_run(part)
            set_run_font(run, size=size, color=color, bold=bold)


def add_body(doc, text):
    p = doc.add_paragraph(style="Normal")
    add_inline_runs(p, text)
    return p


def add_rich_body(doc, parts):
    p = doc.add_paragraph(style="Normal")
    for text, bold in parts:
        add_inline_runs(p, text, bold=bold)
    return p


def add_bullet(doc, text, lead=None):
    p = doc.add_paragraph(style="List Bullet")
    if lead:
        run = p.add_run(lead)
        set_run_font(run, bold=True)
        run = p.add_run("：")
        set_run_font(run, bold=False)
        add_inline_runs(p, text)
    else:
        add_inline_runs(p, text)
    return p


def add_note(doc, text, style="Small Note"):
    p = doc.add_paragraph(style=style)
    add_inline_runs(p, text, size=9 if style == "Small Note" else None, color=GREY)
    return p


def add_code_block(doc, text):
    lines = text.strip("\n").split("\n")
    p = doc.add_paragraph(style="Code Block")
    p.paragraph_format.keep_together = True
    ppr = p._p.get_or_add_pPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:fill"), "F5F7FA")
    ppr.append(shd)
    for i, line in enumerate(lines):
        run = p.add_run(line)
        set_run_font(run, latin=FONT_CODE, east=FONT_HEAD, size=8.5, color=DARK)
        if i < len(lines) - 1:
            run.add_break()
    return p


def add_figure(doc, filename, caption, width_cm=15.0):
    path = ASSETS / filename if not Path(filename).is_absolute() else Path(filename)
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.first_line_indent = Cm(0)
    p.paragraph_format.space_before = Pt(4)
    p.paragraph_format.space_after = Pt(0)
    p.paragraph_format.keep_with_next = True
    run = p.add_run()
    run.add_picture(str(path), width=Cm(width_cm))
    cap = doc.add_paragraph(style="Figure Caption")
    run = cap.add_run(caption)
    set_run_font(run, size=9, color=GREY)
    return p


def add_table(doc, headers, rows, widths, caption, note=None,
              font_size=9, header_size=9, align=None, keep_together=None):
    if align is None:
        align = ["left"] * len(headers)
    if keep_together is None:
        keep_together = len(rows) <= 10
    cap = doc.add_paragraph(style="Table Caption")
    run = cap.add_run(caption)
    set_run_font(run, size=9.5, bold=True, color=DARK)

    table = doc.add_table(rows=1, cols=len(headers))
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    set_table_three_line(table)

    hdr = table.rows[0]
    set_repeat_header(hdr)
    set_row_cant_split(hdr)
    for j, text in enumerate(headers):
        cell = hdr.cells[j]
        cell.width = Cm(widths[j])
        shade_cell(cell, LIGHT_NAVY)
        cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
        set_cell_margins(cell)
        p = cell.paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p.paragraph_format.first_line_indent = Cm(0)
        p.paragraph_format.space_before = Pt(0)
        p.paragraph_format.space_after = Pt(0)
        p.paragraph_format.line_spacing = 1.1
        run = p.add_run(str(text))
        set_run_font(run, size=header_size, bold=True, color=NAVY)

    for i, row in enumerate(rows):
        tr = table.add_row()
        set_row_cant_split(tr)
        for j, text in enumerate(row):
            cell = tr.cells[j]
            cell.width = Cm(widths[j])
            if i % 2 == 1:
                shade_cell(cell, LIGHT_GREY)
            cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
            set_cell_margins(cell)
            p = cell.paragraphs[0]
            p.alignment = {
                "left": WD_ALIGN_PARAGRAPH.LEFT,
                "center": WD_ALIGN_PARAGRAPH.CENTER,
                "right": WD_ALIGN_PARAGRAPH.RIGHT,
            }[align[j]]
            p.paragraph_format.first_line_indent = Cm(0)
            p.paragraph_format.space_before = Pt(0)
            p.paragraph_format.space_after = Pt(0)
            p.paragraph_format.line_spacing = 1.15
            run = p.add_run(str(text))
            set_run_font(run, size=font_size)

    if keep_together:
        rows_all = table.rows
        for row in rows_all[:-1]:
            for cell in row.cells:
                for p in cell.paragraphs:
                    p.paragraph_format.keep_with_next = True

    if note:
        p = doc.add_paragraph(style="Table Note")
        add_inline_runs(p, note, size=8.5, color=GREY)
    return table


def add_callout(doc, title, bullets):
    table = doc.add_table(rows=1, cols=1)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    cell = table.cell(0, 0)
    cell.width = Cm(16.0)
    shade_cell(cell, LIGHT_BLUE)
    set_cell_margins(cell, top=160, bottom=160, left=240, right=200)

    p = cell.paragraphs[0]
    p.style = doc.styles["Callout Title"]
    p.paragraph_format.first_line_indent = Cm(0)
    run = p.add_run(title)
    set_run_font(run, size=10.5, bold=True, color=NAVY)

    for text in bullets:
        bp = cell.add_paragraph(style="Callout Text")
        bp.paragraph_format.left_indent = Cm(0.2)
        bp.paragraph_format.first_line_indent = Cm(0)
        run = bp.add_run("• " + text)
        set_run_font(run, size=9.5)

    after = doc.add_paragraph()
    after.paragraph_format.space_after = Pt(0)
    after.paragraph_format.line_spacing = Pt(6)
    return table


def add_page_number_footer(paragraph):
    run = paragraph.add_run("第 ")
    set_run_font(run, size=9, color=GREY)
    fld = OxmlElement("w:fldSimple")
    fld.set(qn("w:instr"), " PAGE ")
    r = OxmlElement("w:r")
    rpr = OxmlElement("w:rPr")
    sz = OxmlElement("w:sz")
    sz.set(qn("w:val"), "18")
    rpr.append(sz)
    r.append(rpr)
    t = OxmlElement("w:t")
    t.text = "1"
    r.append(t)
    fld.append(r)
    paragraph._p.append(fld)
    run = paragraph.add_run(" 页")
    set_run_font(run, size=9, color=GREY)


def setup_page(doc):
    section = doc.sections[0]
    section.page_width = Cm(21.0)
    section.page_height = Cm(29.7)
    section.top_margin = Cm(2.6)
    section.bottom_margin = Cm(2.2)
    section.left_margin = Cm(2.5)
    section.right_margin = Cm(2.5)
    section.header_distance = Cm(1.25)
    section.footer_distance = Cm(1.25)
    section.different_first_page_header_footer = True

    # Page numbering: the cover is page 0 (and is not shown); the abstract is page 1.
    sectpr = section._sectPr
    pg = sectpr.find(qn("w:pgNumType"))
    if pg is None:
        pg = OxmlElement("w:pgNumType")
        cols = sectpr.find(qn("w:cols"))
        if cols is not None:
            cols.addprevious(pg)
        else:
            sectpr.append(pg)
    pg.set(qn("w:start"), "0")

    header = section.header
    hp = header.paragraphs[0]
    run = hp.add_run("UrbanDroughtR")
    set_run_font(run, latin=FONT_HEAD, east=FONT_HEAD, size=8.5, bold=True, color=TEAL)
    run = hp.add_run("  ·  城市气象干旱时空分析工具包")
    set_run_font(run, latin=FONT_HEAD, east=FONT_HEAD, size=8.5, color=GREY)
    add_paragraph_bottom_border(hp, color="D9E2EC", size=4, space=4)

    footer = section.footer
    fp = footer.paragraphs[0]
    fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
    add_page_number_footer(fp)

    # Ensure the first-page header/footer are truly empty.
    section.first_page_header.paragraphs[0].text = ""
    section.first_page_footer.paragraphs[0].text = ""


def add_cover(doc):
    # A slim navy band gives the cover a clear visual anchor.
    band = doc.add_table(rows=1, cols=1)
    band.alignment = WD_TABLE_ALIGNMENT.CENTER
    band.autofit = False
    band.rows[0].height = Cm(0.22)
    band.rows[0].height_rule = WD_ROW_HEIGHT_RULE.EXACTLY
    cell = band.cell(0, 0)
    cell.width = Cm(16.0)
    shade_cell(cell, NAVY)
    cell.paragraphs[0].text = ""

    for _ in range(3):
        doc.add_paragraph()

    p = doc.add_paragraph(style="Cover Label")
    run = p.add_run("PROJECT REPORT  /  R TOOLKIT")
    set_run_font(run, latin=FONT_HEAD, east=FONT_HEAD, size=10, bold=True, color=TEAL)

    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(24)
    p.paragraph_format.space_after = Pt(4)
    p.paragraph_format.line_spacing = 1.15
    run = p.add_run("城市气象干旱时空分析工具包")
    set_run_font(run, latin=FONT_HEAD, east=FONT_HEAD, size=28, bold=True, color=NAVY)

    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(2)
    p.paragraph_format.space_after = Pt(10)
    p.paragraph_format.line_spacing = 1.1
    run = p.add_run("UrbanDroughtR 项目报告")
    set_run_font(run, latin=FONT_HEAD, east=FONT_HEAD, size=18, color=TEAL)

    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(4)
    p.paragraph_format.space_after = Pt(10)
    p.paragraph_format.line_spacing = 1.35
    run = p.add_run(
        "站点与格点月降水 · 多尺度 SPI · 趋势与突变检验 · "
        "城市—周边对比 · 可复现图件"
    )
    set_run_font(run, latin=FONT_HEAD, east=FONT_HEAD, size=11, color=DARK)

    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(0)
    add_paragraph_bottom_border(p, color=TEAL, size=12, space=1)
    p.paragraph_format.line_spacing = Pt(1)

    for _ in range(7):
        doc.add_paragraph()

    meta = [
        ("文档版本", "v1.0"),
        ("编制日期", "2026 年 12 月"),
        ("编制", "UrbanDroughtR 项目组"),
        ("项目性质", "个人技术项目"),
        ("技术栈", "R · dplyr · ggplot2 · ncdf4 · testthat · Shiny"),
        ("数据说明", "合成演示数据（非真实观测）"),
    ]
    for label, value in meta:
        p = doc.add_paragraph(style="Cover Meta")
        run = p.add_run(f"{label}：")
        set_run_font(run, size=10.5, bold=True, color=NAVY)
        run = p.add_run(value)
        set_run_font(run, size=10.5, color=GREY)

    for _ in range(2):
        doc.add_paragraph()
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(8)
    add_paragraph_bottom_border(p, color="D9E2EC", size=4, space=4)
    p.paragraph_format.line_spacing = Pt(1)
    p = doc.add_paragraph()
    run = p.add_run("本报告中的全部图件与统计表均由项目代码自动生成。")
    set_run_font(run, latin=FONT_HEAD, east=FONT_HEAD, size=9, color=GREY)


def add_abstract(doc):
    p = doc.add_paragraph("摘要", style="Heading 1")
    p.paragraph_format.page_break_before = False
    p = doc.add_paragraph(style="Small Note")
    run = p.add_run("ABSTRACT")
    set_run_font(run, latin=FONT_HEAD, east=FONT_HEAD, size=9, color=TEAL)

    add_body(
        doc,
        "城市干旱监测需要同时处理站点与格点数据，并保持方法可复现、结果可解释。本项目开发了基于 R 的城市气象干旱时空分析工具包 UrbanDroughtR。工具包从站点月降水 CSV、NetCDF 规则格点和城市边界数据出发，完成列名标准化、缺测与异常值处理、单位换算、重复记录合并、月序列补齐和城市范围裁剪；以滚动累计降水和按日历月拟合的 Gamma 分布计算 SPI-3/6/12，支持固定参考期与零降水概率校正；提供干旱等级频率、干旱月份统计、连续干旱事件识别、Mann-Kendall 趋势检验、Sen 斜率、Pettitt 突变检验以及城市与周边区域的年尺度比较。全部分析封装为函数，并配套合成数据生成脚本、7 组 300 dpi/矢量图件、统计与日志表和 121 项 testthat 断言；另提供一个轻量 Shiny 浏览界面。"
    )
    add_body(
        doc,
        "合成演示验证了多尺度 SPI、趋势与突变检测、城市降水差异和空间制图流程。1681 个格点 × 360 个月的 SPI-12 计算约需 14 秒；Pettitt 检验恢复了预设的 2008 年附近水平突变，配对检验也识别出城市与周边的年降水差异。同时，局部 SPI 标准化会消除静态平均降水差异，城市—周边绝对干旱频率比较应采用共同参考分布或原始降水指标。"
    )
    add_body(
        doc,
        "本项目覆盖了原计划第一版至第三版的核心功能，并实现了函数封装、单元测试和 Shiny 等加分项；renv 依赖锁定尚未初始化。工具包可作为课程项目、简历作品集和后续研究的可复现分析基础。"
    )
    p = doc.add_paragraph(style="Normal")
    p.paragraph_format.first_line_indent = Cm(0)
    run = p.add_run("关键词：")
    set_run_font(run, bold=True)
    run = p.add_run("标准化降水指数（SPI）；城市干旱；Mann-Kendall；Pettitt；NetCDF；R；可复现研究")
    set_run_font(run, bold=False)

    p = doc.add_paragraph(style="Small Note")
    run = p.add_run(
        "数据声明：本报告使用的站点、网格和城市边界均为合成演示数据，"
        "所有数值结果仅用于展示方法与工程实现，不代表任何真实城市的气候结论。"
    )
    set_run_font(run, size=9, color=GREY)


def add_english_abstract(doc):
    p = doc.add_paragraph("Abstract", style="Heading 1")
    p.paragraph_format.page_break_before = True
    p = doc.add_paragraph(style="Small Note")
    run = p.add_run("ENGLISH ABSTRACT")
    set_run_font(run, latin=FONT_HEAD, east=FONT_HEAD, size=9, color=TEAL)

    add_body(
        doc,
        "Urban drought monitoring requires a reproducible workflow that can handle both station and gridded precipitation data. This project presents UrbanDroughtR, an R toolkit for multi-scale meteorological drought analysis. The toolkit reads station CSV files, regular latitude-longitude monthly precipitation from NetCDF, and city boundary polygons; it standardizes column names, handles missing and sentinel values, converts units, removes duplicates, completes monthly sequences, and clips grids to a city extent. SPI at 3-, 6-, and 12-month scales is computed from rolling precipitation sums with calendar-month Gamma fitting, an optional reference period, and a zero-precipitation probability adjustment. Additional functions provide drought-category frequencies, annual drought months, event extraction, Mann-Kendall and Sen trend tests, Pettitt change-point tests, and paired urban-surrounding comparisons. A synthetic demo, including four stations, a 41 x 41 grid, and a city boundary, is supplied with reproducible generation scripts. The project includes seven 300 dpi/vector figure sets, statistical output tables, 121 testthat assertions, and a lightweight Shiny browser. Results from the synthetic demo recover the planted change point and the urban-rural precipitation contrast while demonstrating an important methodological point: locally standardized SPI removes static mean precipitation differences, so absolute urban-rural drought-frequency comparisons require a common reference distribution or raw precipitation metrics."
    )
    p = doc.add_paragraph(style="Normal")
    p.paragraph_format.first_line_indent = Cm(0)
    run = p.add_run("Keywords: ")
    set_run_font(run, bold=True)
    run = p.add_run("Standardized Precipitation Index (SPI); urban drought; Mann-Kendall; Pettitt; NetCDF; R; reproducible research")
    set_run_font(run, bold=False)


def add_toc(doc):
    add_h1(doc, "目录", page_break=True)
    p = doc.add_paragraph(style="Small Note")
    run = p.add_run("CONTENTS")
    set_run_font(run, latin=FONT_HEAD, east=FONT_HEAD, size=9, color=TEAL)

    for i, key in enumerate(TOC_KEYS):
        if i in (2, 12):
            spacer = doc.add_paragraph()
            spacer.paragraph_format.space_after = Pt(0)
            spacer.paragraph_format.line_spacing = Pt(6)
        p = doc.add_paragraph(style="TOC Entry")
        p.paragraph_format.tab_stops.add_tab_stop(
            Cm(16.0), WD_TAB_ALIGNMENT.RIGHT, WD_TAB_LEADER.DOTS
        )
        run = p.add_run(key)
        set_run_font(run, size=11)
        run = p.add_run(f"\t{PAGE_MAP.get(key, '00')}")
        set_run_font(run, size=11, color=TEAL)

    p = doc.add_paragraph(style="Small Note")
    p.paragraph_format.space_before = Pt(18)
    run = p.add_run("注：页码为正文页码；封面不编页码，摘要起为第 1 页。")
    set_run_font(run, size=9, color=GREY)


def add_section1(doc):
    add_h1(doc, "1 项目概述")

    add_h2(doc, "1.1 背景与问题")
    add_body(
        doc,
        "干旱是一种缓发、累积型气象灾害，其影响往往在数月至数年后才充分显现。"
        "与洪涝等瞬时极端事件不同，干旱研究通常需要同时关注降水亏缺的持续时间、"
        "累积强度和空间范围，因此多时间尺度干旱指数成为监测与评估的重要工具。"
        "标准化降水指数（Standardized Precipitation Index，SPI）由 McKee 等提出，"
        "其核心思想是把不同时间尺度的降水累计量拟合为概率分布，再转换为标准正态变量，"
        "从而在不同气候区和不同时间尺度之间建立可比的干湿分级[1]。"
    )
    add_body(
        doc,
        "SPI 的数据基础既可以是气象站点的月降水记录，也可以是格点降水产品。"
        "站点数据通常以 CSV 等表格形式存储，字段命名、缺测标记和单位不统一；"
        "格点数据则常以 NetCDF 存储，时间使用 CF 约定，经纬度、时间维度和变量名各有差异。"
        "若没有统一的输入规范和清洗流程，后续的滚动累计、空间裁剪和统计分析很容易"
        "在月份错位、单位混用或重复记录上产生偏差。"
    )
    add_body(
        doc,
        "与此同时，城市与周边区域在降水、蒸散、粗糙度和地表能量分配等方面存在差异，"
        "城市干旱的时空格局具有比区域平均更丰富的结构。将城市建设用地边界与站点/格点数据匹配，"
        "在统一空间口径下比较城市与周边的干旱特征，是城市气候服务中的一个实际需求。"
    )
    add_body(
        doc,
        "现有不少分析仍以一次性脚本为主：数据清洗与指标计算耦合、缺少参数校验、"
        "图件配色和分辨率不统一、测试和文档不足。这些做法不利于结果复现，"
        "也不利于把方法迁移到新的城市或新的数据集。基于这一背景，"
        "本项目把站点/格点读取、数据清洗、SPI 计算、统计检验、城市—周边比较、"
        "图件输出和测试封装为一个 R 工具包。"
    )

    add_h2(doc, "1.2 项目目标")
    add_bullet(
        doc,
        "统一读取站点月降水 CSV、规则经纬度 NetCDF 格点和城市边界数据，"
        "完成缺测、异常值、单位、重复记录和月序列处理。"
    )
    add_bullet(
        doc,
        "以 Gamma 分布按日历月拟合，计算 SPI-3、SPI-6 和 SPI-12，"
        "支持固定参考期、零降水概率校正和缺测窗口。"
    )
    add_bullet(
        doc,
        "提供干旱等级频率、干旱月份统计、连续干旱事件、Mann-Kendall 趋势、"
        "Sen 斜率和 Pettitt 突变检验。"
    )
    add_bullet(
        doc,
        "按城市边界裁剪格点并划分城市/周边区域，完成年尺度配对比较和多张空间图。"
    )
    add_bullet(
        doc,
        "输出 300 dpi PNG、矢量 PDF 和结构化 CSV，保证图件与数字结果同步生成。"
    )
    add_bullet(
        doc,
        "将分析封装为函数，配套单元测试、合成数据生成脚本和轻量 Shiny 浏览界面。"
    )

    add_h2(doc, "1.3 研究范围与边界")
    add_body(
        doc,
        "当前版本聚焦气象干旱，以月降水为唯一输入变量，仅实现 SPI 系列（3/6/12 个月），"
        "不包含需要气温数据的 SPEI、帕尔默干旱指数或水文/农业干旱模型。"
        "空间数据面向规则经纬度网格；格点单元在程序中以伪站点 ID 表示，"
        "所有分析均基于长表（long table）数据结构。"
    )
    add_body(
        doc,
        "本项目的演示数据完全由固定随机种子合成。演示结果用于检验流程、"
        "函数边界和可视化效果，不构成对任何真实城市气候特征的判断。"
        "真实应用时应替换 `data/raw/` 中的输入，并在方法部分明确参考期和区域定义。"
    )

    add_h2(doc, "1.4 主要交付物")
    add_bullet(
        doc,
        "23 个 R 源文件、约 3,226 行代码（含测试）；核心函数集中在 `R/`，"
        "演示流程为 `run_demo.R`，交互界面为 `app.R`。",
        lead="代码",
    )
    add_bullet(
        doc,
        "4 个合成站点、41 × 41 月降水网格、城市边界多边形，以及清洗后的站点/SPI 文件。",
        lead="数据",
    )
    add_bullet(
        doc,
        "7 组图件，每组包含 300 dpi PNG 和矢量 PDF；另有报告中的技术路线图。",
        lead="图件",
    )
    add_bullet(
        doc,
        "26 个 CSV 统计/趋势表和 1 个 `session_info.txt`，覆盖质量控制、干旱频率、"
        "年干旱月份、事件、趋势、突变和城市—周边比较。",
        lead="表格",
    )
    add_bullet(
        doc,
        "7 个测试文件、121 项断言，覆盖清洗、单位换算、SPI、统计检验、"
        "城市分区、NetCDF 读取和图形构建。",
        lead="测试",
    )
    add_bullet(
        doc,
        "项目 README、函数说明、数据字典以及本报告。",
        lead="文档",
    )

    add_h2(doc, "1.5 报告结构")
    add_body(
        doc,
        "第 2 章先说明需求、技术选型和总体架构；第 3 章介绍输入规格、合成数据设计和清洗流程；"
        "第 4 章说明 SPI、干旱统计、趋势/突变检验和城市—周边比较的方法；"
        "第 5 章介绍模块结构、可视化规范和工程质量；第 6 章展示结果并讨论；"
        "第 7 章给出测试与验证；第 8—10 章总结特色、不足和结论。"
        "附录提供函数清单、数据字典、运行方式和简历表述。"
    )


def add_section2(doc):
    add_h1(doc, "2 需求分析与技术路线", page_break=False)

    add_h2(doc, "2.1 原计划与当前实现")
    add_body(
        doc,
        "项目最初按三个版本推进：第一版完成单站 SPI 与时间序列，第二版扩展到多站点、"
        "干旱频率和 Mann-Kendall 检验，第三版加入 NetCDF、城市裁剪、空间绘图与城市/郊区对比。"
        "当前版本已经覆盖三个版本的核心目标；在没有真实数据的情况下，"
        "使用合成数据把空间和城市比较环节也跑通，以便提前验证接口和图表规范。"
    )
    add_table(
        doc,
        headers=["阶段", "原计划内容", "当前版本实现", "完成情况"],
        rows=[
            [
                "第一版",
                "读取单站月降水；计算 SPI-3/6；时间序列；干旱月份统计",
                "多站点读取与清洗；SPI-3/6/12；质量控制和月序列补齐；干旱月份与事件",
                "完成并扩展",
            ],
            [
                "第二版",
                "多站点批量；干旱频率；Mann-Kendall 趋势",
                "4 站点批处理；9 级频率与 SPI≤-1 频率；MK/Sen；Pettitt；分组检验",
                "完成并扩展",
            ],
            [
                "第三版",
                "NetCDF 读取；城市裁剪；空间绘图；城市/郊区对比",
                "NetCDF 解析；城市边界掩膜；均值/单月/趋势空间图；年尺度配对比较",
                "完成",
            ],
            [
                "加分项",
                "函数封装；单元测试；renv；Shiny",
                "函数化；7 个测试文件、121 项断言；Shiny；renv 未初始化",
                "部分完成",
            ],
        ],
        widths=[1.5, 4.8, 6.9, 2.8],
        caption="表 1 项目实施阶段与当前版本对照",
        note="注：“完成并扩展”表示在完成原计划的基础上增加了多时间尺度、干旱事件、"
             "突变检验或分组计算等能力；“部分完成”仅指 renv。",
        align=["center", "left", "left", "center"],
    )

    add_h2(doc, "2.2 非功能需求")
    add_bullet(
        doc,
        "方法输出应可复现、可解释；SPI 的滚动窗口、分布拟合、零降水和缺测处理必须有明确规则。"
    )
    add_bullet(
        doc,
        "代码应模块化、低耦合，函数以数据框为输入输出，避免隐藏的全局状态。"
    )
    add_bullet(
        doc,
        "依赖应尽量少；在有 dplyr 和 ggplot2 的基础上，用 ncdf4 读取 NetCDF，"
        "不引入 terra、slider、spei 等较重的依赖。"
    )
    add_bullet(
        doc,
        "站点与格点共用同一套 SPI、统计和图件接口，减少重复实现。"
    )
    add_bullet(
        doc,
        "图件应统一配色、字体和分辨率；空间图应保留城市边界、比例尺、指北针和缺测标识。"
    )
    add_bullet(
        doc,
        "结果应同时落盘为 RDS/CSV/PNG/PDF，并记录 R 与关键包版本。"
    )

    add_h2(doc, "2.3 技术选型")
    add_body(
        doc,
        "项目使用 R 4.6.1；数据处理采用 dplyr 1.2.1，图形采用 ggplot2 4.0.4，"
        "NetCDF 读取采用 ncdf4 1.24，测试采用 testthat 3.3.2，"
        "交互界面采用 Shiny 1.15.0（可选）。选择这些包的原因是它们在本机环境完整、"
        "文档充分，并且可以直接服务于长表数据处理和 300 dpi 图件输出。"
    )
    add_body(
        doc,
        "没有使用 tidyverse 元包，以避免一次性加载大量未必使用的依赖；"
        "滚动累计没有依赖 slider，而是用一个考虑缺测的显式函数实现；"
        "SPI 没有依赖 spei，以保留 Gamma 拟合、参考期和零降水处理的完整控制权；"
        "当前 NetCDF 读取使用 ncdf4 并显式解析 CF 时间，适合区域尺度规则网格。"
        "当数据量上升到全球高分辨率或曲线网格时，才建议改用 terra/stars 的分块读取与投影能力。"
    )

    add_h2(doc, "2.4 总体架构与技术路线")
    add_body(
        doc,
        "系统按“输入层—处理层—分析层—输出层”组织。输入层兼容站点 CSV、NetCDF 网格和城市边界；"
        "处理层完成列名标准化、时间构造、缺测处理、单位换算、去重、月序列补齐和城市分区；"
        "分析层计算多尺度 SPI、干旱统计、趋势/突变和城市—周边比较；"
        "输出层产生图件、统计表、RDS 和交互浏览结果。"
        "图 1 给出从原始数据到成果的总体技术路线。"
    )
    add_figure(
        doc,
        "tech_route.png",
        "图 1 UrbanDroughtR 技术路线",
        width_cm=15.6,
    )
    add_body(
        doc,
        "技术路线的每个环节都对应一个独立函数文件。`R/load_all.R` 负责加载 dplyr/ggplot2 并 source "
        "所有函数；`run_demo.R` 只负责串联步骤和写文件，不把统计逻辑写死在流程里。"
        "这种组织方式使单元测试可以直接调用函数，也便于替换数据源或增加新的指数。"
    )

    add_h2(doc, "2.5 数据流与接口约定")
    add_body(
        doc,
        "所有站点和格点在清洗后都使用同一张长表：每行是一个“站点—月份”观测，"
        "至少包含 `station`、`date`、`year`、`month` 和 `precip`；"
        "站点经纬度、`city_zone`、`site_type` 等元数据以列的形式附加。"
        "网格单元在读取 NetCDF 时被赋予 `G00001` 形式的伪站点 ID，这样空间格点可以直接复用站点函数。"
    )
    add_body(
        doc,
        "分析函数统一返回数据框，绘图函数返回 ggplot 对象，文件写入由 `save_figure()` 和 `write_table()` 负责。"
        "函数不读取全局变量；缺失月份由清洗阶段显式补为 `NA`，"
        "而 `calc_spi()` 在入口处再次检查月序列完整性，宁可报错也不在月份错位的情况下静默计算。"
    )

    add_h2(doc, "2.6 主要设计决策")
    add_bullet(
        doc,
        "SPI 默认按日历月分别拟合 Gamma 分布，而不是把所有月份混在一起，"
        "以降低季节循环对 3 个月和 6 个月尺度的影响。"
    )
    add_bullet(
        doc,
        "趋势和突变检验默认使用年聚合序列：SPI 取年均值，降水取年总量，"
        "以缓解月尺度季节性和强自相关。"
    )
    add_bullet(
        doc,
        "城市—周边比较采用按年份配对检验；同时用年降水（绝对量）和年均 SPI（相对异常）"
        "两种口径，避免把局部标准化的性质误读为“没有差异”。"
    )
    add_bullet(
        doc,
        "输出图件统一采用 300 dpi PNG 加矢量 PDF，空间图统一带比例尺、指北针和城市边界；"
        "缺测用灰色网格，趋势显著性用黑点标注。"
    )


def add_section3(doc):
    add_h1(doc, "3 数据与预处理", page_break=False)

    add_h2(doc, "3.1 数据输入规范")
    add_body(
        doc,
        "工具包面向三类输入：站点月降水 CSV、规则经纬度月降水 NetCDF 和城市边界 CSV。"
        "三者都可以独立使用，也可以在 `run_demo.R` 中串联。字段的完整定义见附录 B。"
    )
    add_bullet(
        doc,
        "标准字段为 `station`、`date`、`precip`；允许用 `year` + `month` 代替 `date`，"
        "支持 `station_id`、`site`、`precipitation`、`prcp`、`rain`、`pr` 等常见别名。"
        "站点经纬度用 `lon`、`lat` 表示，`site_type` 可标注城市/郊区/乡村。",
        lead="站点 CSV",
    )
    add_bullet(
        doc,
        "默认月降水量单位为 mm；`clean_monthly(precip_unit = ...)` 支持 cm、m、inch "
        "以及 mm/day、mm/s、kg m-2 s-1 等通量/速率单位的换算。空白、`NA`、`-999`、"
        "`-9999`、`9999`、`32700` 和负值会被转为缺测。",
        lead="单位与缺测",
    )
    add_bullet(
        doc,
        "要求规则经纬度网格、月尺度时间轴和 CF 时间单位；变量名可通过 `precip`、"
        "`precipitation`、`pr`、`prcp`、`prec`、`rain`、`rainfall`、`tp` 或属性自动识别；"
        "额外维度只允许长度为 1。当前实现面向 3 维网格，读取后再裁剪。",
        lead="NetCDF",
    )
    add_bullet(
        doc,
        "城市边界 CSV 至少包含 `lon`、`lat` 两列和 3 个顶点；首尾不闭合时自动补齐。"
        "有边界时用点在多边形内判断城市，没有边界时可用半径阈值。",
        lead="城市边界",
    )

    add_h2(doc, "3.2 合成演示数据设计")
    add_body(
        doc,
        "演示数据用于验证从原始输入到图件的完整链路，并覆盖趋势、突变、缺测、重复记录、"
        "城市范围和空间趋势等场景。数据由 `scripts/generate_demo_data.R` 以固定随机种子生成，"
        "不使用真实观测。"
    )
    add_bullet(
        doc,
        "4 个站点位于合成城市中心及周边，时段为 1991—2020 年（360 个月）。"
        "月气候态具有双峰型季节循环，区域尺度上叠加了 AR(1) 异常和若干预设的偏湿/偏干年份；"
        "城市站设置了较低的降水均值和更强的下降趋势，`RURAL_02` 在 2008 年设置水平下降。",
        lead="站点",
    )
    add_bullet(
        doc,
        "41 × 41 个格点覆盖 115.8°E—118.2°E、30.8°N—33.2°N，间距约 0.06°；"
        "城市边界为不规则椭圆，包含 64 个城市格点和 1617 个周边格点。"
        "城市格点同样设置较低的降水和更强的下降趋势。",
        lead="网格",
    )
    add_bullet(
        doc,
        "原始站点表有 1441 行（1440 个月 + 1 条重复记录），3 个站点各 1 个缺测月；"
        "网格中约 0.08% 的格点-月被置为缺测。数据以 CSV 和 NetCDF 形式输出，"
        "NetCDF 使用 `days since 1991-01-01` 的 CF 时间单位和 `mm/month` 降水单位。",
        lead="缺陷注入",
    )
    add_body(
        doc,
        "设置 1998 年偏湿、2011 年和 2019 年偏干，是为了在时间序列和空间图上呈现可辨识的湿/干事件；"
        "在 `RURAL_02` 于 2008 年设置水平下降，是为了检验 Pettitt 检验是否能定位突变。"
    )

    add_h2(doc, "3.3 清洗与质控流程")
    add_bullet(
        doc,
        "统一大小写变体和常见别名，把字段映射到 `station`、`date`、`year`、`month`、"
        "`precip`、`lon`、`lat` 等规范列；多余列作为站点元数据保留。",
        lead="列名标准化",
    )
    add_bullet(
        doc,
        "由 `year` + `month` 构造月初日期；已有日期统一截断到月初；无效日期行会被删除并给出警告。",
        lead="时间构造",
    )
    add_bullet(
        doc,
        "空白、NA、哨兵值、负降水转为 NA；不为缺测月份插值，也不把缺测当成零。",
        lead="缺测与异常值",
    )
    add_bullet(
        doc,
        "默认 mm；对 cm、m、inch 以及速率单位做统一换算；速率单位需要月份日期以确定每月的天数。",
        lead="单位换算",
    )
    add_bullet(
        doc,
        "同一站点同一月份的多条记录默认取降水均值，并保留站点级元数据；可用 `dedup = FALSE` 要求报错。",
        lead="重复记录",
    )
    add_bullet(
        doc,
        "按站点补齐从首月到末月的连续月序列，缺失月份补为 NA。这样后续 k 个月滚动窗口不会错位；"
        "`calc_spi()` 在入口再次检查，若发现不完整则停止。",
        lead="月序列补齐",
    )
    add_bullet(
        doc,
        "按城市边界或半径给站点/格点附上 `city_zone`、`in_city` 和 `distance_km`。",
        lead="城市分区",
    )
    add_bullet(
        doc,
        "质量汇总保存为站点表和区域表，包括月数、缺测率、月降水均值和起止时间。",
        lead="质量汇总",
    )

    add_h2(doc, "3.4 数据质量结果")
    station_rows = []
    zone_cn = {"urban": "城市", "surrounding": "周边"}
    site_cn = {"urban": "城市站", "suburban": "郊区站", "rural": "乡村站"}
    for _, row in QA_STATION.sort_values("station").iterrows():
        station_rows.append([
            row["station"],
            zone_cn.get(row["city_zone"], row["city_zone"]),
            site_cn.get(row["site_type"], row["site_type"]),
            int(row["n_months"]),
            int(row["n_missing"]),
            f"{row['missing_pct']:.2f}",
            f"{row['value_mean']:.1f}",
        ])
    add_table(
        doc,
        headers=["站点", "分区", "站点类型", "月数", "缺测月数", "缺测率(%)", "月降水均值(mm)"],
        rows=station_rows,
        widths=[3.0, 2.0, 2.6, 1.6, 1.8, 2.0, 3.0],
        caption="表 2 站点数据质量汇总（清洗后）",
        note="注：原始站点表另含 1 条重复记录，清洗时已合并；月降水均值为 360 个月的算术平均。",
        align=["left", "center", "center", "center", "center", "center", "center"],
    )

    grid_rows = []
    grid_sorted = QA_GRID.copy()
    grid_sorted["_order"] = grid_sorted["city_zone"].map({"urban": 0, "surrounding": 1})
    for _, row in grid_sorted.sort_values("_order").iterrows():
        grid_rows.append([
            zone_cn.get(row["city_zone"], row["city_zone"]),
            int(row["n_cells"]),
            int(row["n_months"]),
            f"{row['missing_pct']:.2f}",
            f"{row['mean_precip']:.1f}",
        ])
    add_table(
        doc,
        headers=["区域", "格点数", "月数", "缺测率(%)", "月降水均值(mm)"],
        rows=grid_rows,
        widths=[3.2, 2.8, 2.4, 3.4, 4.2],
        caption="表 3 格点数据质量汇总（清洗后）",
        note="注：城市格点由城市边界多边形判定；区域均值为 64 个城市格点或 1617 个周边格点的平均。",
        align=["left", "center", "center", "center", "center"],
    )

    add_body(
        doc,
        "清洗后 4 个站点均有 360 个连续月份，缺测只出现在 CITY_01、RURAL_02 和 SUBURB_01，"
        "各 1 个月；RURAL_01 无缺测。网格保持 1681 个格点 × 360 个月，城市单元 64 个、"
        "周边单元 1617 个，缺测率约为 0.08%—0.10%。城市区域的平均月降水（95.4 mm）"
        "低于周边（113.5 mm），与合成数据中设置的城市“干岛”一致。"
    )

    add_h2(doc, "3.5 小结")
    add_body(
        doc,
        "清洗阶段的核心不是“把数据变干净”，而是把规则固定下来：哪些值算缺测、"
        "如何统一单位、如何处理重复记录、如何补齐月份、如何定义城市边界。"
        "这些决定会被后续所有统计继承，因此本项目的清洗函数在入口和出口都做了显式校验，"
        "并把质量汇总作为独立输出保存。"
    )


def add_section4(doc):
    add_h1(doc, "4 方法设计与实现", page_break=False)

    add_h2(doc, "4.1 标准化降水指数（SPI）")
    add_body(
        doc,
        "对给定的时间尺度 k（本报告为 3、6、12 个月），SPI 的计算分为四步："
    )
    add_bullet(
        doc,
        "对每个站点/格点按时间顺序计算 k 个月滚动累计降水。窗口必须完整："
        "前 k−1 个月以及包含缺测的窗口都记为 NA，而不是用部分和代替。",
        lead="滚动累计",
    )
    add_bullet(
        doc,
        "对每个日历月分别拟合 Gamma 分布；默认使用极大似然估计形状和速率参数，"
        "拟合失败时回退到矩估计（`method = \"mom\"` 或 MLE 失败时）。"
        "按日历月拟合可以降低季节循环对 3 个月和 6 个月尺度的干扰。",
        lead="分布拟合",
    )
    add_bullet(
        doc,
        "若拟合样本中零降水比例为 p0，则对正降水拟合 Gamma 分布，"
        "并用 H(x) = p0 + (1 − p0) FΓ(x) 作为混合累积分布；"
        "对 x=0 使用 H(0)=p0。零降水处理遵循 Edwards 和 McKee 的思路[6]。",
        lead="零降水校正",
    )
    add_bullet(
        doc,
        "将 H(x) 截断到 [10⁻⁶, 1 − 10⁻⁶] 后计算 Φ⁻¹(H(x))，得到 SPI。",
        lead="正态变换",
    )
    add_body(
        doc,
        "默认按日历月拟合（`by_month = TRUE`）。每个日历月至少需要 10 个有效值和 4 个非零值，"
        "两个阈值都可以通过参数修改。支持 `calibration = c(start, end)` 指定固定参考期："
        "分布只在参考期内估计，但 SPI 对全部时段计算。这样可以在气候变化评估中避免"
        "“用未来数据训练历史分布”的问题。"
    )
    add_body(
        doc,
        "干湿等级使用表 4 的 9 级划分。默认“干旱月份”阈值为 SPI ≤ -1（中度及以上）；"
        "频率、年统计和事件函数都允许通过 `threshold` 调整。图件中的英文标签与代码输出一致。"
    )
    add_table(
        doc,
        headers=["中文等级", "英文标签", "SPI 范围"],
        rows=[
            ["极端干旱", "Extreme drought", "SPI ≤ -2.0"],
            ["严重干旱", "Severe drought", "(-2.0, -1.5]"],
            ["中度干旱", "Moderate drought", "(-1.5, -1.0]"],
            ["轻度干旱", "Mild drought", "(-1.0, -0.5]"],
            ["正常", "Near normal", "(-0.5, 0.5)"],
            ["轻度湿润", "Mild wet", "[0.5, 1.0)"],
            ["中度湿润", "Moderate wet", "[1.0, 1.5)"],
            ["严重湿润", "Severe wet", "[1.5, 2.0)"],
            ["极端湿润", "Extreme wet", "SPI ≥ 2.0"],
        ],
        widths=[3.8, 4.6, 7.6],
        caption="表 4 SPI 干湿等级划分",
        note=None,
        align=["left", "left", "left"],
    )

    add_h2(doc, "4.2 干旱统计与事件")
    add_body(
        doc,
        "在 SPI 长表的基础上，项目提供四类描述性统计："
    )
    add_bullet(
        doc,
        "对 station × scale 统计 9 个等级的月数和百分比；缺测月份不计入分母，"
        "但会保留在总数旁的 `total` 中。即使某等级没有出现，也会输出 0 值，便于作图与比较。",
        lead="等级频率",
    )
    add_bullet(
        doc,
        "统计 SPI ≤ threshold 的月份比例；默认 threshold 为 -1。",
        lead="阈值频率",
    )
    add_bullet(
        doc,
        "按年统计有效月数、干旱月数、干旱比例、年平均 SPI、最小 SPI 和最大 SPI；"
        "默认要求每年至少 6 个有效 SPI 月。",
        lead="年统计",
    )
    add_bullet(
        doc,
        "把连续的 SPI ≤ threshold 月份合并为一次干旱事件，记录起止日期、历时、"
        "严重度（事件内 −SPI 之和）、强度（严重度/历时）、峰值 SPI 和平均 SPI。"
        "缺测月份会中断事件，不会被当作干旱或非干旱。",
        lead="干旱事件",
    )
    add_body(
        doc,
        "事件表适合识别“长历时、低强度”与“短历时、高强度”两类干旱过程。"
        "在演示中，CITY_01 的 SPI-3 最长事件出现在 2019-08 至 2020-02，历时 7 个月，"
        "严重度约 13.96；这类信息比单一频率更能刻画干旱过程。"
    )

    add_h2(doc, "4.3 趋势与突变检验")
    add_body(
        doc,
        "月尺度 SPI 具有很强的季节性和自相关，直接在月序列上做趋势检验容易得到过于乐观的显著性。"
        "因此本项目默认先把数据年聚合：SPI 取年均值（至少 6 个月），降水取年总量（12 个月完整），"
        "再在年序列上做检验。年聚合仍不能完全消除年际自相关，正式研究建议补充预白化或块自举。"
    )
    add_body(
        doc,
        "Mann-Kendall 检验的统计量为 S = Σ_{i<j} sgn(x_j − x_i)，"
        "使用结值（ties）修正的方差和连续性校正计算双侧 p 值；同时输出 Kendall tau。"
        "Sen 斜率为所有点对斜率的中位数，单位为每年；截距为残差的中位数。"
        "Pettitt 突变检验使用秩统计量 U_t，K = max|U_t|，近似 p 值为"
        " 2 exp[−6K²/(n³+n²)]；`change_time` 取变化前的最后一个年份。"
    )
    add_body(
        doc,
        "趋势结果表包含 n、S、varS、Z、p、tau、trend、Sen 斜率和截距；"
        "突变结果表包含 n、K、p、change_index、change_time、前后均值、方向和显著性。"
        "分组版本会自动按站点/尺度或格点 ID 批量运行。"
    )

    add_h2(doc, "4.4 城市与周边区域比较")
    add_body(
        doc,
        "城市分区由 `city_zone` 表示：城市边界内为 urban，外部为 surrounding。"
        "`zone_mean_ts()` 在每个时点对区域内所有格点/站点求平均，"
        "`compare_zones()` 再把两个区域按年份对齐，对差值做配对 t 检验和配对 Wilcoxon 检验。"
    )
    add_body(
        doc,
        "这里有一个重要的方法性质：SPI 在每个格点/日历月单独标准化，"
        "长期均值接近 0 是定义使然，因此不能用“年均 SPI 的长期均值”比较城市与周边的绝对干湿。"
        "如果关心静态城市干岛，应使用年降水或共同的区域参考分布；如果关心干旱的时序变化，"
        "则可以使用局部 SPI 的趋势和事件。本报告同时给出两种口径，并在第 6 章解释它们的差异。"
    )

    add_h2(doc, "4.5 边界条件与稳健性")
    add_bullet(doc, "滚动窗口含缺测时结果为 NA；序列长度不足 min_obs 或非零样本不足时，分布不拟合。")
    add_bullet(doc, "全零序列或常值正序列无法估计 Gamma 参数，返回 NA，而不是随机噪声。")
    add_bullet(doc, "负降水进入 SPI 函数会直接报错；这类数据应在清洗阶段被识别或纠正。")
    add_bullet(doc, "重复站点-月份记录在清洗阶段合并；未清洗的重复数据会让 SPI 完整性检查失败。")
    add_bullet(doc, "城市边界/半径缺失、NetCDF 维度无法识别、时间轴不是月尺度时，函数给出明确错误信息。")


def add_section5(doc):
    add_h1(doc, "5 系统实现", page_break=False)

    add_h2(doc, "5.1 项目目录")
    add_body(
        doc,
        "项目采用 source-based 组织方式：不依赖 R 包安装，运行 `R/load_all.R` 即可加载函数。"
        "目录中的 R 文件按“读取—清洗—城市—指数—统计—趋势—比较—绘图”拆分，"
        "生成数据、运行演示和 Shiny 界面各自独立。"
    )
    add_code_block(
        doc,
        """
UrbanDroughtR/
├── R/
│   ├── load_all.R        # 加载 dplyr/ggplot2 并 source 全部函数
│   ├── utils.R           # 主题、配色、单位、几何、通用工具
│   ├── read_data.R       # CSV / NetCDF / 城市边界读取
│   ├── clean_data.R      # 清洗、补齐、QC
│   ├── city_mask.R       # 城市边界与分区
│   ├── calc_spi.R        # Gamma 拟合与多尺度 SPI
│   ├── drought_stats.R   # 频率、年统计、事件
│   ├── trend_test.R      # MK、Sen、Pettitt、年聚合
│   ├── compare_zones.R   # 城市—周边比较
│   ├── plot_ts.R         # 时间序列与频率图
│   └── plot_map.R        # 空间分布与趋势图
├── scripts/
│   ├── generate_demo_data.R
│   ├── make_workflow_diagram.py
│   └── build_project_report.py
├── data/
│   ├── raw/              # 合成站点 CSV、NetCDF、城市边界
│   └── processed/        # 清洗后 RDS/CSV
├── output/
│   ├── figures/          # 7 组 PNG + PDF
│   └── tables/           # 统计表、趋势表、session info
├── tests/testthat/       # 7 个测试文件
├── docs/                 # 本报告与报告素材
├── run_demo.R
├── app.R
└── README.md
"""
    )

    add_h2(doc, "5.2 主要模块与接口")
    add_body(
        doc,
        "表 5 汇总了模块划分和职责；函数级接口见附录 A。"
    )
    add_table(
        doc,
        headers=["模块", "文件", "职责"],
        rows=[
            ["数据读取与清洗", "read_data.R, clean_data.R", "CSV/NetCDF/边界读取、缺测与单位处理、月序列补齐、QC"],
            ["城市分区", "city_mask.R", "城市边界裁剪、城市/周边分区与距离"],
            ["SPI", "calc_spi.R", "滚动累计、Gamma 拟合、参考期与多尺度 SPI"],
            ["干旱统计", "drought_stats.R", "等级/阈值频率、年统计和干旱事件"],
            ["趋势与比较", "trend_test.R, compare_zones.R", "MK/Sen/Pettitt、区域均值与按年配对检验"],
            ["绘图与工具", "plot_ts.R, plot_map.R, utils.R", "时序/空间/趋势图、主题、单位、几何与输出"],
        ],
        widths=[2.7, 4.8, 8.5],
        caption="表 5 主要模块与职责",
        note="注：完整函数清单见附录 A；接口均为普通 R 函数，未打包为 CRAN 包。",
        align=["left", "left", "left"],
    )

    add_h2(doc, "5.3 实现要点")
    add_body(
        doc,
        "`R/load_all.R` 通过 source 时的文件路径定位项目根目录，加载 dplyr 和 ggplot2 后按固定顺序 source "
        "全部 R 文件。这样既能在 RStudio 中直接运行，也能在命令行和测试环境中定位函数。"
        "每个函数只依赖显式参数，不读取调用者的全局对象，因此测试脚本可以独立构造输入。"
    )
    add_body(
        doc,
        "数据流采用长表约定：网格单元被赋予伪站点 ID，后续 SPI、统计、趋势和绘图函数不需要知道"
        "数据来自站点还是格点。站点/格点的经纬度、城市分区和站点类型作为元数据在分组循环中保留；"
        "不是站点级的临时列不会进入输出。这个约定减少了站点和格点的双份实现。"
    )
    add_code_block(
        doc,
        """
source("R/load_all.R")

station <- read_station_csv("data/raw/stations_monthly_demo.csv") |>
  clean_monthly() |>
  add_city_zone(city)

spi <- calc_spi(station, scales = c(3, 6, 12))
annual <- annualize(spi, "spi", c("station", "scale"),
                    fun = "mean", min_months = 6)
trend <- run_trend_tests(annual, "annual_value", c("station", "scale"))
""",
    )

    add_h2(doc, "5.4 可视化规范")
    add_body(
        doc,
        "所有图件使用统一的 `theme_urd()`：白底、浅灰网格、深色边框、分层条带标题和底部图例；"
        "干湿等级使用同一套 9 色顺序色板，降水量/频率使用顺序蓝色或棕色系。"
        "图件通过 `save_figure()` 同时输出 PNG（300 dpi）与 PDF（矢量）。"
    )
    add_body(
        doc,
        "时间序列图支持两种样式：柱状图和分类折线。柱状图按 SPI 等级着色，"
        "分类折线用逐月线段着色，线段在图例中保留等级顺序。空间图使用统一的填充色、"
        "城市边界、缺测灰色网格、黑点显著性标记、比例尺和指北针；"
        "所有空间图仅保留必要坐标信息，避免网格线干扰。"
    )
    add_body(
        doc,
        "地图的填充范围在 SPI/趋势图中围绕 0 对称，在频率/降水图中使用顺序色带；"
        "颜色超出图例范围时使用 squish 处理，避免极端值压缩主体分布。"
        "字体可以通过 `options(UrbanDroughtR.font = ...)` 修改。"
    )

    add_h2(doc, "5.5 工程质量与性能")
    add_bullet(
        doc,
        "23 个 R 源文件、约 3,226 行（含测试）；7 个 testthat 文件、121 项断言；"
        "26 个 CSV 输出、1 个 session_info；7 组 PNG/PDF 图件。",
        lead="规模",
    )
    add_bullet(
        doc,
        "固定随机种子生成合成数据；raw/ 和 processed/ 分层；函数按主题拆分而不是堆在一个脚本；"
        "关键错误有明确提示。",
        lead="可维护性",
    )
    add_bullet(
        doc,
        "运行环境 R 4.6.1；dplyr 1.2.1、ggplot2 4.0.4、ncdf4 1.24、testthat 3.3.2、"
        "Shiny 1.15.0；session_info 记录本次运行的包版本。",
        lead="环境",
    )
    add_bullet(
        doc,
        "本机测试中，4 个站点 × 360 月 × 3 尺度的 SPI 计算约 0.11 s；"
        "1681 格点 × 360 月的 SPI-12 约 13.7 s。格点读取和拟合仍为全量内存计算，"
        "更大的数据应预先裁剪。",
        lead="性能",
    )
    add_bullet(
        doc,
        "Shiny 应用在启动时从 raw 数据重新计算站点 SPI，不依赖 processed 中间文件；"
        "这便于演示，但不是生产级服务。",
        lead="交互",
    )

    add_h2(doc, "5.6 运行方式")
    add_body(
        doc,
        "在项目根目录执行以下命令即可复现图件、表格、测试和交互界面："
    )
    add_code_block(
        doc,
        """
# 重新生成全部演示结果（约 20–30 s）
Rscript run_demo.R

# 运行测试
Rscript tests/testthat.R

# 启动 Shiny 浏览界面
Rscript -e "shiny::runApp('.')"

# 重新生成合成原始数据（可选）
Rscript scripts/generate_demo_data.R
""",
    )
    add_body(
        doc,
        "`run_demo.R` 只负责编排和写出，全部计算通过 `R/` 中的函数完成；"
        "`data/processed/` 中会生成清洗后的站点月表、站点 SPI 和格点 SPI-12。"
        "Shiny 界面主要用于浏览站点多尺度 SPI 和等级频率，不包含格点地图。"
    )


def add_section6(doc):
    add_h1(doc, "6 结果与分析", page_break=False)
    add_body(
        doc,
        "以下结果全部来自合成演示数据，目的是验证方法、接口和图件流程，"
        "不应当解释为某个真实城市的气候结论。所有图件由 `run_demo.R` 自动生成，"
        "原始 PNG/PDF 位于 `output/figures/`，统计表位于 `output/tables/`。"
    )

    add_h2(doc, "6.1 站点尺度结果")
    add_body(
        doc,
        "表 6 给出四个站点 SPI-12 年均序列的 Sen 斜率和 Pettitt 突变结果。"
        "RURAL_02 呈现最明显的下降趋势（Sen 斜率约 −0.076/年），"
        "Mann-Kendall p < 0.001；Pettitt 在 2007 年附近检测到突变（p < 0.001），"
        "与合成数据在 2008 年设置的水平下降吻合。SUBURB_01 的 SPI-12 也显著下降"
        "（p = 0.019），其 SPI-6 的 p = 0.030；RURAL_01 无显著趋势，CITY_01 的 SPI-12"
        "在本演示中未达到显著水平（p = 0.613），但 Sen 斜率仍为负。"
    )

    station_result = MK_STATION[MK_STATION["scale"] == 12][
        ["station", "city_zone", "sen_slope", "p_value"]
    ].merge(
        PETTITT_STATION[PETTITT_STATION["scale"] == 12][
            ["station", "change_time", "p_value"]
        ],
        on="station",
        suffixes=("_mk", "_pt"),
    )
    station_result = station_result.sort_values("station")
    station_rows = []
    for _, row in station_result.iterrows():
        station_rows.append([
            row["station"],
            ZONE_CN.get(row["city_zone"], row["city_zone"]),
            fmt_num(row["sen_slope"], 3),
            fmt_p(row["p_value_mk"]),
            f"{int(row['change_time'])}",
            fmt_p(row["p_value_pt"]),
        ])
    add_table(
        doc,
        headers=["站点", "分区", "Sen 斜率(SPI/年)", "MK p", "突变年份", "Pettitt p"],
        rows=station_rows,
        widths=[2.8, 2.0, 3.4, 2.2, 2.2, 3.4],
        caption="表 6 站点 SPI-12 趋势与突变检验结果",
        note="注：趋势和突变检验均基于年均 SPI-12；突变年份为变化前最后一个年份。"
             "SPI-3 和 SPI-6 的逐项结果保存在 `mann_kendall_spi_station.csv` 与 "
             "`pettitt_change_spi_station.csv`。",
        align=["left", "center", "center", "center", "center", "center"],
    )

    add_body(
        doc,
        "图 2 展示城市站 CITY_01 的 SPI-3/6/12 时间序列。可以看到 1998 年前后的明显偏湿、"
        "2011 年和 2019 年前后的持续偏干，以及不同尺度对同一事件的平滑程度差异："
        "SPI-3 对短期波动更敏感，SPI-12 则把 2019 年干旱表现为跨年的持续负异常。"
        "图 3 对比四个站点的 SPI-12，RURAL_02 在 2008 年以后系统性偏低，"
        "与表 6 中的突变检验一致。图 4 给出 SPI-12 的等级频率；"
        "CITY_01 在 337 个有效月中有 44 个 SPI≤−1 的月份（约 13.1%），"
        "RURAL_02 为 66/337（约 19.6%），其余站点介于 12.9%—13.6% 之间。"
    )
    add_figure(
        doc, ROOT / "output/figures/fig1_spi_timeseries_city.png",
        "图 2 城市站 CITY_01 的多尺度 SPI 时间序列（合成演示数据）",
        width_cm=15.0,
    )
    add_figure(
        doc, ROOT / "output/figures/fig2_spi12_stations.png",
        "图 3 四个站点的 SPI-12 对比（合成演示数据）",
        width_cm=13.6,
    )
    add_figure(
        doc, ROOT / "output/figures/fig3_drought_frequency_spi12.png",
        "图 4 SPI-12 等级频率（合成演示数据）",
        width_cm=15.0,
    )

    add_h2(doc, "6.2 格点尺度结果")
    add_body(
        doc,
        "格点尺度上，城市区域与周边区域的平均 SPI-12 趋势差异更明显。"
        "表 7 显示，64 个城市格点的平均 Sen 斜率约为 −0.057/年，"
        "其中 92.2% 的格点在 p < 0.05 水平显著；1617 个周边格点的平均值约为 −0.029/年，"
        "显著比例为 34.9%。城市格点的显著比例明显高于周边，"
        "说明合成数据中设置的城市下降趋势在空间上被空间场和趋势图恢复。"
    )
    grid_result = MK_GRID.copy()
    grid_rows = []
    for zone_value, zone_label in (("urban", "城市"), ("surrounding", "周边")):
        sub = grid_result[grid_result["city_zone"] == zone_value]
        grid_rows.append([
            zone_label,
            int(sub["station"].nunique()),
            fmt_num(sub["sen_slope"].mean(), 3),
            f"{100 * (sub['p_value'] < 0.05).mean():.1f}",
        ])
    add_table(
        doc,
        headers=["区域", "格点数", "平均 Sen 斜率(SPI/年)", "显著格点比例(%)"],
        rows=grid_rows,
        widths=[3.0, 2.6, 5.0, 5.4],
        caption="表 7 格点 SPI-12 趋势按区域汇总",
        note="注：趋势基于各格点年均 SPI-12，采用 Mann-Kendall 检验；显著指 p < 0.05，未做多重检验校正。",
        align=["left", "center", "center", "center"],
    )

    add_body(
        doc,
        "图 5 为 1991—2020 年平均年降水量的空间分布，城市边界内的降水量低于周边，"
        "与表 3 中城市平均月降水 95.4 mm、周边 113.5 mm 的结果一致。"
        "图 6 给出 2019 年 12 月的 SPI-12 空间分布；该月是记录中城市平均 SPI-12 最低的月份，"
        "城市区域平均约 −1.92，周边约 −1.81。由于这是一次区域性强干旱，"
        "整个域都处于负异常，空间图的主要信息是“普遍偏干”以及城市核心与周边之间的轻微差别。"
        "图 7 为年均 SPI-12 的 Sen 趋势图，黑点表示 p < 0.05；城市核心附近的深红色和密集黑点，"
        "与表 7 的统计结果一致。"
    )
    add_figure(
        doc, ROOT / "output/figures/fig4_mean_precip_map.png",
        "图 5 年平均降水量空间分布（1991—2020，合成演示数据）",
        width_cm=13.0,
    )
    add_figure(
        doc, ROOT / "output/figures/fig5_spi12_drought_map.png",
        "图 6 2019 年 12 月 SPI-12 空间分布（合成演示数据）",
        width_cm=13.0,
    )
    add_figure(
        doc, ROOT / "output/figures/fig6_spi12_trend_map.png",
        "图 7 年平均 SPI-12 的 Sen 趋势空间图（合成演示数据）",
        width_cm=13.0,
    )

    add_h2(doc, "6.3 城市与周边区域比较")
    add_body(
        doc,
        "表 8 对比了年降水量和年均 SPI-12 两种口径。年降水量方面，城市均值 1145.0 mm、"
        "周边 1362.3 mm，差值 −217.3 mm；配对 t 检验 p < 0.001，"
        "95% 置信区间约为 −251.1 至 −183.5 mm，配对 Wilcoxon 检验 p ≈ 1.8×10⁻⁶。"
        "这与合成数据中城市区域设置更低降水均值的假设一致。"
    )
    add_body(
        doc,
        "年均 SPI-12 方面，城市与周边的均值分别为 −0.0016 和 −0.0020，差值仅约 0.0005，"
        "配对 t 检验 p = 0.992。这不是“城市与周边没有干旱差异”，"
        "而是局部 SPI 每个格点各自标准化后的必然结果：长期均值被消去，"
        "剩下的主要是时序异常。这个结果验证了在方法上区分“绝对降水差异”和“相对干旱异常”的必要性。"
    )
    add_table(
        doc,
        headers=["指标", "城市均值", "周边均值", "差值", "年数", "配对 t 检验 p"],
        rows=[
            [
                "年降水量(mm)",
                fmt_num(URBAN_PRECIP_SUMMARY.loc[URBAN_PRECIP_SUMMARY["zone"] == "urban", "mean"].iloc[0], 1),
                fmt_num(URBAN_PRECIP_SUMMARY.loc[URBAN_PRECIP_SUMMARY["zone"] == "surrounding", "mean"].iloc[0], 1),
                fmt_num(
                    URBAN_PRECIP_SUMMARY.loc[URBAN_PRECIP_SUMMARY["zone"] == "urban", "mean"].iloc[0]
                    - URBAN_PRECIP_SUMMARY.loc[URBAN_PRECIP_SUMMARY["zone"] == "surrounding", "mean"].iloc[0],
                    1,
                ),
                "30",
                fmt_p(URBAN_PRECIP_TEST.loc[URBAN_PRECIP_TEST["method"] == "paired t-test", "p_value"].iloc[0]),
            ],
            [
                "年均 SPI-12",
                fmt_num(URBAN_SPI_SUMMARY.loc[URBAN_SPI_SUMMARY["zone"] == "urban", "mean"].iloc[0], 4),
                fmt_num(URBAN_SPI_SUMMARY.loc[URBAN_SPI_SUMMARY["zone"] == "surrounding", "mean"].iloc[0], 4),
                fmt_num(
                    URBAN_SPI_SUMMARY.loc[URBAN_SPI_SUMMARY["zone"] == "urban", "mean"].iloc[0]
                    - URBAN_SPI_SUMMARY.loc[URBAN_SPI_SUMMARY["zone"] == "surrounding", "mean"].iloc[0],
                    4,
                ),
                "29",
                fmt_p(URBAN_SPI_TEST.loc[URBAN_SPI_TEST["method"] == "paired t-test", "p_value"].iloc[0]),
            ],
        ],
        widths=[3.5, 2.4, 2.4, 2.0, 1.5, 4.2],
        caption="表 8 城市与周边年降水及年均 SPI-12 比较",
        note="注：差值=城市−周边；年降水 30 年，年均 SPI-12 为 29 年（1991 年 SPI-12 不完整）。"
             "Wilcoxon 检验结果：年降水 p ≈ 1.8×10⁻⁶，年均 SPI-12 p = 1.000。",
        align=["left", "center", "center", "center", "center", "center"],
    )
    add_body(
        doc,
        "图 8 直观展示城市与周边年降水量的年际波动。两条曲线在 1998 年共同偏高、"
        "在 2011 和 2019 年共同偏低，但城市曲线整体下移，差距在多数年份保持稳定。"
        "这种“共同年际波动 + 稳定水平差”的结构，与合成数据的生成方式相符。"
    )
    add_figure(
        doc, ROOT / "output/figures/fig7_urban_rural_precip.png",
        "图 8 城市与周边年降水量对比（合成演示数据）",
        width_cm=14.4,
    )

    add_h2(doc, "6.4 讨论")
    add_body(
        doc,
        "第一，合成实验的已知信号被正确恢复：RURAL_02 的 2008 年水平下降被 Pettitt 检验定位到 2007 年附近；"
        "城市与周边的年降水差异被配对 t 检验和 Wilcoxon 检验识别；"
        "城市格点的显著趋势比例高于周边。这说明从数据输入、清洗、SPI 计算到统计检验的链路是自洽的。"
    )
    add_body(
        doc,
        "第二，城市站在 SPI-12 上没有显著趋势，而 64 个城市格点中 92% 显著。"
        "这并不矛盾：站点只有一个随机实现，年尺度序列的噪声较大；格点区域有更多空间样本，"
        "且合成数据在城市格点设置了趋势。单点显著性和区域显著性不能互相替代，"
        "报告时应同时说明样本单元、区域平均和检验层级。"
    )
    add_body(
        doc,
        "第三，局部 SPI 和年降水回答的是不同问题。年降水可以衡量城市是否“更干”，"
        "局部 SPI 衡量的是相对当地气候的异常程度；如果城市长期平均本来就更低，"
        "局部 SPI 会把这种差异吸收到分布参数中。需要比较城市与周边“绝对干旱频率”时，"
        "应使用共同参考分布、共同的降水百分位阈值，或先对区域偏差做校正。"
        "这一认识直接影响了本项目的输出解释，也是后续工作的重要入口。"
    )
    add_callout(
        doc,
        "关键发现",
        [
            "合成数据与固定随机种子保证了全流程可复现，且已知突变/城市差异能够被正确恢复。",
            "Mann-Kendall 与 Pettitt 在站点尺度给出不同但互补的信息：趋势回答“是否持续变化”，突变回答“何时变化”。",
            "格点空间趋势的显著性比例明显高于单站；空间汇总与单点结论需要分开表述。",
            "局部 SPI 的长期均值接近 0 是标准化的性质，不能据此判断城市/周边绝对干湿。",
        ],
    )


def add_section7(doc):
    add_h1(doc, "7 测试与验证", page_break=False)

    add_h2(doc, "7.1 测试体系")
    add_body(
        doc,
        "单元测试位于 `tests/testthat/`，通过 `Rscript tests/testthat.R` 运行。"
        "测试 helper 会自动定位项目根目录并 source 全部函数；测试不依赖已生成的图件，"
        "除 NetCDF 和站点读取用例外，其余输入都在测试中即时构造。"
    )
    add_table(
        doc,
        headers=["测试文件", "覆盖内容", "断言数"],
        rows=[
            ["test-utils.R", "SPI 分类边界、滚动累计、单位换算、日期、几何、月完整性、列名别名", "25"],
            ["test-clean.R", "缺测/哨兵值、重复记录、补齐、单位、QC", "12"],
            ["test-spi.R", "多尺度 SPI、Gamma 参数、参考期、零降水、负值、完整性", "20"],
            ["test-trend.R", "MK 趋势、结值方差、Sen 斜率、Pettitt 突变、年聚合、分组", "26"],
            ["test-drought-stats.R", "等级频率、阈值频率、年统计、干旱事件", "14"],
            ["test-io-city.R", "CSV/NetCDF 读取、CF 时间、城市分区、几何", "14"],
            ["test-plots.R", "时序柱状/折线、频率图、空间图、城市对比图构建", "10"],
            ["合计", "7 个测试文件", "121"],
        ],
        widths=[3.5, 10.0, 2.5],
        caption="表 9 testthat 测试覆盖与断言数量",
        note="注：断言数为本次运行的 testthat 计数；当前全部通过，无失败、无跳过。",
        align=["left", "left", "center"],
    )

    add_h2(doc, "7.2 覆盖范围")
    add_bullet(
        doc,
        "检查哨兵值、负值、重复记录、缺失月份和单位换算，确保清洗后的站点表 360 个月连续；"
        "也验证 `dedup = FALSE` 会按预期报错。",
        lead="数据清洗",
    )
    add_bullet(
        doc,
        "检查 SPI 分类边界、滚动窗口缺测传播、Gamma 形状/速率、MLE 与矩估计的一致性、"
        "参考期差异、零降水处理和负值拒绝。",
        lead="SPI",
    )
    add_bullet(
        doc,
        "检查递增/递减序列的 MK 趋势、结值方差、Sen 斜率、Pettitt 突变定位、"
        "年聚合的均值/总量和分组返回。",
        lead="统计检验",
    )
    add_bullet(
        doc,
        "检查等级频率包含零计数、SPI≤−1 阈值、年干旱月数、连续事件起止与严重度。",
        lead="干旱统计",
    )
    add_bullet(
        doc,
        "检查站点 CSV、NetCDF 小范围读取、CF 日期转换、城市边界、城市/周边分类和距离。",
        lead="输入与城市",
    )
    add_bullet(
        doc,
        "在所有绘图测试中调用 `ggplot_build()`，确保柱状/折线/空间/对比图均能构建而不只是返回对象。",
        lead="图形",
    )

    add_h2(doc, "7.3 验证结果")
    add_body(
        doc,
        "在 R 4.6.1 上运行的结果为：7 个测试文件、121 项断言全部通过，0 失败、0 跳过。"
        "测试中 SPI 的总体均值接近 0、标准差接近 1，表明按日历月 Gamma 拟合和正态变换工作正常。"
        "合成演示中 Pettitt 能够定位 2007 年附近的突变，配对检验能够识别城市/周边的年降水差异，"
        "与生成数据时的设定一致。"
    )
    add_body(
        doc,
        "Shiny 应用在启动时成功构建 `shiny.appobj`；`run_demo.R` 在严格警告模式下完成全部图件，"
        "没有函数级的运行警告（R 包的构建版本提示不计入应用逻辑）。"
        "项目输出的 7 组 PNG 和 PDF 均能正常打开；本报告中的图件直接引用这些输出。"
    )

    add_h2(doc, "7.4 可复现性")
    add_bullet(doc, "合成数据由固定种子生成，原始输入、生成脚本和结果同时保留。")
    add_bullet(doc, "所有图表由 `run_demo.R` 生成；报告中的表格数值由脚本从 `output/tables/` 读取后渲染。")
    add_bullet(doc, "`output/tables/session_info.txt` 记录了 R 与关键包的版本。")
    add_bullet(doc, "函数测试不依赖工作目录中的临时对象；测试 helper 自动定位项目根目录。")
    add_bullet(doc, "没有初始化 renv；这一限制在第 9 节说明。")

    add_h2(doc, "7.5 测试边界")
    add_body(
        doc,
        "当前测试主要验证函数级正确性和合成数据上的预期行为，覆盖不到真实观测中的异常格式、"
        "长时间缺测、超大 NetCDF、不同投影/曲线网格和非标准城市边界。"
        "Shiny 界面也没有自动化的浏览器端测试。正式交付前，应至少用一份真实站点数据"
        "和一份真实格点数据完成端到端回归，并人工检查图件。"
    )


def add_section8(doc):
    add_h1(doc, "8 项目亮点与特色", page_break=False)
    add_body(
        doc,
        "本项目不是单一脚本，而是把“数据处理—指标计算—统计检验—空间制图”做成了一条可替换输入、"
        "可单独测试的链路。其特色主要体现在以下方面。"
    )
    add_bullet(
        doc,
        "站点 CSV、NetCDF 网格和城市边界共用同一套清洗与分区函数；"
        "格点以伪站点 ID 进入 SPI 和统计流程，避免站点/格点各维护一套实现。"
        "鼠标键入一个命令即可从 raw 数据生成完整图件和表格。",
        lead="端到端封装",
    )
    add_bullet(
        doc,
        "按日历月拟合 Gamma，显式处理零降水和缺测窗口，支持参考期；"
        "趋势/突变在年聚合序列上执行，避免把月尺度季节性和自相关误当成趋势。"
        "这些规则在报告中都有明确说明，而不是隐藏在代码里。",
        lead="方法细节",
    )
    add_bullet(
        doc,
        "提供城市边界/半径两种分区模式，均值、单月、频率和趋势四类空间图；"
        "趋势图自动标记显著性，空值用灰色，城市边界、比例尺和指北针统一。",
        lead="空间与城市",
    )
    add_bullet(
        doc,
        "7 个测试文件、121 项断言，固定随机种子、session_info 和合成数据生成脚本，"
        "使演示结果可以在相同环境中复现。",
        lead="工程与测试",
    )
    add_bullet(
        doc,
        "全部图件采用统一主题、统一干湿色板和 300 dpi/矢量双格式；"
        "图件标签与代码分类一一对应，便于论文或报告直接使用。",
        lead="统一视觉",
    )
    add_bullet(
        doc,
        "报告专门区分了“局部 SPI 相对异常”和“年降水绝对差异”，"
        "并解释了为什么城市年均 SPI 可能没有显著差异。这种可解释性比单一的显著性结论更重要。",
        lead="可解释性",
    )
    add_bullet(
        doc,
        "Shiny 让站点 SPI 可以交互浏览；函数结构允许后续增加 SPEI、共同参考分布、"
        "其他城市边界或新的统计检验，而不必重写输入和绘图层。",
        lead="可扩展性",
    )


def add_section9(doc):
    add_h1(doc, "9 不足与改进", page_break=False)
    add_body(
        doc,
        "当前版本已经完成核心功能和加分项，但仍有以下明确边界。"
        "这些边界既是使用限制，也是下一阶段的路线图。"
    )
    add_bullet(
        doc,
        "演示数据是合成的，尚未用真实城市数据验证。真实数据中的站点迁移、时间缺失、"
        "单位混用、质量控制码和异常极值都可能带来新的边界条件。",
        lead="真实数据验证",
    )
    add_bullet(
        doc,
        "只实现 SPI，没有 SPEI。SPEI 需要气温、潜在蒸散和更长的时间序列；"
        "可以在现有滚动累计和年聚合框架上增加 `calc_spei()`。",
        lead="温度与 SPEI",
    )
    add_bullet(
        doc,
        "局部 SPI 不适合直接比较静态城市/周边绝对干旱频率。若要得到可比较的绝对频率，"
        "需要共同的区域参考分布、共同的降水百分位阈值或偏差校正。",
        lead="共同参考分布",
    )
    add_bullet(
        doc,
        "格点趋势的 p < 0.05 是单点检验，未做多重检验校正；"
        "年序列仍可能有残余自相关。正式出版时应考虑 FDR 校正、预白化或块自举。",
        lead="统计推断",
    )
    add_bullet(
        doc,
        "NetCDF 读取先读入全变量再裁剪，适用于区域月网格；"
        "全球高分辨率数据应改用 terra/stars 的分块读取、延迟计算和投影支持。",
        lead="大数据扩展",
    )
    add_bullet(
        doc,
        "未初始化 renv，也没有把项目封装成正式 R 包。当前依赖由 README 和 session_info 记录；"
        "下一步可用 `renv::init()` 锁定环境，并将函数纳入包结构和 CI。",
        lead="依赖与环境",
    )
    add_bullet(
        doc,
        "Shiny 仅支持站点浏览，未提供格点地图、参数配置和报告导出；"
        "如需对外服务，还要考虑并发、缓存和输入校验。",
        lead="交互界面",
    )
    add_bullet(
        doc,
        "城市边界只使用了合成椭圆，没有结合土地利用、不透水面、热岛或地形；"
        "这些因子可作为后续城市干旱机制分析的协变量。",
        lead="城市过程",
    )


def add_section10(doc):
    add_h1(doc, "10 结论", page_break=False)
    add_body(
        doc,
        "本项目围绕“城市气象干旱时空分析”这一目标，完成了站点/格点月降水的读取与清洗、"
        "按日历月 Gamma 拟合的多尺度 SPI、干旱频率与事件、Mann-Kendall/Sen 趋势、"
        "Pettitt 突变、城市范围掩膜和城市—周边对比，并配套统一图件、统计表、测试和 Shiny 浏览界面。"
        "三个核心版本的功能均已落地，函数封装、单元测试和 Shiny 加分项已完成，renv 尚未初始化。"
    )
    add_body(
        doc,
        "合成演示表明：项目流程能够恢复预设的水平突变和城市降水差异；"
        "同时，局部 SPI 的标准化性质决定了它不适合用于静态均值的城市比较，"
        "而更适合时序异常和趋势分析。这个结论提醒使用者，在解释“城市是否更干”之前，"
        "要先明确是绝对降水量、局部相对异常，还是共同的区域参考。"
    )
    add_body(
        doc,
        "工具包可以作为一个可复现的研究/教学基础。下一步最优先的工作是接入真实城市数据并做端到端验证，"
        "随后加入 SPEI、共同参考分布、多重检验校正和 renv/包化；"
        "在这些工作完成前，本报告的数值结论仅代表合成数据的流程验证。"
    )


def add_references(doc):
    add_h1(doc, "参考文献", page_break=True)
    refs = [
        "[1] McKee, T. B., Doesken, N. J., & Kleist, J. (1993). The relationship of drought frequency and duration to time scales. Proceedings of the 8th Conference on Applied Climatology, 179–184.",
        "[2] Mann, H. B. (1945). Nonparametric tests against trend. Econometrica, 13(3), 245–259.",
        "[3] Kendall, M. G. (1975). Rank Correlation Methods. London: Charles Griffin.",
        "[4] Sen, P. K. (1968). Estimates of the regression coefficient based on Kendall's tau. Journal of the American Statistical Association, 63(324), 1379–1389.",
        "[5] Pettitt, A. N. (1979). A non-parametric approach to the change-point problem. Journal of the Royal Statistical Society: Series C, 28(2), 126–135.",
        "[6] Edwards, D. C., & McKee, T. B. (1997). Characteristics of 20th Century Drought in the United States at Multiple Time Scales. Climatology Report 97-2, Colorado State University.",
        "[7] R Core Team (2026). R: A Language and Environment for Statistical Computing. Vienna: R Foundation for Statistical Computing.",
        "[8] Wickham, H. (2016). ggplot2: Elegant Graphics for Data Analysis. New York: Springer.",
    ]
    for ref in refs:
        p = doc.add_paragraph(style="Normal")
        p.paragraph_format.first_line_indent = Cm(-0.75)
        p.paragraph_format.left_indent = Cm(0.75)
        p.paragraph_format.space_after = Pt(5)
        p.paragraph_format.line_spacing = 1.25
        run = p.add_run(ref)
        set_run_font(run, size=9.8)


def add_appendix_a(doc):
    add_h1(doc, "附录 A 函数清单", page_break=True)
    add_body(
        doc,
        "下表按模块列出主要函数。函数名可以直接在 source `R/load_all.R` 后调用；"
        "`read_monthly_precip`、`plot_spi` 和 `rolling_precip` 是为兼容项目初始骨架提供的别名。"
    )
    add_table(
        doc,
        headers=["模块", "文件/接口"],
        rows=[
            ["数据读取", "read_station_csv, read_monthly_precip, read_nc_precip, read_city_boundary, nc_time_to_date, parse_cf_origin"],
            ["清洗", "clean_monthly, quality_summary, complete_monthly_groups"],
            ["城市", "get_city_boundary, get_city_bbox, classify_city_points, add_city_zone, crop_city_extent, mask_city_grid"],
            ["SPI", "roll_sum_complete, fit_gamma_mle, fit_gamma_mom, fit_gamma, spi_standardize, calc_spi, rolling_precip"],
            ["干旱统计", "spi_category, is_drought, drought_frequency, dry_frequency, drought_annual_summary, drought_events"],
            ["趋势与突变", "mann_kendall, sens_slope, trend_test, run_trend_tests, pettitt_test, run_pettitt_tests, annualize"],
            ["城市比较", "zone_mean_ts, compare_zones"],
            ["绘图与输出", "plot_spi_ts, plot_spi, plot_drought_frequency, plot_zone_comparison, plot_spatial_grid, plot_spi_map, plot_trend_map, plot_drought_frequency_map, theme_urd, scale_fill_drought, save_figure"],
            ["工具", "standardise_columns, precip_units_to_mm, haversine_km, point_in_polygon, days_in_month, month_index, month_start, decimal_year, write_table"],
        ],
        widths=[2.5, 13.5],
        caption="表 10 主要函数清单",
        note="注：上表偏重对外接口，内部帮助函数从略；完整定义见 `R/` 目录。",
        align=["left", "left"],
    )


def add_appendix_b(doc):
    add_h1(doc, "附录 B 数据字典", page_break=False)
    add_body(
        doc,
        "下表列出清洗表、SPI 表、统计表和趋势表中最常见的字段。字段名在代码中保持英文，"
        "图表和报告中使用中文解释。"
    )
    rows = [
        ["station", "字符", "站点 ID 或格点伪站点 ID（如 G00001）", "清洗/SPI/统计"],
        ["date", "Date", "月初日期", "清洗/SPI"],
        ["year", "整数", "年份", "清洗/SPI/统计"],
        ["month", "整数", "月份 1–12", "清洗/SPI"],
        ["precip", "数值", "月降水量（mm）", "清洗/SPI 输入"],
        ["lon", "数值", "经度", "站点/格点元数据"],
        ["lat", "数值", "纬度", "站点/格点元数据"],
        ["city_zone", "字符", "urban / surrounding", "城市分区/比较"],
        ["site_type", "字符", "urban / suburban / rural", "站点元数据"],
        ["scale", "整数", "SPI 时间尺度（3/6/12 月）", "SPI/统计/趋势"],
        ["precip_sum", "数值", "k 个月滚动累计降水", "SPI 表"],
        ["spi", "数值", "标准化降水指数", "SPI 表"],
        ["category", "因子", "SPI 等级（9 级）", "SPI/频率"],
        ["annual_value", "数值", "年聚合值（年均 SPI 或年降水）", "趋势/比较"],
        ["sen_slope", "数值", "Sen 斜率（每年）", "趋势表"],
        ["p_value", "数值", "Mann-Kendall 或 Pettitt 的 p 值", "趋势/突变"],
        ["change_time", "数值/日期", "Pettitt 突变前最后一年", "突变表"],
        ["event_id", "整数", "干旱事件编号", "事件表"],
        ["duration_months", "整数", "事件持续月数", "事件表"],
        ["severity", "数值", "事件严重度（−SPI 之和）", "事件表"],
        ["intensity", "数值", "事件强度（严重度/历时）", "事件表"],
        ["peak_spi", "数值", "事件内最小 SPI", "事件表"],
    ]
    add_table(
        doc,
        headers=["字段", "类型", "含义", "主要位置"],
        rows=rows,
        widths=[2.6, 1.8, 7.3, 4.3],
        caption="表 11 主要数据字段",
        note="注：统计表的 n、total、percent 等字段含义见表名与函数文档；本表只列主干字段。",
        align=["left", "left", "left", "left"],
    )


def add_appendix_c(doc):
    add_h1(doc, "附录 C 运行与输出", page_break=False)
    add_h2(doc, "C.1 运行命令")
    add_code_block(
        doc,
        """
# 在 UrbanDroughtR 项目根目录
Rscript scripts/generate_demo_data.R   # 可选：重新生成合成数据
Rscript run_demo.R                     # 生成全部图件和表格
Rscript tests/testthat.R               # 运行 121 项断言
Rscript -e "shiny::runApp('.')"        # 启动站点级 Shiny
""",
    )
    add_h2(doc, "C.2 主要输出")
    add_bullet(
        doc,
        "`output/figures/fig1_spi_timeseries_city.*`、`fig2_spi12_stations.*`、"
        "`fig3_drought_frequency_spi12.*`、`fig4_mean_precip_map.*`、"
        "`fig5_spi12_drought_map.*`、`fig6_spi12_trend_map.*`、"
        "`fig7_urban_rural_precip.*`（每组含 PNG/PDF）。",
        lead="图件",
    )
    add_bullet(
        doc,
        "`output/tables/` 下的质量控制、干旱频率、年干旱月份、事件、MK、Pettitt、"
        "城市—周边比较和 session_info。",
        lead="表格",
    )
    add_bullet(
        doc,
        "`data/processed/stations_clean.rds`（或 CSV）、`spi_station.rds`、"
        "`spi_grid_12.rds`。",
        lead="处理后数据",
    )
    add_h2(doc, "C.3 数据与代码可用性")
    add_body(
        doc,
        "全部合成原始数据、R 函数、测试、图件和本报告的生成脚本都在 UrbanDroughtR 项目内。"
        "演示数据不包含真实观测；替换真实数据时，请同时核对单位、缺测标记、时间轴和城市边界。"
        "本报告由 `scripts/build_project_report.py` 从项目结果表和图件自动组装，"
        "页码与目录在生成后进行一次校验。"
    )


def add_appendix_d(doc):
    add_h1(doc, "附录 D 简历表述", page_break=False)
    add_body(
        doc,
        "以下表述可直接用于简历或作品集；如果采用更长的版本，建议在面试时准备对现有局限的回答。"
    )
    p = doc.add_paragraph(style="Callout Text")
    p.paragraph_format.first_line_indent = Cm(0)
    p.paragraph_format.left_indent = Cm(0.3)
    run = p.add_run(
        "基于 R 独立开发城市干旱时空分析工具包 UrbanDroughtR，支持站点 CSV 与 NetCDF "
        "格点月降水读取和清洗、按日历月 Gamma 拟合的多尺度 SPI、Mann-Kendall/Sen 趋势与 "
        "Pettitt 突变检验、城市—周边比较；输出统一配色与 300 dpi/矢量图件，"
        "编写 121 项 testthat 断言并提供 Shiny 交互浏览。"
    )
    set_run_font(run, size=10.5)
    add_body(
        doc,
        "较短版本可以保留最初的项目描述：基于 R 开发城市干旱时空分析项目，"
        "实现气象站点数据清洗、多尺度 SPI 计算、Mann-Kendall 趋势检验及空间可视化，"
        "支持 NetCDF 格点数据处理，输出标准化统计表格与论文级图件。"
    )
    add_h2(doc, "D.1 面试讲解要点")
    add_bullet(doc, "为什么按日历月拟合 Gamma，而不是把全部月份混在一起？——避免季节循环混入分布参数。")
    add_bullet(doc, "为什么趋势检验用年均 SPI？——月尺度自相关和季节性会伪造显著性，年聚合是折中。")
    add_bullet(doc, "为什么城市年均 SPI 没有差异？——局部 SPI 标准化会消除静态均值；应改用年降水或共同参考分布。")
    add_bullet(doc, "如何保证可复现？——固定种子、原始数据+生成脚本、session_info、函数测试、自动图件。")
    add_bullet(doc, "最大的工程难点？——站点与格点统一成长表、缺测窗口、城市分区和不同数据结构的接口一致性。")


def build():
    make_diagram()
    doc = Document()
    setup_page(doc)
    configure_styles(doc)
    doc.core_properties.title = "UrbanDroughtR 项目报告"
    doc.core_properties.subject = "城市气象干旱时空分析工具包"
    doc.core_properties.author = "UrbanDroughtR 项目组"
    doc.core_properties.keywords = "SPI, 城市干旱, Mann-Kendall, Pettitt, NetCDF, R, Shiny"

    add_cover(doc)
    doc.add_page_break()
    add_abstract(doc)
    add_english_abstract(doc)
    add_toc(doc)
    add_section1(doc)
    add_section2(doc)
    add_section3(doc)
    add_section4(doc)
    add_section5(doc)
    add_section6(doc)
    add_section7(doc)
    add_section8(doc)
    add_section9(doc)
    add_section10(doc)
    add_references(doc)
    add_appendix_a(doc)
    add_appendix_b(doc)
    add_appendix_c(doc)
    add_appendix_d(doc)

    DOCS.mkdir(parents=True, exist_ok=True)
    doc.save(OUT_DOCX)
    print(f"Saved {OUT_DOCX}")


if __name__ == "__main__":
    build()

