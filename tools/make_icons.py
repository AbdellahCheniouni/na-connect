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
# Brand palette: red and white (original artwork; not AnyDesk's mark).
RED_HI = (0xFF / 255, 0x4B / 255, 0x4B / 255)   # tile gradient, top-left
RED_LO = (0xC1 / 255, 0x12 / 255, 0x1F / 255)   # tile gradient, bottom-right
RED = (0xD0 / 255, 0x1B / 255, 0x2A / 255)      # accent used in the UI (D01B2A)
RED_ON_DARK = (0xFF / 255, 0x5C / 255, 0x62 / 255)  # lighter red for dark backgrounds
INK = (0x1B / 255, 0x1D / 255, 0x23 / 255)      # wordmark on light backgrounds
WHITE = (1, 1, 1)


def rounded_rect(ctx, x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()


def pointer_path(ctx, ox, oy, s):
    """Classic arrow cursor, tip at (ox, oy), height about 0.98*s."""
    pts = [(0, 0), (0, 0.86), (0.2, 0.68), (0.33, 0.98), (0.46, 0.93), (0.33, 0.63), (0.58, 0.63)]
    ctx.move_to(ox + pts[0][0] * s, oy + pts[0][1] * s)
    for px, py in pts[1:]:
        ctx.line_to(ox + px * s, oy + py * s)
    ctx.close_path()


def draw_mark(ctx, size, tile=True):
    """Draw the app mark into a size x size box (origin top-left).

    A white "N" (two bars and a diagonal, rounded ends) with a remote-control
    cursor at its lower right, on a red squircle with a soft top-left light.
    """
    ctx.save()
    ctx.scale(size / 1024.0, size / 1024.0)
    if tile:
        g = cairo.LinearGradient(0, 0, 1024, 1024)
        g.add_color_stop_rgb(0, *RED_HI)
        g.add_color_stop_rgb(1, *RED_LO)
        rounded_rect(ctx, 0, 0, 1024, 1024, 230)
        ctx.set_source(g)
        ctx.fill()
        glow = cairo.RadialGradient(260, 140, 0, 260, 140, 760)
        glow.add_color_stop_rgba(0, 1, 1, 1, 0.26)
        glow.add_color_stop_rgba(1, 1, 1, 1, 0)
        rounded_rect(ctx, 0, 0, 1024, 1024, 230)
        ctx.set_source(glow)
        ctx.fill()
    ink = WHITE if tile else RED
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    ctx.set_line_join(cairo.LINE_JOIN_ROUND)
    # soft shadow under the letter (tile only)
    if tile:
        ctx.set_source_rgba(0.45, 0, 0.05, 0.28)
        ctx.set_line_width(112)
        ctx.move_to(280, 758)
        ctx.line_to(280, 302)
        ctx.line_to(640, 758)
        ctx.line_to(640, 302)
        ctx.stroke()
    ctx.set_source_rgb(*ink)
    ctx.set_line_width(112)
    ctx.move_to(280, 740)
    ctx.line_to(280, 284)
    ctx.line_to(640, 740)
    ctx.line_to(640, 284)
    ctx.stroke()
    # cursor: white body with a red keyline so it cuts cleanly through the letter
    pointer_path(ctx, 610, 560, 400)
    ctx.set_source_rgb(*(RED_LO if tile else WHITE))
    ctx.set_line_width(46)
    ctx.stroke_preserve()
    ctx.set_source_rgb(*ink)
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


def wide_logo(text_rgb, accent_rgb=RED, height=120):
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
    c.set_source_rgb(*accent_rgb)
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
    wide_logo(INK).save(out("flutter/assets/logo.png"))
    wide_logo(INK).save(out("flutter/assets/logo_light.png"))
    wide_logo(WHITE, RED_ON_DARK).save(out("flutter/assets/logo_dark.png"))
    # preview sheet
    sheet = Image.new("RGBA", (1300, 460), (238, 242, 247, 255))
    sheet.alpha_composite(mark_png(300), (30, 30))
    sheet.alpha_composite(mark_png(128), (360, 30))
    sheet.alpha_composite(mark_png(48), (360, 190))
    sheet.alpha_composite(mark_png(32), (430, 190))
    light = Image.new("RGBA", (620, 150), (255, 255, 255, 255))
    light.alpha_composite(wide_logo(INK), (10, 10))
    dark = Image.new("RGBA", (620, 150), (24, 25, 30, 255))
    dark.alpha_composite(wide_logo(WHITE, RED_ON_DARK), (10, 10))
    sheet.alpha_composite(light, (650, 30))
    sheet.alpha_composite(dark, (650, 200))
    sheet.save(out("docs/brand-preview.png"))
    print("icons written")


if __name__ == "__main__":
    sys.exit(main())
