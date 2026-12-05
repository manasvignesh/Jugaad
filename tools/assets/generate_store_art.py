"""Generates original branding, icons, feature graphic, and UI textures for JUGAAD."""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont


PALETTE = {
    "indigo_bg": (28, 34, 62, 255),
    "indigo_deep": (18, 22, 42, 255),
    "saffron": (244, 152, 36, 255),
    "mango_gold": (255, 198, 56, 255),
    "terracotta": (208, 88, 54, 255),
    "neem_green": (46, 156, 102, 255),
    "bamboo": (222, 186, 104, 255),
    "cream": (252, 244, 226, 255),
    "blueprint_line": (72, 114, 168, 95),
}


def load_font(size: int, bold: bool = True) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        "C:/Windows/Fonts/segoeuib.ttf" if bold else "C:/Windows/Fonts/segoeui.ttf",
        "C:/Windows/Fonts/arialbd.ttf" if bold else "C:/Windows/Fonts/arial.ttf",
    ]
    for path in candidates:
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def draw_gear_emblem(draw: ImageDraw.ImageDraw, cx: float, cy: float, r_outer: float, teeth: int = 10) -> None:
    pts = []
    r_inner = r_outer * 0.80
    for i in range(teeth * 4):
        ang = (2.0 * math.pi * i) / (teeth * 4)
        rad = r_outer if (i % 4 in (1, 2)) else r_inner
        pts.append((cx + math.cos(ang) * rad, cy + math.sin(ang) * rad))
    draw.polygon(pts, fill=PALETTE["saffron"], outline=PALETTE["cream"], width=4)
    draw.ellipse(
        [cx - r_outer * 0.62, cy - r_outer * 0.62, cx + r_outer * 0.62, cy + r_outer * 0.62],
        fill=PALETTE["indigo_deep"],
        outline=PALETTE["mango_gold"],
        width=6,
    )
    # Bamboo cross-brace & bicycle spokes inside emblem
    for deg in (25, 115, 205, 295):
        a = math.radians(deg)
        draw.line(
            [cx, cy, cx + math.cos(a) * r_outer * 0.56, cy + math.sin(a) * r_outer * 0.56],
            fill=PALETTE["bamboo"],
            width=8,
        )
    # Stylized mango payload silhouette at center
    draw.ellipse(
        [cx - r_outer * 0.25, cy - r_outer * 0.20, cx + r_outer * 0.25, cy + r_outer * 0.28],
        fill=PALETTE["mango_gold"],
        outline=PALETTE["terracotta"],
        width=5,
    )
    draw.polygon(
        [
            (cx + r_outer * 0.02, cy - r_outer * 0.22),
            (cx + r_outer * 0.24, cy - r_outer * 0.36),
            (cx + r_outer * 0.14, cy - r_outer * 0.14),
        ],
        fill=PALETTE["neem_green"],
    )


def make_app_icon(out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    size = 512
    img = Image.new("RGBA", (size, size), PALETTE["indigo_bg"])
    draw = ImageDraw.Draw(img)

    # Blueprint grid lines
    for step in range(32, size, 48):
        draw.line([(step, 0), (step, size)], fill=PALETTE["blueprint_line"], width=2)
        draw.line([(0, step), (size, step)], fill=PALETTE["blueprint_line"], width=2)

    # Rounded corner terracotta border accent
    draw.rounded_rectangle([18, 18, size - 18, size - 18], radius=96, outline=PALETTE["terracotta"], width=12)
    draw_gear_emblem(draw, size * 0.5, size * 0.45, 154)

    font = load_font(62, bold=True)
    text = "JUGAAD"
    bbox = draw.textbbox((0, 0), text, font=font)
    tw = bbox[2] - bbox[0]
    draw.text(((size - tw) / 2, size - 102), text, font=font, fill=PALETTE["cream"])
    img.save(out_dir / "app_icon.png")

    # Adaptive background & foreground (432x432)
    bg = Image.new("RGBA", (432, 432), PALETTE["indigo_bg"])
    bg_draw = ImageDraw.Draw(bg)
    for step in range(24, 432, 44):
        bg_draw.line([(step, 0), (step, 432)], fill=PALETTE["blueprint_line"], width=2)
        bg_draw.line([(0, step), (432, step)], fill=PALETTE["blueprint_line"], width=2)
    bg.save(out_dir / "icon_adaptive_bg.png")

    fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    fg_draw = ImageDraw.Draw(fg)
    draw_gear_emblem(fg_draw, 216, 216, 118)
    fg.save(out_dir / "icon_adaptive_fg.png")


def make_feature_graphic(store_dir: Path) -> None:
    w, h = 1024, 500
    img = Image.new("RGBA", (w, h), PALETTE["indigo_bg"])
    draw = ImageDraw.Draw(img)

    for step in range(0, w, 40):
        draw.line([(step, 0), (step, h)], fill=PALETTE["blueprint_line"], width=1)
    for step in range(0, h, 40):
        draw.line([(0, step), (w, step)], fill=PALETTE["blueprint_line"], width=1)

    # Terracotta rooftop silhouette along bottom
    draw.rectangle([0, 390, w, h], fill=PALETTE["terracotta"])
    draw.rectangle([0, 390, w, 402], fill=PALETTE["saffron"])

    # Stylized bridge + contraption illustration on left
    draw.line([(80, 390), (220, 290), (380, 290), (470, 390)], fill=PALETTE["bamboo"], width=12)
    draw.ellipse([190, 240, 260, 310], outline=PALETTE["cream"], width=8)
    draw.ellipse([330, 240, 400, 310], outline=PALETTE["cream"], width=8)
    draw.rounded_rectangle([205, 225, 385, 275], radius=12, fill=PALETTE["saffron"], outline=PALETTE["cream"], width=4)
    draw.ellipse([268, 175, 322, 232], fill=PALETTE["mango_gold"], outline=PALETTE["terracotta"], width=4)

    title_font = load_font(86, bold=True)
    sub_font = load_font(34, bold=True)
    tag_font = load_font(24, bold=False)

    draw.text((505, 115), "JUGAAD", font=title_font, fill=PALETTE["mango_gold"])
    draw.text((508, 215), "MAKE IT WORK", font=sub_font, fill=PALETTE["cream"])
    draw.text((508, 275), "Same Problem. Same Materials.", font=tag_font, fill=PALETTE["bamboo"])
    draw.text((508, 308), "Completely Different Solutions.", font=tag_font, fill=PALETTE["bamboo"])

    store_dir.mkdir(parents=True, exist_ok=True)
    img.save(store_dir / "feature_graphic.png")


def make_textures(tex_dir: Path) -> None:
    tex_dir.mkdir(parents=True, exist_ok=True)
    grid = Image.new("RGBA", (256, 256), (26, 35, 58, 255))
    gd = ImageDraw.Draw(grid)
    for i in range(0, 256, 32):
        col = (68, 108, 158, 255) if i % 128 == 0 else (40, 62, 98, 255)
        gd.line([(i, 0), (i, 256)], fill=col, width=2 if i % 128 == 0 else 1)
        gd.line([(0, i), (256, i)], fill=col, width=2 if i % 128 == 0 else 1)
    grid.save(tex_dir / "blueprint_grid.png")

    stripes = Image.new("RGBA", (64, 64), (255, 255, 255, 0))
    sd = ImageDraw.Draw(stripes)
    for x in range(-64, 128, 16):
        sd.line([(x, 0), (x + 64, 64)], fill=(255, 255, 255, 190), width=5)
    stripes.save(tex_dir / "colorblind_stripes.png")


def main() -> None:
    root = Path(__file__).resolve().parents[2]
    make_app_icon(root / "godot" / "assets" / "branding")
    make_textures(root / "godot" / "assets" / "textures")
    make_feature_graphic(root / "store")
    print("Generated app icons, textures, and feature graphic successfully.")


if __name__ == "__main__":
    main()
