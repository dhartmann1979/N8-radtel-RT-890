#!/usr/bin/env python3
"""N8-RT-890 Grafiken: erzeugt ui/n8_bitmaps.h (Firmware) und PNGs (Doku, CPS) aus icons.txt (Material Symbols)
und dem N8-Mondsichel-Logo. Aufruf: python3 tools/n8assets/gen.py"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
N8_BLUE = (90, 200, 250)      # #5ac8fa wie beim N8-GD-88
NIGHT = (10, 14, 22)          # #0a0e16
WHITE = (255, 255, 255)


ICON_FONT = os.path.join(HERE, "material-symbols-rounded-n8.ttf")
ICON_PX = 20       # Kachel-Icons: 20 x 20 Pixel
ICON_FILL = 18     # größte Seite des Motivs


def load_icons():
    """[(name, codepoint)] aus icons.txt"""
    icons = []
    for line in open(os.path.join(HERE, "icons.txt"), encoding="utf-8"):
        if line.startswith("#") or not line.strip():
            continue
        name, _glyph, cp = line.split()
        icons.append((name, int(cp[2:], 16)))
    return icons


def render_icon(cp, px, fill):
    """Glyph mit 4-fachem Oversampling rendern, mittig auf px x px setzen; Graustufen 0..255."""
    f = ImageFont.truetype(ICON_FONT, 96)
    im = Image.new("L", (160, 160), 0)
    ImageDraw.Draw(im).text((20, 10), chr(cp), font=f, fill=255)
    im = im.crop(im.getbbox())
    s = fill * 4 / max(im.size)
    im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
    c = Image.new("L", (px * 4, px * 4), 0)
    c.paste(im, ((px * 4 - im.width) // 2, (px * 4 - im.height) // 2))
    return c.resize((px, px), Image.BOX)


def c_icon2(name, im):
    """2 Bit je Pixel (0 = Hintergrund .. 3 = Vordergrund), Zeilen von oben, 4 Pixel je Byte, MSB zuerst."""
    vals = [round(im.getpixel((x, y)) / 255 * 3) for y in range(im.height) for x in range(im.width)]
    data = []
    for i in range(0, len(vals), 4):
        b = 0
        for k, v in enumerate(vals[i:i + 4]):
            b |= v << (6 - 2 * k)
        data.append(b)
    body = ", ".join("0x%02X" % v for v in data)
    return "static const uint8_t %s[%d] = { %s };" % (name, len(data), body)


def text_bitmap(text, height):
    """1-bit bitmap of bold text, cropped, exactly `height` rows."""
    f = ImageFont.truetype(BOLD, int(height * 1.38))
    im = Image.new("L", (height * 4, height * 2), 0)
    ImageDraw.Draw(im).text((2, 0), text, font=f, fill=255)
    im = im.crop(im.getbbox())
    im = im.resize((max(1, round(im.width * height / im.height)), height), Image.LANCZOS)
    return [[1 if im.getpixel((x, y)) > 110 else 0 for x in range(im.width)] for y in range(im.height)]


def c_bitmap(name, rows):
    """Rows top-down, each row packed MSB-first into bytes."""
    w = len(rows[0])
    bpr = (w + 7) // 8
    data = []
    for r in rows:
        for b in range(bpr):
            v = 0
            for k in range(8):
                x = b * 8 + k
                if x < w and r[x]:
                    v |= 0x80 >> k
            data.append(v)
    body = ", ".join("0x%02X" % v for v in data)
    return "static const uint8_t %s[%d] = { %s };\n" % (name, len(data), body), w, len(rows)


def crescent(size):
    """Crescent like the N8 logo: big disc minus a shifted disc, opening to the upper right."""
    S = size * 8
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    d.ellipse([0, 0, S - 1, S - 1], fill=255)
    d.ellipse([S * 0.30, -S * 0.12, S * 1.12, S * 0.72], fill=0)
    return im.resize((size, size), Image.LANCZOS)


def logo_png(height, path, bg=None):
    """Mondsichel + Sterne + N8 as PNG (for docs, CPS, icons)."""
    k = height / 128
    W = int(400 * k)
    im = Image.new("RGBA", (W, height), bg + (255,) if bg else (0, 0, 0, 0))
    m = crescent(int(124 * k))
    blue = Image.new("RGBA", m.size, N8_BLUE + (255,))
    im.paste(blue, (0, int(2 * k)), m)
    d = ImageDraw.Draw(im)
    for cx, cy, r in ((122, 22, 11), (102, 66, 8), (152, 60, 9)):
        cx, cy, r = cx * k, cy * k, r * k
        d.polygon([(cx, cy - r), (cx + r * .3, cy - r * .3), (cx + r, cy), (cx + r * .3, cy + r * .3),
                   (cx, cy + r), (cx - r * .3, cy + r * .3), (cx - r, cy), (cx - r * .3, cy - r * .3)], fill=N8_BLUE)
    f = ImageFont.truetype(BOLD, int(150 * k))
    d.text((int(176 * k), height // 2 + int(6 * k)), "N8", font=f, fill=WHITE, anchor="lm")
    im.save(path)
    return im


def main():
    icons = load_icons()
    out = ["/* Generiert von tools/n8assets/gen.py – nicht von Hand ändern. */",
           "#ifndef UI_N8_BITMAPS_H", "#define UI_N8_BITMAPS_H", "", "#include <stdint.h>", ""]
    for n, cp in icons:
        out.append(c_icon2("N8_ICON_" + n.upper(), render_icon(cp, ICON_PX, ICON_FILL)))
    out.append("#define N8_ICON_PX %d" % ICON_PX)
    for n, h in (("BIG", 30), ("SMALL", 10)):
        rows = text_bitmap("N8", h)
        src, w, hh = c_bitmap("N8_TEXT_" + n, rows)
        out.append(src.rstrip())
        out.append("#define N8_TEXT_%s_W %d\n#define N8_TEXT_%s_H %d" % (n, w, n, hh))
    out += ["", "#endif", ""]
    open(os.path.join(ROOT, "ui", "n8_bitmaps.h"), "w").write("\n".join(out))

    # PNGs of the icons (docs + CPS)
    os.makedirs(os.path.join(ROOT, "assets", "icons"), exist_ok=True)
    for n, cp in icons:
        a = render_icon(cp, 64, 58)
        im = Image.new("RGBA", (64, 64), N8_BLUE + (0,))
        im.putalpha(a)
        im.save(os.path.join(ROOT, "assets", "icons", "menu-%s.png" % n))
    brand = os.path.join(ROOT, "assets", "brand")
    os.makedirs(brand, exist_ok=True)
    for f in os.listdir(brand):
        os.remove(os.path.join(brand, f))
    logo_png(128, os.path.join(brand, "n8-logo.png"))
    logo_png(512, os.path.join(brand, "n8-logo-512.png"))

    # App/site icon: rounded night square, blue border, logo inside
    def app_icon(S):
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.rounded_rectangle([S * .03, S * .03, S * .97, S * .97], radius=S * .17, fill=NIGHT,
                            outline=N8_BLUE, width=max(1, int(S * .028)))
        lg = logo_png(512, "/tmp/_lg.png")
        lw = int(S * .80)
        lg = lg.resize((lw, int(lw * lg.height / lg.width)), Image.LANCZOS)
        im.paste(lg, ((S - lw) // 2, (S - lg.height) // 2), lg)
        return im
    big = app_icon(1024)
    for s in (16, 24, 32, 48, 64, 96, 128, 180, 192, 256, 512, 1024):
        big.resize((s, s), Image.LANCZOS).save(os.path.join(brand, "icon-%d.png" % s))
    big.resize((180, 180), Image.LANCZOS).save(os.path.join(brand, "apple-touch-icon.png"))
    big.resize((256, 256), Image.LANCZOS).save(os.path.join(brand, "favicon.ico"),
                                               sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    open(os.path.join(brand, "site.webmanifest"), "w").write(
        '{\n  "name": "N8-radtel-RT-890",\n  "short_name": "N8 RT-890",\n'
        '  "icons": [\n    {"src": "icon-192.png", "sizes": "192x192", "type": "image/png"},\n'
        '    {"src": "icon-512.png", "sizes": "512x512", "type": "image/png"}\n  ],\n'
        '  "theme_color": "#5ac8fa",\n  "background_color": "#0a0e16",\n  "display": "standalone"\n}\n')

    # Banner
    W, H = 1280, 320
    ban = Image.new("RGB", (W, H), NIGHT)
    d = ImageDraw.Draw(ban)
    d.rectangle([0, H - 10, W, H], fill=N8_BLUE)
    lg = logo_png(160, "/tmp/_lg2.png")
    ban.paste(lg, (60, 60), lg)
    d.text((650, 110), "radtel RT-890", font=ImageFont.truetype(BOLD, 70), fill=WHITE, anchor="lm")
    d.text((652, 185), "Firmware · CPS · Flasher im N8-Design", font=ImageFont.truetype(BOLD, 28),
           fill=N8_BLUE, anchor="lm")
    d.text((652, 235), "Die N8schicht", font=ImageFont.truetype(BOLD, 28), fill=(170, 185, 205), anchor="lm")
    ban.save(os.path.join(brand, "banner.png"))
    print("ok:", ", ".join(n for n, _ in icons))


if __name__ == "__main__":
    main()
