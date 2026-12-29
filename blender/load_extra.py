# Кольцо-снежинка (плоский мазок) и мягкое свечение для экрана загрузки. python blender/load_extra.py <куда>
import sys, math, numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, __file__.replace("\\", "/").rsplit("/", 1)[0])
import load_sheet as ls
out = sys.argv[1]; Z = 2048; im = Image.new("L", (Z, Z)); d = ImageDraw.Draw(im); C = Z / 2
def bar(a, b, w):
    (x0, y0), (x1, y1) = a, b; L = math.hypot(x1 - x0, y1 - y0); nx, ny = -(y1 - y0) / L * w / 2, (x1 - x0) / L * w / 2
    d.polygon([(x0 + nx, y0 + ny), (x1 + nx * .8, y1 + ny * .8), (x1 - nx * .8, y1 - ny * .8), (x0 - nx, y0 - ny)], fill=255)
P = lambda r, a: (C + r * math.cos(a), C + r * math.sin(a))
for k in range(6):
    a = k * math.pi / 3; b = a + math.pi / 3; bar(P(950, a - .01), P(950, b + .01), 74); bar(P(930, a), P(560, a), 66)
    for r, l in ((800, 210), (680, 130)):
        for s in (-1, 1): q = P(r, a); bar(q, (q[0] - l * math.cos(a + s * .95), q[1] - l * math.sin(a + s * .95)), 52)
a = np.zeros((Z, Z, 4), "u1") + 255; a[..., 3] = np.asarray(im); Image.fromarray(a, "RGBA").save(out + "/_ring.png")
ls.small(ls.ragged(out + "/_ring.png", 5, 5.0), 1024, 1024).save(out + "/load_ring.png")
y, x = np.mgrid[0:512, 0:512]; r = np.hypot(x - 255.5, y - 255.5) / 255.5; k = np.clip(1 - r, 0, 1); k = k * k * (3 - 2 * k)
g = np.full((512, 512, 4), 255, "u1"); g[..., 3] = np.clip(k * 255 + np.random.default_rng(1).random((512, 512)) - .5, 0, 255).astype("u1") * (r < 1); Image.fromarray(g, "RGBA").save(out + "/load_glow.png")
