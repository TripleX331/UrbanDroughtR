from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "assets" / "tech_route.png"

FONT_REGULAR = "C:/Windows/Fonts/msyh.ttc"
FONT_BOLD = "C:/Windows/Fonts/msyhbd.ttc"


def font(size, bold=False):
    return ImageFont.truetype(FONT_BOLD if bold else FONT_REGULAR, size=size)


def draw_multiline_center(draw, text, center_x, top_y, fnt, fill, line_height):
    lines = text.split("\n")
    for i, line in enumerate(lines):
        box = draw.textbbox((0, 0), line, font=fnt)
        width = box[2] - box[0]
        draw.text((center_x - width / 2, top_y + i * line_height), line, font=fnt, fill=fill)


def make_diagram():
    width, height = 1900, 600
    image = Image.new("RGB", (width, height), "white")
    draw = ImageDraw.Draw(image)

    steps = [
        ("1", "数据读取", "站点 CSV\nNetCDF 格点\n城市边界", "#1F3A5F"),
        ("2", "清洗质控", "缺测与异常值\n单位统一\n月序列补齐", "#2A6F8F"),
        ("3", "多尺度 SPI", "Gamma 日历月拟合\nSPI-3 / 6 / 12\n零降水校正", "#2E8B7A"),
        ("4", "统计检验", "频率与事件\nMK / Sen 趋势\nPettitt 突变", "#C08A32"),
        ("5", "可视化与导出", "300 dpi PNG / PDF\n统计表 CSV\nShiny 浏览", "#7460A7"),
    ]

    card_w, card_h = 300, 390
    gap = 70
    margin_x = 60
    top = 80

    title_font = font(38, bold=True)
    desc_font = font(28)
    number_font = font(32, bold=True)
    footer_font = font(26)

    for i, (number, title, desc, color) in enumerate(steps):
        x = margin_x + i * (card_w + gap)
        y = top

        draw.rounded_rectangle(
            (x, y, x + card_w, y + card_h),
            radius=26,
            fill="#F8FAFC",
            outline="#D9E2EC",
            width=3,
        )

        circle_r = 33
        cx = x + card_w / 2
        cy = y + 58
        draw.ellipse(
            (cx - circle_r, cy - circle_r, cx + circle_r, cy + circle_r),
            fill=color,
        )
        bbox = draw.textbbox((0, 0), number, font=number_font)
        tw = bbox[2] - bbox[0]
        th = bbox[3] - bbox[1]
        draw.text(
            (cx - tw / 2, cy - th / 2 - 2),
            number,
            font=number_font,
            fill="white",
        )

        # Title centred across the card.
        title_box = draw.textbbox((0, 0), title, font=title_font)
        title_w = title_box[2] - title_box[0]
        draw.text(
            (x + (card_w - title_w) / 2, y + 116),
            title,
            font=title_font,
            fill="#1F2937",
        )

        # Short coloured divider under the title.
        draw.rounded_rectangle(
            (cx - 34, y + 172, cx + 34, y + 176),
            radius=2,
            fill=color,
        )

        draw_multiline_center(
            draw,
            desc,
            cx,
            y + 205,
            desc_font,
            "#475569",
            48,
        )

        if i < len(steps) - 1:
            arrow_y = y + 250
            x1 = x + card_w + 10
            x2 = x + card_w + gap - 10
            draw.line((x1, arrow_y, x2 - 16, arrow_y), fill="#94A3B8", width=4)
            draw.polygon(
                [(x2, arrow_y), (x2 - 18, arrow_y - 10), (x2 - 18, arrow_y + 10)],
                fill="#94A3B8",
            )

    footer = "统一 R 函数库  ·  testthat 121 项断言  ·  Shiny 交互浏览"
    box = draw.textbbox((0, 0), footer, font=footer_font)
    footer_w = box[2] - box[0]
    draw.text(
        ((width - footer_w) / 2, 520),
        footer,
        font=footer_font,
        fill="#64748B",
    )

    OUT.parent.mkdir(parents=True, exist_ok=True)
    image.save(OUT, dpi=(300, 300))
    print(OUT)


if __name__ == "__main__":
    make_diagram()
