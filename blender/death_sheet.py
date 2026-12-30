# Листы сцены смерти для Roblox (не больше 1024). python blender/death_sheet.py <папка hands> <папка crumble и crack> <папка кадров load_paint.py> <куда>
import sys, glob, math, numpy as np
from PIL import Image, ImageDraw
import death_ink as K
H, F, L, O = sys.argv[1:5]
def sheet(name, ims, cols):
    w, h = ims[0].size; im = Image.new("RGBA", (w * cols, h * -(-len(ims) // cols)), (120, 145, 200, 0)); assert max(im.size) <= 1024
    for i, q in enumerate(ims): im.paste(q, (i % cols * w, i // cols * h))
    im.save(O + "/death_%s.png" % name); return im
def extra(kind):
    """звезда, следы когтей, пара глаз: рисуем вчетверо крупнее"""
    z = 340 * 4; m = Image.new("L", (z, z)); d = ImageDraw.Draw(m); c = z / 2
    if kind == "star": k = 70; d.polygon([(c, 40), (c + k, c - k), (z - 40, c), (c + k, c + k), (c, z - 40), (c - k, c + k), (40, c), (c - k, c - k)], fill=255)
    if kind == "claw":
        for j in range(3): x = 640 + j * 260; y = 60 + j * 70; d.polygon([(x, y), (x - 270, y + 560), (x - 560, y + 1110), (x - 340, y + 560)], fill=255)
    if kind == "eyes":
        for s in (-1, 1): x = c + s * 330; d.polygon([(x - s * 230, c + 90), (x + s * 40, c - 130), (x + s * 250, c - 60), (x + s * 20, c + 110)], fill=255)
    a = np.full((340, 340, 4), 255, "u1"); a[..., 3] = np.asarray(m.resize((340, 340), Image.LANCZOS)); return Image.fromarray(a, "RGBA")
W = sys.argv[5] if len(sys.argv) > 5 else "all"
if W in ("all", "hand"):
    h = [K.hand(H + "/hands_%02d.png" % i) for i in range(12)]
    for j in range(3): sheet("hand%d" % (j + 1), h[j * 4:j * 4 + 4], 2)
if W in ("all", "body"):
    q = sorted(glob.glob(F + "/crumble_*.png")); b = [K.body(q[0], g) for g in (.3, .55, .8, .95)] + [K.body(q[round(i * 19 / 15)]) for i in range(16)]   # 0-3 свет прибывает, 4-19 распад и снежинка
    for j in range(5): sheet("body%d" % (j + 1), b[j * 4:j * 4 + 4], 2)
if W in ("all", "rest"):
    q = sorted(glob.glob(F + "/crack_*.png")); sheet("crack", [K.body(q[j], 1 - .055 * i, 340) for i, j in enumerate((0, 1, 2, 3, 4, 6, 7, 9, 11))], 3)
    p = L + "/flake_00.png"; sheet("lit", [K.body(p, 1, 340, -.15 + 1.3 * i / 8) for i in range(9)], 3)
    sheet("ice", [K.body(p, 1.05, 384) for p in sorted(glob.glob(L + "/ice_*.png"))], 2)
    def sled(p):
        a = K.load(p, (1024, 340)); return K.ink(np.clip((K.lum(a) - .2) * 1.5, 0, 1), np.clip((a[..., 3] - .5) * 2 + .5, 0, 1), 8.)
    q = sorted(glob.glob(L + "/sled_*.png")); im = Image.new("RGBA", (1024, 1020), (255, 255, 255, 0)); im.paste(sled(q[0]), (0, 0)); s = sled(q[1]); s.alpha_composite(sled(q[2])); im.paste(s, (0, 340))
    for i, k in enumerate(("star", "claw", "eyes")): im.paste(extra(k), (i * 340, 680))
    im.save(O + "/death_sled.png")
