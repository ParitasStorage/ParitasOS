#!/usr/bin/env python3
"""Makes the project's logos and pictures, for all its repositories.

    python brand/make.py --font Manrope.ttf --browser CHROMIUM [--installer DIR]

Every picture is drawn here, so a change is made once. The words are written
as outlines: nobody needs the font (Manrope, under the Open Font License) to
see them. A Chromium-based browser draws the PNG files. Needs the Python
packages fonttools, uharfbuzz and pillow. The runtime's files go to
runtime/, the installer's to --installer (a clone of Paritas-Installer).
"""

import argparse
import io
import subprocess
import tempfile
from pathlib import Path

import uharfbuzz as hb
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from PIL import Image

NAVY, PALE, AMBER = "#1f3a5f", "#dbe7f5", "#f2b84b"
DEEP = "#101d33"
SVG = '<svg xmlns="http://www.w3.org/2000/svg"'
ROOT = Path(__file__).resolve().parent.parent

BARS = (
    f'<rect x="7" y="7" width="{{top}}" height="4" rx="1.5" fill="{PALE}"/>'
    f'<rect x="7" y="14" width="18" height="4" rx="1.5" fill="{PALE}"/>'
    f'<rect x="7" y="21" width="18" height="4" rx="1.5" fill="{AMBER}"/>'
)
MARK = f'<rect width="32" height="32" rx="7" fill="{NAVY}"/>' + BARS.format(top=18)
# The installer's: a ribbon with a download arrow in the corner, which is
# rounded as the mark's is.
INSTALLER = (
    f'<rect width="32" height="32" rx="7" fill="{NAVY}"/>'
    f'<path fill="{AMBER}" d="M20 0H25A7 7 0 0 1 32 7V9L26 12.6L20 9Z"/>'
    f'<path fill="{NAVY}" d="M25 2.5H27V6H29.3L26 9.4L22.7 6H25Z"/>' + BARS.format(top=11)
)
# The same for 32 pixels and fewer: a larger ribbon, an arrow without its
# shaft, and thicker bars.
SMALL = (
    f'<rect width="32" height="32" rx="7" fill="{NAVY}"/>'
    f'<path fill="{AMBER}" d="M16 0H25A7 7 0 0 1 32 7V11L24 16L16 11Z"/>'
    f'<path fill="{NAVY}" d="M19 4H29L24 11Z"/>'
    f'<rect x="4" y="8" width="10" height="4" rx="1" fill="{PALE}"/>'
    f'<rect x="4" y="16" width="16" height="4" rx="1" fill="{PALE}"/>'
    f'<rect x="4" y="24" width="24" height="4" rx="1" fill="{AMBER}"/>'
)


class Words:
    """Writes words as outlines."""

    def __init__(self, path):
        self.path, self.fonts = path, {}

    def font(self, weight):
        if weight not in self.fonts:
            f = instantiateVariableFont(TTFont(self.path), {"wght": weight})
            data = io.BytesIO()
            f.save(data)
            self.fonts[weight] = (f, hb.Font(hb.Face(data.getvalue())))
        return self.fonts[weight]

    def __call__(self, text, x, y, size, weight, colour, track=0.0):
        """`text` from `x` on the baseline `y`: the path, and where it ends."""
        font, shaper = self.font(weight)
        scale = size / font["head"].unitsPerEm
        buf = hb.Buffer()
        buf.add_str(text)
        buf.guess_segment_properties()
        hb.shape(shaper, buf, {"kern": True})
        glyphs = font.getGlyphSet()
        pen = SVGPathPen(glyphs, ntos=lambda n: f"{n:.2f}".rstrip("0").rstrip("."))
        for info, pos in zip(buf.glyph_infos, buf.glyph_positions):
            at = (scale, 0, 0, -scale, x + pos.x_offset * scale, y - pos.y_offset * scale)
            glyphs[font.getGlyphName(info.codepoint)].draw(TransformPen(pen, at))
            x += pos.x_advance * scale + track * size
        return f'<path fill="{colour}" d="{pen.getCommands()}"/>', x


def icon(body):
    return f'{SVG} viewBox="0 0 32 32">{body}</svg>\n'


def lockup(words, body, name, dark):
    """The mark with the name beside it, for the top of a page."""
    ink, soft = ("#f2f6fb", "#a9bdd6") if dark else (NAVY, "#4d6a8f")
    first, _, rest = name.partition(" ")
    drawn, x = words(first, 88, 47, 46, 800, ink, -0.02)
    if rest:
        more, x = words(rest, x + 12, 47, 46, 400, soft, -0.02)
        drawn += more
    width = round(x + 2)
    return (
        f'{SVG} width="{width}" height="64" viewBox="0 0 {width} 64" role="img" aria-label="{name}">'
        f'<title>{name}</title><g transform="scale(2)">{body}</g>{drawn}</svg>\n'
    )


def card(words, body, name, lines):
    """What is shown where a link to the repository is shared: 1280 by 640."""
    first, _, rest = name.partition(" ")
    drawn, x = words(first, 452, 306, 98, 800, "#f2f6fb", -0.02)
    if rest:
        drawn += words(rest, x + 24, 306, 98, 400, "#a9bdd6", -0.02)[0]
    for i, line in enumerate(lines):
        drawn += words(line, 455, 380 + i * 50, 34, 500, PALE)[0]
    return (
        f'{SVG} width="1280" height="640" viewBox="0 0 1280 640"><defs>'
        f'<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop stop-color="{NAVY}"/>'
        f'<stop offset="1" stop-color="{DEEP}"/></linearGradient></defs>'
        '<rect width="1280" height="640" fill="url(#g)"/>'
        # The mark's own ground, a little lighter than what is behind it.
        f'<g transform="translate(120 188) scale(8.25)">{body.replace(NAVY, "#2c5080", 1)}</g>'
        f'{drawn}<rect y="628" width="1280" height="12" fill="{AMBER}"/></svg>\n'
    )


def avatar():
    """The organization's picture: GitHub rounds its corners itself."""
    return (
        f'{SVG} viewBox="0 0 32 32"><rect width="32" height="32" fill="{NAVY}"/>'
        f'{BARS.format(top=18)}</svg>\n'
    )


def png(browser, svg, width, height):
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as d:
        page, out = Path(d, "p.html"), Path(d, "p.png")
        page.write_text(
            "<style>body{margin:0}svg{display:block;width:100vw;height:100vh}</style>" + svg,
            encoding="utf-8",
        )
        # A window has a least size: the picture is drawn large, and cut.
        w, h = max(width, 600), max(height, 600)
        page.write_text(
            page.read_text(encoding="utf-8")
            .replace("100vw", f"{width}px")
            .replace("100vh", f"{height}px"),
            encoding="utf-8",
        )
        subprocess.run(
            [browser, "--headless", "--disable-gpu", f"--user-data-dir={d}/profile",
             "--hide-scrollbars", "--default-background-color=00000000",
             f"--window-size={w},{h}", f"--screenshot={out}", page.as_uri()],
            check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        return Image.open(io.BytesIO(out.read_bytes())).convert("RGBA").crop((0, 0, width, height))


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--font", required=True)
    p.add_argument("--browser", required=True)
    p.add_argument("--installer", type=Path)
    a = p.parse_args()
    words = Words(a.font)

    def write(path, text):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline="\n")

    def logos(folder, body, name, lines):
        for dark in (False, True):
            write(folder / f"logo-{'dark' if dark else 'light'}.svg", lockup(words, body, name, dark))
        picture = png(a.browser, card(words, body, name, lines), 1280, 640)
        picture.convert("RGB").save(folder / "social.png", optimize=True)

    brand = ROOT / "brand"
    write(brand / "mark.svg", icon(MARK))
    png(a.browser, avatar(), 512, 512).convert("RGB").save(brand / "avatar.png", optimize=True)
    logos(brand, MARK, "Paritas OS", ["The free, open source operating", "system for your NAS"])
    logos(ROOT / "runtime/docs/brand", MARK, "Paritas",
          ["The parity engine, server and web", "interface of Paritas OS"])
    if a.installer:
        logos(a.installer / "docs/brand", INSTALLER, "Paritas Installer",
              ["Makes the USB drive your server", "starts from"])
        assets = a.installer / "assets"
        write(assets / "icon.svg", icon(INSTALLER))
        write(assets / "icon-small.svg", icon(SMALL))
        large = png(a.browser, icon(INSTALLER), 1024, 1024)
        small = png(a.browser, icon(SMALL), 1024, 1024)
        large.save(assets / "icon.png", optimize=True)

        def at(size):
            return (small if size <= 32 else large).resize((size, size), Image.BOX)

        at(64).save(assets / "icon-64.png", optimize=True)
        at(32).save(assets / "icon-32.png", optimize=True)
        sizes = [16, 24, 32, 48, 64, 128, 256]
        at(256).save(assets / "icon.ico", sizes=[(s, s) for s in sizes],
                     append_images=[at(s) for s in sizes[:-1]])


if __name__ == "__main__":
    main()
