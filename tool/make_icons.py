"""Builds SureSeat's launcher icon, splash and in-app logo.

    python tool/make_icons.py branding/logo_master.png branding

Needs Python 3 with Pillow and numpy. Then copy branding/logo_in_app.png to
assets/logo.png and run `dart run flutter_launcher_icons` and
`dart run flutter_native_splash:create` (configs at the repo root).

The master is the full lockup (emblem, wordmark, slogan, pin) on near-black.
At icon size only the round car emblem reads, so everything is cut from it.

Usage: python make_icons.py <logo.png> <out_dir>
Writes into out_dir:
  icon_legacy_1024.png     full-bleed square icon (legacy launcher, Play 512)
  icon_foreground_1024.png adaptive foreground, emblem in the 66/108 safe zone
  icon_monochrome_1024.png themed icon (Android 13+): white silhouette
  splash_1152.png          Android 12+ splash image (emblem within 768 px)
  splash_logo_512.png      pre-Android 12 splash image
  logo_in_app.png          compressed in-app logo (< 100 KB)
  preview.png              the above composed for review
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

src, out = Path(sys.argv[1]), Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)

im = Image.open(src).convert('RGB')
a = np.asarray(im).astype(np.int32)
BG = (2, 6, 16)  # the logo's background, measured in its corners
BG_HEX = '#%02X%02X%02X' % BG

# The emblem: everything that differs from the background above the gap
# between it and the wordmark (empty rows 789-795).
dist = np.sqrt(((a - np.array(BG)) ** 2).sum(axis=2))
mask = dist > 40
mask[785:, :] = False
ys, xs = np.where(mask)
x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
side = int(max(x1 - x0, y1 - y0) * 1.04)
box = (int(cx - side / 2), int(cy - side / 2), int(cx + side / 2), int(cy + side / 2))
print('emblem bbox', (x0, y0, x1, y1), 'crop', box)
emblem = im.crop(box)

# Alpha: how far a pixel is from the background (soft edges kept).
e = np.asarray(emblem).astype(np.int32)
ed = np.sqrt(((e - np.array(BG)) ** 2).sum(axis=2))
alpha = np.clip((ed - 12) * 255 / 60, 0, 255).astype(np.uint8)
alpha[box[1] + np.arange(e.shape[0]) >= 785, :] = 0  # nothing of the wordmark
emblem_rgba = emblem.convert('RGBA')
emblem_rgba.putalpha(Image.fromarray(alpha))


def place(canvas_size, emblem_size, background=None, image=emblem_rgba):
    canvas = Image.new('RGBA', (canvas_size, canvas_size), background or (0, 0, 0, 0))
    e = image.resize((emblem_size, emblem_size), Image.LANCZOS)
    off = (canvas_size - emblem_size) // 2
    canvas.alpha_composite(e, (off, off))
    return canvas


# Legacy icon: full bleed; the launcher may cut it to a circle (~70% kept).
legacy = place(1024, 860, BG + (255,))
legacy.convert('RGB').save(out / 'icon_legacy_1024.png', optimize=True)

# Adaptive foreground: 108 dp canvas, 66 dp safe circle → 61% of the side.
fg = place(1024, 640)
fg.save(out / 'icon_foreground_1024.png', optimize=True)

# Monochrome: the same silhouette, white, alpha only matters.
mono_src = Image.new('RGBA', emblem_rgba.size, (255, 255, 255, 0))
mono_src.putalpha(Image.fromarray(alpha))
mono = place(1024, 640, image=mono_src)
mono.save(out / 'icon_monochrome_1024.png', optimize=True)

# Android 12+ splash: 1152 canvas, icon inside the 768 circle.
place(1152, 700).save(out / 'splash_1152.png', optimize=True)
place(512, 512).save(out / 'splash_logo_512.png', optimize=True)

# In-app logo: the emblem on its background, 256 colours, < 100 KB.
logo = place(512, 480, BG + (255,)).convert('RGB')
logo.quantize(colors=256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG) \
    .save(out / 'logo_in_app.png', optimize=True)
print('logo_in_app.png', (out / 'logo_in_app.png').stat().st_size // 1024, 'KB')


# Preview for review: legacy, circle and squircle masks, themed, splash.
def masked(img, shape):
    m = Image.new('L', img.size, 0)
    d = ImageDraw.Draw(m)
    if shape == 'circle':
        d.ellipse((0, 0, img.size[0] - 1, img.size[1] - 1), fill=255)
    else:
        d.rounded_rectangle((0, 0, img.size[0] - 1, img.size[1] - 1), radius=img.size[0] // 4, fill=255)
    r = Image.new('RGBA', img.size, (0, 0, 0, 0))
    r.paste(img, (0, 0), m)
    return r


T = 220
adaptive = Image.new('RGBA', (1024, 1024), BG + (255,))
adaptive.alpha_composite(fg)
# Launchers show the middle 72/108 of the adaptive layers.
inner = adaptive.crop((171, 171, 853, 853)).resize((T, T), Image.LANCZOS)
themed_bg = Image.new('RGBA', (1024, 1024), (212, 227, 255, 255))
tint = Image.new('RGBA', (1024, 1024), (30, 60, 120, 255))
themed_bg.paste(tint, (0, 0), mono.split()[3])
themed = themed_bg.crop((171, 171, 853, 853)).resize((T, T), Image.LANCZOS)
tiles = [
    legacy.resize((T, T), Image.LANCZOS),
    masked(inner, 'circle'),
    masked(inner, 'squircle'),
    masked(themed, 'circle'),
]
sheet = Image.new('RGBA', (T * 5 + 60, T + 20), (238, 240, 245, 255))
for i, t in enumerate(tiles):
    sheet.alpha_composite(t, (10 + i * (T + 10), 10))
splash = Image.new('RGBA', (T, T), BG + (255,))
splash.alpha_composite(place(1152, 700).resize((T, T), Image.LANCZOS))
sheet.alpha_composite(splash, (10 + 4 * (T + 10), 10))
sheet.convert('RGB').save(out / 'preview.png')
print('background', BG_HEX)
