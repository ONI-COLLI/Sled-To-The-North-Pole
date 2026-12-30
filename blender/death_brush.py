# Рваный мазок сцены смерти: руки (яркость из death_hands.py) той же краской, что экран загрузки, круг с рваным краем, искра и следы когтей.
import numpy as np
from PIL import Image, ImageDraw
import load_sheet as ls
RAMP = [(0, (15, 20, 33)), (.12, (34, 43, 66)), (.27, (62, 80, 118)), (.42, (84, 106, 152)), (.58, (120, 137, 176)), (.78, (166, 178, 208)), (1, (226, 232, 246))]
def box(a, r):
    a = np.pad(a, ((r + 1, r), (r + 1, r)), "edge").cumsum(0).cumsum(1); k = 2 * r + 1; return (a[k:, k:] - a[:-k, k:] - a[k:, :-k] + a[:-k, :-k]) / k / k
def kuwahara(v, r):
    """плоские пятна краски вместо гладкого перехода"""
    h = r // 2; m = box(v, h); s = box(v * v, h) - m * m; best = np.full(v.shape, 9., "f4"); out = v.copy()
    for dy in (-h, h):
        for dx in (-h, h): q = np.roll(s, (dy, dx), (0, 1)); k = q < best; best = np.where(k, q, best); out = np.where(k, np.roll(m, (dy, dx), (0, 1)), out)
    return out
def hand(p, n=512, seed=0):
    a = np.asarray(Image.open(p).convert("RGBA")).astype("f4") / 255; h = a.shape[0]; v = (a[..., :3] @ np.array((.3, .59, .11), "f4")) ** .66 * 1.3
    y, x = np.mgrid[0:h, 0:h]; dx, dy = [ls.field(h, h, 46, seed + i) * 7 + ls.field(h, h, 15, seed + i + 2) * 4 for i in (0, 1)]       # мазки ведут границу света
    v = v[np.clip(y + dy, 0, h - 1).astype(int), np.clip(x + dx, 0, h - 1).astype(int)] * (1 + .2 * ls.field(h, h, 58, 7) + .1 * ls.field(h, h, 21, 8)) + .035 * (1 + ls.field(h, h, 40, 9))
    for r in (8, 6): v = kuwahara(v.astype("f8"), r)
    v = v.clip(0, 1); c = np.stack([np.interp(v, [q for q, _ in RAMP], [k[i] / 255 for _, k in RAMP]) for i in range(3)], 2).astype("f4")
    y, x = y / (h - 1.), x / (h - 1.); f = np.clip((1 - np.hypot(x - .42, y - .45) / .62) * 5, 0, 1)
    im = Image.fromarray((np.concatenate([c, a[..., 3:] ], 2) * 255).astype("u1"), "RGBA"); im.save(p + ".b.png"); b = ls.ragged(p + ".b.png", seed, 4.2); b[..., 3] *= f; b[..., :3] *= (b[..., 3:] > 0); b[..., :3] *= f[..., None]
    return ls.small(b, n, n)
def iris(n=1024, r=.37):
    """темнота с рваной дырой посередине; край листа сплошной"""
    y, x = np.mgrid[0:n, 0:n] - n / 2 + .5; d = np.hypot(x, y) + ls.field(n, n, 120, 1) * 16 + ls.field(n, n, 34, 2) * 13 + ls.field(n, n, 11, 3) * 8 + ls.field(n, n, 5, 4) * 4
    a = np.zeros((n, n, 4), "u1"); a[..., :3] = (9, 12, 20); a[..., 3] = (np.clip((d - n * r) / 2.5 + .5, 0, 1) * 255).astype("u1"); return Image.fromarray(a, "RGBA")
def extra(kind, n=340):
    z = 1360; m = Image.new("L", (z, z)); d = ImageDraw.Draw(m); c = z / 2
    if kind == "star": k = 95; d.polygon([(c, 60), (c + k, c - k), (z - 60, c), (c + k, c + k), (c, z - 60), (c - k, c + k), (60, c), (c - k, c - k)], fill=255)
    if kind == "claw":
        for j in range(3): x = 640 + j * 260; y = 60 + j * 70; d.polygon([(x, y), (x - 262, y + 560), (x - 560, y + 1110), (x - 345, y + 560)], fill=255)
    if kind == "eyes":
        for s in (-1, 1): x = c + s * 330; d.polygon([(x - s * 230, c + 90), (x + s * 40, c - 130), (x + s * 250, c - 60), (x + s * 20, c + 110)], fill=255)
    a = np.zeros((z, z, 4), "u1") + 255; a[..., 3] = np.asarray(m); p = __import__("tempfile").mktemp(".png"); Image.fromarray(a, "RGBA").save(p); return ls.small(ls.ragged(p, 5, 9.), n, n)
