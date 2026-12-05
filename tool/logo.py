"""SureSeat's icons from the original logo, unchanged (Adam, 2026-11-25):
branding/icon_legacy_1024.png (the approved icon). Nothing is redrawn.

    python tool/logo.py review    build/review/logo-original.png (the review sheet)
    python tool/logo.py build     branding/ files, notification icons, assets/logo.png
                                  (approved by Adam 2026-11-25), then:
        dart run flutter_launcher_icons
        dart run flutter_native_splash:create

- Play store icon: the original as it is, 512 x 512.
- Launcher (adaptive icon, Android 8+): the whole original, scaled down so
  everything in it fits the 66 dp safe circle of the 108 dp canvas, on the
  original's own dark background (#020610): no launcher mask cuts anything.
- Themed icon (Android 13+) and notification icon: one colour, so they use
  the "S" cut out of the original (its pixels, made one colour).

Needs Pillow and numpy.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ORIGINAL = Path("branding/icon_legacy_1024.png")
BG = (2, 6, 16)              # the original's background, #020610
SAFE = 66 / 108              # adaptive icon safe circle (diameter / canvas)
VISIBLE = 72 / 108           # what launchers show of the canvas
NAVY = (13, 43, 85)
MUTED = (91, 102, 118)
FONT = "assets/fonts/IBMPlexSansArabic-SemiBold.ttf"


def original():
    return Image.open(ORIGINAL).convert("RGB")


def content_radius(im):
    """How far from the centre the logo's drawing reaches (px)."""
    a = np.asarray(im).astype(np.int32)
    ink = np.sqrt(((a - np.array(BG)) ** 2).sum(axis=2)) > 24
    ys, xs = np.nonzero(ink)
    c = (im.width - 1) / 2
    return float(np.sqrt((xs - c) ** 2 + (ys - c) ** 2).max())


def foreground(size=1024, margin=0.97):
    """The adaptive foreground: the original scaled so its drawing ends
    inside the safe circle (with 3 % to spare), centred, on its own
    background colour (the same as the adaptive background, so no edge)."""
    im = original()
    r = content_radius(im)
    target = size * SAFE / 2 * margin
    side = round(im.width * target / r)
    canvas = Image.new("RGB", (size, size), BG)
    small = im.resize((side, side), Image.LANCZOS)
    canvas.paste(small, ((size - side) // 2, (size - side) // 2))
    return canvas, side / im.width


def s_alpha():
    """The original's "S" (blue on the car's white grille) as an alpha mask:
    how blue each pixel is, so white and the dark background drop out and
    the anti-aliased edges stay soft. Cropped to the S with a margin."""
    a = np.asarray(original()).astype(np.float32)
    box = (330, 620, 506, 754)  # around the S (measured: x 340-496, y 631-743)
    sub = a[box[1]:box[3], box[0]:box[2]]
    blueness = sub[..., 2] - sub[..., 0]
    alpha = np.clip((blueness - 40) / (130 - 40), 0, 1)
    return Image.fromarray((alpha * 255).astype(np.uint8), "L")


def s_mono(size, fill=(255, 255, 255), fit=0.58):
    """The S in one colour, centred on a transparent square of `size`; its
    bounding box's diagonal is `fit` of the size (0.58 keeps it inside the
    safe circle). Edges sharpened a little after the upscale."""
    alpha = s_alpha()
    diag = (alpha.width ** 2 + alpha.height ** 2) ** 0.5
    k = size * fit / diag
    w, h = round(alpha.width * k), round(alpha.height * k)
    big = np.asarray(alpha.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255
    big = np.clip((big - 0.5) * 1.6 + 0.5, 0, 1)  # crisper edge, same shape
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ink = Image.new("RGBA", (w, h), fill + (255,))
    out.paste(ink, ((size - w) // 2, (size - h) // 2),
              Image.fromarray((big * 255).astype(np.uint8), "L"))
    return out


# ── Previews ─────────────────────────────────────────────────────────────────

def masked(im, shape, radius=0.3):
    s = im.width
    m = Image.new("L", (s * 4, s * 4), 0)
    d = ImageDraw.Draw(m)
    if shape == "circle":
        d.ellipse([0, 0, s * 4 - 1, s * 4 - 1], fill=255)
    else:
        d.rounded_rectangle([0, 0, s * 4 - 1, s * 4 - 1],
                            radius=radius * s * 4, fill=255)
    out = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    out.paste(im.convert("RGBA"), (0, 0), m.resize((s, s), Image.LANCZOS))
    return out


def launcher(px, shape="circle"):
    """The launcher icon as a phone draws it: the middle 72/108 of the
    adaptive canvas, cut to the launcher's shape, at px pixels."""
    fg, _ = foreground(1024)
    v = round(1024 * VISIBLE)
    o = (1024 - v) // 2
    return masked(fg.crop((o, o, o + v, o + v)).resize((px, px), Image.LANCZOS),
                  shape, 0.3)


def themed(px, ink, disc):
    layer = s_mono(1024, fit=0.58 * 1.0)
    v = round(1024 * VISIBLE)
    o = (1024 - v) // 2
    layer = layer.crop((o, o, o + v, o + v)).resize((px, px), Image.LANCZOS)
    base = Image.new("RGBA", (px, px), disc + (255,))
    base.paste(Image.new("RGBA", (px, px), ink + (255,)), (0, 0),
               layer.getchannel("A"))
    return masked(base, "circle")


def glyph(px):
    """Notification icon: white S on transparent, 24 dp box (2 dp padding)."""
    return s_mono(px, fit=0.92)


def font(px):
    return ImageFont.truetype(FONT, px)


def review(out=Path("build/review/logo-original.png")):
    LIGHT, DARK = (236, 240, 245), (24, 26, 31)
    cols = [300, 330, 330, 250, 250, 300]
    heads = ["Play store icon (512)", "Launcher, light wallpaper",
             "Launcher, dark wallpaper", "Themed icon (Android 13+)",
             "Notification (24 dp)", "Safe-zone check"]
    left, top, row = 40, 180, 330
    W, H = left + sum(cols) + 30, top + row + 60
    sheet = Image.new("RGB", (W, H), (246, 248, 251))
    d = ImageDraw.Draw(sheet)
    d.text((32, 24), "SureSeat icon: the original logo, unchanged", font=font(34),
           fill=NAVY)
    _, scale = foreground()
    d.text((32, 72), "Store icon = branding/icon_legacy_1024.png as it is. Launcher ="
           f" the whole original at {scale:.0%} inside the 66 dp safe circle, on its"
           " own background #020610.", font=font(18), fill=MUTED)
    d.text((32, 98), "Themed and notification icons = the S cut out of the original,"
           " in one colour.", font=font(18), fill=MUTED)
    x = left
    for i, h in enumerate(heads):
        d.text((x + 10, top - 34), h, font=font(18), fill=MUTED)
        x += cols[i]
    y, x = top, left
    # Store icon as Play shows it (rounded corners), at half size.
    store = masked(original().resize((512, 512), Image.LANCZOS), "rounded", 0.2)
    store = store.resize((256, 256), Image.LANCZOS)
    sheet.paste(store, (x + 10, y + 10), store)
    x += cols[0]
    for bgc in (LIGHT, DARK):
        d.rounded_rectangle([x + 6, y, x + cols[1] - 18, y + 280], radius=18,
                            fill=bgc)
        big = launcher(150)
        sheet.paste(big, (x + 22, y + 18), big)
        for s, (xx, yy) in ((72, (x + 200, y + 22)), (48, (x + 212, y + 120)),
                            (32, (x + 220, y + 196))):
            ic = launcher(s)
            sheet.paste(ic, (xx, yy), ic)
        for s, xx in ((48, x + 40), (32, x + 112)):
            ic = launcher(s, "rounded")
            sheet.paste(ic, (xx, y + 206 + (48 - s) // 2), ic)
        x += cols[1]
    d.rounded_rectangle([x + 6, y, x + cols[3] - 18, y + 280], radius=18,
                        fill=(250, 250, 252))
    for s, (xx, yy), ink, disc in (
            (112, (x + 22, y + 20), (32, 52, 92), (214, 227, 255)),
            (112, (x + 22, y + 148), (214, 227, 255), (32, 52, 92)),
            (48, (x + 160, y + 52), (32, 52, 92), (214, 227, 255)),
            (48, (x + 160, y + 180), (214, 227, 255), (32, 52, 92))):
        t = themed(s, ink, disc)
        sheet.paste(t, (xx, yy), t)
    x += cols[3]
    d.rounded_rectangle([x + 6, y, x + cols[4] - 18, y + 280], radius=18,
                        fill=DARK)
    g = glyph(72)
    sheet.paste(g, (x + 30, y + 40), g)
    g = glyph(24)
    sheet.paste(g, (x + 140, y + 64), g)
    d.rectangle([x + 20, y + 190, x + cols[4] - 32, y + 230], fill=NAVY)
    sheet.paste(g, (x + 30, y + 198), g)
    d.text((x + 62, y + 198), "SureSeat · 12:30", font=font(16),
           fill=(220, 228, 240))
    x += cols[4]
    # The adaptive canvas with the visible square and the 66 dp safe circle.
    fg, _ = foreground(1024)
    chk = fg.resize((260, 260), Image.LANCZOS).convert("RGB")
    cd = ImageDraw.Draw(chk)
    v = 260 * VISIBLE
    o = (260 - v) / 2
    cd.rectangle([o, o, o + v, o + v], outline=(120, 130, 150), width=1)
    r = 260 * SAFE / 2
    cd.ellipse([130 - r, 130 - r, 130 + r, 130 + r], outline=(46, 196, 164),
               width=2)
    sheet.paste(chk, (x + 10, y + 10))
    d.text((x + 10, y + 278), "teal: 66 dp safe circle · grey: 72 dp visible",
           font=font(14), fill=MUTED)
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out, optimize=True)
    print(out, sheet.size, f"launcher scale {scale:.3f}")


def visible(im):
    """The middle 72/108 of an adaptive canvas: what a launcher shows."""
    v = round(im.width * VISIBLE)
    o = (im.width - v) // 2
    return im.crop((o, o, o + v, o + v))


NOTIFICATION = {"mdpi": 24, "hdpi": 36, "xhdpi": 48, "xxhdpi": 72,
                "xxxhdpi": 96}


def build():
    out = Path("branding")
    # Launcher: the adaptive foreground (background #020610 in the yaml);
    # legacy launchers and iOS use the original itself (image_path).
    fg, scale = foreground(1024)
    fg.save(out / "icon_foreground_1024.png", optimize=True)
    s_mono(1024).save(out / "icon_monochrome_1024.png", optimize=True)
    # Splash, Android 12+: the icon shown in a circle of 768 of 1152 px on
    # #020610 (icon_background_color): the original fitted in that circle.
    splash = Image.new("RGB", (1152, 1152), BG)
    im = original()
    side = round(im.width * (768 / 2 * 0.97) / content_radius(im))
    splash.paste(im.resize((side, side), Image.LANCZOS),
                 ((1152 - side) // 2, (1152 - side) // 2))
    splash.save(out / "splash_1152.png", optimize=True)
    # Splash before Android 12 and the in-app logo (Login, in a circle):
    # the launcher's view of the icon, round, on transparent.
    round_icon = masked(visible(fg).resize((512, 512), Image.LANCZOS), "circle")
    round_icon.save(out / "splash_logo_512.png", optimize=True)
    round_icon.convert("RGBA").quantize(256, method=Image.FASTOCTREE).save(
        Path("assets/logo.png"), optimize=True)
    # Notification small icon: white S on transparent, 24 dp.
    res = Path("android/app/src/main/res")
    for density, px in NOTIFICATION.items():
        d = res / f"drawable-{density}"
        d.mkdir(parents=True, exist_ok=True)
        glyph(px).save(d / "ic_stat_sureseat.png", optimize=True)
    # The Play store icon: the original as it is, 512, 32-bit PNG.
    up = Path("build/store")
    up.mkdir(parents=True, exist_ok=True)
    original().convert("RGBA").resize((512, 512), Image.LANCZOS).save(
        up / "store-icon-512.png", optimize=True)
    print(f"launcher scale {scale:.3f}; wrote branding/, assets/logo.png,"
          " ic_stat_sureseat (5 densities), build/store/store-icon-512.png")


if __name__ == "__main__":
    if sys.argv[1:2] == ["review"]:
        review()
    elif sys.argv[1:2] == ["build"]:
        build()
    else:
        sys.exit(__doc__)
