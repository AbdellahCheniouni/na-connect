#!/usr/bin/env python3
"""Generate the NA Connect logo and icon set (original artwork, drawn with cairo).

Run from the project root:  python3 tools/make_icons.py
Needs: pip install cairocffi pillow   (and the Inter font, or any sans-serif).
"""
import io
import math
import os
import sys

import cairocffi as cairo
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
NAVY = (0x0B / 255, 0x1F / 255, 0x3A / 255)
NAVY2 = (0x0F / 255, 0x4C / 255, 0x5C / 255)
TEAL = (0x2D / 255, 0xD4 / 255, 0xBF / 255)
TEAL2 = (0x14 / 255, 0xB8 / 255, 0xA6 / 255)
WHITE = (1, 1, 1)


def rounded_rect(ctx, x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()


def draw_mark(ctx, size, tile=True):
    """Draw the app mark into a size x size box (origin top-left)."""
    ctx.save()
    ctx.scale(size / 1024.0, size / 1024.0)
    if tile:
        g = cairo.LinearGradient(0, 0, 1024, 1024)
        g.add_color_stop_rgb(0, *NAVY)
        g.add_color_stop_rgb(1, *NAVY2)
        rounded_rect(ctx, 0, 0, 1024, 1024, 226)
        ctx.set_source(g)
        ctx.fill()
    # monitor
    ctx.set_source_rgb(*WHITE)
    ctx.set_line_width(58)
    ctx.set_line_join(cairo.LINE_JOIN_ROUND)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    rounded_rect(ctx, 190, 235, 644, 420, 70)
    ctx.stroke()
    ctx.move_to(512, 655)
    ctx.line_to(512, 745)
    ctx.stroke()
    ctx.move_to(372, 760)
    ctx.line_to(652, 760)
    ctx.stroke()
    # pointer (remote control cursor)
    pts = [(585, 395), (585, 800), (690, 705), (760, 850), (850, 810), (780, 670), (915, 670)]
    ctx.move_to(*pts[0])
    for p in pts[1:]:
        ctx.line_to(*p)
    ctx.close_path()
    ctx.set_line_width(34)
    ctx.set_source_rgb(*NAVY)
    ctx.stroke_preserve()
    g2 = cairo.LinearGradient(585, 395, 915, 850)
    g2.add_color_stop_rgb(0, *TEAL)
    g2.add_color_stop_rgb(1, *TEAL2)
    ctx.set_source(g2)
    ctx.fill()
    ctx.restore()


def mark_png(size, tile=True):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
    c = cairo.Context(s)
    draw_mark(c, size, tile)
    buf = io.BytesIO()
    s.write_to_png(buf)
    buf.seek(0)
    return Image.open(buf).convert("RGBA")


def wide_logo(text_rgb, height=120):
    """Header logo, max 300x60 in the UI, rendered at 2x."""
    width = 600
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, width, height)
    c = cairo.Context(s)
    c.save()
    c.translate(6, (height - 100) / 2.0)
    draw_mark(c, 100)
    c.restore()
    c.select_font_face("Inter", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    c.set_font_size(58)
    c.set_source_rgb(*text_rgb)
    ext = c.text_extents("NA Connect")
    # text_extents -> (x_bearing, y_bearing, width, height, x_advance, y_advance)
    c.move_to(126, height / 2.0 + ext[3] / 2.0 - 2)
    c.show_text("NA ")
    c.set_source_rgb(*TEAL2)
    c.show_text("Connect")
    buf = io.BytesIO()
    s.write_to_png(buf)
    buf.seek(0)
    return Image.open(buf).convert("RGBA")


def out(path):
    p = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    return p


def main():
    big = mark_png(1024)
    big.save(out("res/icon.png"))
    big.resize((1024, 1024)).save(out("res/mac-icon.png"))
    for n, name in ((32, "32x32"), (64, "64x64"), (128, "128x128"), (256, "128x128@2x")):
        mark_png(n).save(out(f"res/{name}.png"))
    sizes = [(16, 16), (20, 20), (24, 24), (32, 32), (40, 40), (48, 48), (64, 64), (96, 96), (128, 128), (256, 256)]
    ico_src = mark_png(256)
    ico_src.save(out("res/icon.ico"), sizes=sizes)
    ico_src.save(out("flutter/windows/runner/resources/app_icon.ico"), sizes=sizes)
    mark_png(32).save(out("res/tray-icon.ico"), sizes=[(32, 32), (16, 16)])
    # Flutter UI assets (git-ignored upstream: add with `git add -f`)
    mark_png(256).save(out("flutter/assets/icon.png"))
    wide_logo(NAVY).save(out("flutter/assets/logo.png"))
    wide_logo(NAVY).save(out("flutter/assets/logo_light.png"))
    wide_logo(WHITE).save(out("flutter/assets/logo_dark.png"))
    # preview sheet
    sheet = Image.new("RGBA", (1300, 460), (238, 242, 247, 255))
    sheet.alpha_composite(mark_png(300), (30, 30))
    sheet.alpha_composite(mark_png(128), (360, 30))
    sheet.alpha_composite(mark_png(48), (360, 190))
    sheet.alpha_composite(mark_png(32), (430, 190))
    light = Image.new("RGBA", (620, 150), (255, 255, 255, 255))
    light.alpha_composite(wide_logo(NAVY), (10, 10))
    dark = Image.new("RGBA", (620, 150), (14, 25, 44, 255))
    dark.alpha_composite(wide_logo(WHITE), (10, 10))
    sheet.alpha_composite(light, (650, 30))
    sheet.alpha_composite(dark, (650, 200))
    sheet.save(out("docs/brand-preview.png"))
    print("icons written")


if __name__ == "__main__":
    sys.exit(main())
