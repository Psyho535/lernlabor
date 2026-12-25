"""Setzt die 36 Bilder je Objekt zu Bögen (6 x 6) zusammen, die die App beim Scrollen abspielt:
ZIEL/name.webp mit 440-px-Bildern für die Köpfe, ZIEL/mini/name.webp mit jedem zweiten Bild in 176 px für Listen.
Aufruf: python3 tools/3d/bogen.py QUELLE ZIEL name ...   (braucht Pillow und numpy)"""
import os, sys
import numpy as np
from PIL import Image


def sauber(im):
    """Rauschen in fast durchsichtigen und fast deckenden Rändern glätten: macht die Datei viermal kleiner"""
    a = np.asarray(im).astype(np.int32).copy()
    d = np.clip((a[..., 3] - 10) * 255 // 235, 0, 255)
    a[..., 3] = np.where(d > 248, 255, np.where(d < 6, 0, d))
    a[a[..., 3] == 0] = (255, 255, 255, 0)
    return Image.fromarray(a.astype(np.uint8))


src, dst, *names = sys.argv[1:]
SPALTEN, N = 6, 36
for ordner, kachel, q, schritt in (("", 440, 58, 1), ("mini", 176, 62, 2)):
    os.makedirs(os.path.join(dst, ordner), exist_ok=True)
    for n in names:
        b = Image.new("RGBA", (kachel * SPALTEN, kachel * (N // schritt // SPALTEN)), (255, 255, 255, 0))
        for i in range(N // schritt):
            im = Image.open(os.path.join(src, "%s_%02d.png" % (n, round(i * (N - 1) / (N // schritt - 1))))).convert("RGBA").resize((kachel, kachel), Image.LANCZOS)
            b.paste(sauber(im), ((i % SPALTEN) * kachel, (i // SPALTEN) * kachel))
        ziel = os.path.join(dst, ordner, n + ".webp")
        b.save(ziel, "WEBP", quality=q, alpha_quality=60, method=6)
        print(ordner or "gross", n, os.path.getsize(ziel) // 1024, "KB")
