"""Schneidet gerenderte PNGs auf das Objekt zu, macht sie quadratisch (360 px) und speichert sie als WebP.
Aufruf: python3 zuschneiden.py QUELLE ZIEL name ..."""
import sys, os
from PIL import Image
src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)
names = sys.argv[3:]
sheet = Image.new("RGBA", (240 * 3, 240 * ((len(names) + 2) // 3)), (28, 28, 30, 255))
for i, n in enumerate(names):
    im = Image.open(f"{src}/{n}.png").convert("RGBA")
    bb = im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    c = im.crop(bb)
    w, h = c.size
    s = int(max(w, h) * 1.08)
    sq = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    sq.alpha_composite(c, ((s - w) // 2, (s - h) // 2))
    out = sq.resize((360, 360), Image.LANCZOS)
    out.save(f"{dst}/{n}.webp", "WEBP", quality=86, method=6)
    sheet.alpha_composite(out.resize((240, 240), Image.LANCZOS), ((i % 3) * 240, (i // 3) * 240))
    print(n, os.path.getsize(f"{dst}/{n}.webp"), "bytes")
