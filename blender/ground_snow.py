"""Рисованные картинки земли для Terrain: снег, скала, лёд, гарь, мёрзлый песок и его обрывы. Стыкуются во все стороны.
В Studio это MaterialVariant (Paint<Имя>), их ставит слот материала Terrain. python blender/ground_snow.py assets"""
import sys, os, numpy as np
from PIL import Image
S = 1024; out = sys.argv[1]; C = lambda *c: np.array(c, float) / 255; T = 2 * np.pi
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
U, V = np.meshgrid(*[((np.arange(S) + .5) / S).astype(np.float32)] * 2)
def noise(n, m, seed, u=U, v=V):
    g = np.random.default_rng(seed).random((m, n)).astype(np.float32); x, y = u * n, v * m; i, j = np.floor(x).astype(int), np.floor(y).astype(int); a, b = sm(0, 1, x - i), sm(0, 1, y - j); i0, i1, j0, j1 = i % n, (i + 1) % n, j % m, (j + 1) % m
    return (g[j0, i0] * (1 - a) + g[j0, i1] * a) * (1 - b) + (g[j1, i0] * (1 - a) + g[j1, i1] * a) * b
def fb(n, m, s): return (noise(n, m, s) + .5 * noise(n * 2, m * 2, s + 1) + .25 * noise(n * 4, m * 4, s + 2)) / 1.75
def cells(n, m, seed, w=.25):
    """клетки: расстояние до границы, случайное число, вектор от центра; повторяется по краям"""
    r = np.random.default_rng(seed); P = (r.random((m, n, 2)) * .8 + .1).astype(np.float32); H = r.random((m, n)).astype(np.float32); x, y = U * n + w * (noise(n, m, seed + 5) - .5) * 2, V * m + w * (noise(n, m, seed + 6) - .5) * 2; i, j = np.floor(x).astype(int), np.floor(y).astype(int); a = np.full(U.shape, 9.); b = a.copy(); h = a * 0; px = a * 0; py = a * 0
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1): q = P[(j + dy) % m, (i + dx) % n]; ex, ey = x - i - dx - q[..., 0], y - j - dy - q[..., 1]; d = np.hypot(ex, ey); k = d < a; b = np.where(k, a, np.minimum(b, d)); h = np.where(k, H[(j + dy) % m, (i + dx) % n], h); px = np.where(k, ex, px); py = np.where(k, ey, py); a = np.where(k, d, a)
    return (b - a) / 2, h, px, py
class Im:
    def __init__(s, c): s.a = (np.ones((S, S, 3)) * c).astype(np.float32)
    def over(s, c, a): s.a = s.a * (1 - a[..., None]) + c * a[..., None]
    def save(s, n): Image.fromarray((np.clip(s.a, 0, 1) * 255).astype(np.uint8)).save(os.path.join(out, n + ".png"), optimize=True)
def waves(n, amp, seed, k=2, m=3): return (V * n + amp * (noise(k, m, seed) + .4 * noise(k * 2, m * 2, seed + 1))) % 1      # волны поперёк картинки: 0 — гребень
def dots(m, n, seed, share, size, col, a):
    e, h, x, y = cells(n, n, seed, 0); m.over(col, sm(size, size * .6, np.hypot(x, y)) * (h > 1 - share) * a)

# ---- снег: мягкие надувы, голубая тень под гребнем, редкие блёстки
W, SH, SH2 = C(250, 253, 255), C(214, 230, 250), C(192, 214, 244)
m = Im(C(238, 246, 255)); f = fb(3, 3, 1); m.over(SH, sm(.5, .72, f) * .7); m.over(W, sm(.5, .3, f) * .7)
for n, s, k in ((5, 3, .9), (7, 7, .6), (11, 13, .4)):
    w = waves(n, 1.5, s); on = sm(.4, .66, .5 * noise(3, 5, s + 20) + .5 * noise(7, 4, s + 21)); m.over(W, sm(.16, .0, np.minimum(w, 1 - w)) * on * k); m.over(SH2, sm(.0, .06, w) * sm(.42, .1, w) * on * k * .62)
dots(m, 26, 11, .1, .07, C(255, 255, 255), 1.); dots(m, 17, 12, .1, .06, C(178, 206, 244), .6); m.save("ground_snow")

# ---- скала: крупные грани со светлой кромкой сверху, слои, иней на полочках
def cliff(name, base, lt, dk, edge, seed, bands, cap, capk):
    m = Im(base); e, h, x, y = cells(3, 4, seed, .4); hl = sm(.35, -.45, y + x * .35)
    m.over(lt, (h > .62) * .5); m.over(dk, (h < .3) * .42); m.over(lt, hl * .5); m.over(dk, sm(.05, .55, y + x * .35) * .5)
    b = (V * 4 + .55 * noise(3, 3, seed + 9)) % 1                                                                    # слои породы
    for i, c in enumerate(bands): m.over(c, sm(.0, .06, b - i / len(bands)) * sm(.06, .0, b - (i + .62) / len(bands)) * .38)
    e2, h2, x2, y2 = cells(7, 9, seed + 3, .35); m.over(lt, (h2 > .66) * .3); m.over(dk, (h2 < .25) * .3); m.over(lt, sm(.03, .06, e2) * sm(.14, .07, e2) * sm(.1, -.3, y2) * .45); m.over(dk, sm(.05, .01, e2) * .5)
    m.over(edge, sm(.03, .055, e) * sm(.12, .065, e) * sm(.2, -.3, y) * .7); m.over(dk * .8, sm(.04, .008, e) * .7)
    q = .7 * noise(4, 11, seed + 30) + .3 * noise(11, 26, seed + 31) + .1 * sm(.2, -.4, y); m.over(lt, sm(.66, .7, q) * .6 * capk); m.over(cap, sm(.7, .745, q) * capk)
    m.save(name)
cliff("ground_rock", C(126, 134, 158), C(164, 173, 196), C(84, 90, 118), C(206, 214, 232), 21, (C(146, 150, 170), C(110, 116, 146)), C(240, 247, 255), .92)
cliff("ground_sandstone", C(196, 158, 132), C(226, 194, 162), C(142, 104, 100), C(246, 222, 192), 51, (C(216, 176, 142), C(176, 132, 118), C(208, 186, 164)), C(240, 246, 255), .7)

# ---- лёд: сколы с синей глубиной, белые прожилки, наметённый снег
m = Im(C(150, 208, 242)); e, h, x, y = cells(4, 4, 31, .35); m.over(C(116, 184, 232), (h < .35) * .6); m.over(C(184, 228, 250), (h > .65) * .6); m.over(C(208, 240, 254), sm(.3, -.5, y + x * .5) * .5); m.over(C(92, 160, 220), sm(.1, .6, y + x * .5) * .4)
m.over(C(74, 140, 206), sm(.055, .015, e) * .7); m.over(C(240, 251, 255), sm(.05, .075, e) * sm(.13, .085, e) * .8)
e2, h2, _, _ = cells(9, 9, 35, .45); m.over(C(232, 248, 255), sm(.028, .006, e2) * sm(.4, .6, noise(4, 4, 37)) * .8); f = fb(4, 4, 38); m.over(C(210, 230, 250), sm(.56, .6, f) * .8); m.over(C(248, 252, 255), sm(.585, .64, f)); dots(m, 15, 39, .12, .08, C(236, 250, 255), .8); m.save("ground_glacier")

# ---- гарь: тёмная земля, пепел пятнами, угольки и камешки
m = Im(C(98, 82, 84)); f = fb(4, 4, 61); m.over(C(74, 60, 68), sm(.48, .3, f) * .8); m.over(C(150, 138, 142), sm(.54, .62, f) * .75); m.over(C(178, 168, 172), sm(.62, .7, f) * .7)
w = waves(6, 1.3, 63); m.over(C(120, 104, 106), sm(.14, 0, np.minimum(w, 1 - w)) * sm(.45, .65, noise(4, 4, 64)) * .5)
e, h, x, y = cells(12, 12, 66, .1); r = np.hypot(x, y * 1.2); p = (h > .74); m.over(C(52, 42, 52), sm(.3, .2, r) * p * .8); m.over(C(116, 104, 112), sm(.23, .19, r) * p); m.over(C(158, 146, 152), sm(.2, .05, np.hypot(x + .04, y + .07)) * p * .8); dots(m, 22, 68, .12, .12, C(44, 36, 46), .8); m.save("ground_burnt")

# ---- мёрзлый песок: рябь, трещины со льдом, ракушечная крошка
m = Im(C(214, 188, 160)); f = fb(3, 3, 71); m.over(C(190, 158, 136), sm(.5, .72, f) * .6); m.over(C(234, 214, 188), sm(.5, .3, f) * .7)
w = waves(8, 1.6, 73); on = sm(.35, .6, noise(3, 3, 75)); m.over(C(244, 228, 204), sm(.18, 0, np.minimum(w, 1 - w)) * on * .8); m.over(C(178, 146, 130), sm(0, .06, w) * sm(.4, .1, w) * on * .5)
e, h, x, y = cells(4, 4, 77, .4); on = sm(.5, .7, noise(5, 5, 79)); m.over(C(160, 126, 118), sm(.04, .01, e) * on * .5); m.over(C(214, 226, 232), sm(.014, .005, e) * on * .6); dots(m, 24, 81, .12, .12, C(250, 240, 222), .9); dots(m, 21, 82, .1, .1, C(150, 120, 112), .7); m.save("ground_sand")

# ---- снежная дорога: 60 studs поперёк, 48 вдоль; накатанный снег, следы полозьев, мягкие отвалы по краям
X = (U - .5) * 60; m = Im(C(212, 226, 246)); f = fb(5, 4, 91); m.over(C(192, 210, 238), sm(.5, .74, f) * .6); m.over(C(232, 241, 253), sm(.48, .28, f) * .7)
for x0, wd in ((-13, 1.1), (-7.5, 1.0), (7, 1.1), (12.5, 1.0), (1.5, .7), (-2.5, .7)):
    d = X - x0 - .6 * np.sin(T * V + x0) - .3 * np.sin(T * 2 * V + x0 * 2); a = np.abs(d); m.over(C(164, 188, 226), sm(wd, wd * .5, a) * .6); m.over(C(248, 252, 255), sm(.45, .1, np.abs(a - wd - .25)) * .7); m.over(C(142, 168, 212), sm(.3, .05, np.abs(d + wd * .75)) * .4)
w = (V * 14 + .5 * noise(6, 4, 95)) % 1; m.over(C(246, 251, 255), sm(.2, 0, np.minimum(w, 1 - w)) * sm(.5, .7, noise(8, 5, 96)) * .45)
for s, k in ((1, 0), (-1, 2)):
    ed = 24.2 + 1.2 * np.abs(np.sin(np.pi * V * 5 + k)) + .9 * np.sin(T * V * 2 + k); d = s * X - ed; m.over(C(166, 190, 228), sm(-1.8, -.1, d) * (d < 0) * .7); m.over(C(244, 249, 255), sm(-.1, .1, d)); m.over(C(208, 225, 248), sm(.6, 2.2, d) * .7)
dots(m, 24, 97, .1, .07, C(255, 255, 255), 1.); m.save("road_snow2")
