"""Текстура дороги конфетной долины: печенье, глазурь по краям, посыпка. Стыкуется вдоль дороги. python blender/road_candy.py out.png"""
import sys, numpy as np
from PIL import Image
S = 1024; W, L = 60.0, 48.0; R = np.random.default_rng(12)          # ширина полотна и длина плитки в studs
X, Z = np.meshgrid((np.arange(S) + .5) / S * W - W / 2, (np.arange(S) + .5) / S * L); C = lambda *c: np.array(c, float) / 255
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def noise(cx, cz, seed):                                               # решётка cx на cz клеток, вдоль дороги повторяется
    g = np.random.default_rng(seed).random((cz, cx + 1)); u = (X / W + .5) * cx; v = Z / L * cz; i = np.clip(u.astype(int), 0, cx - 1); j = v.astype(int) % cz; a, b = sm(0, 1, u - i), sm(0, 1, v - np.floor(v)); k = (j + 1) % cz
    return (g[j, i] * (1 - a) + g[j, i + 1] * a) * (1 - b) + (g[k, i] * (1 - a) + g[k, i + 1] * a) * b
img = np.ones((S, S, 3)) * C(233, 178, 124)
def over(c, a): img[:] = img * (1 - a[..., None]) + c * a[..., None]
over(C(214, 150, 98), sm(.45, .8, noise(9, 7, 1) * .6 + noise(26, 21, 2) * .4) * .55); over(C(250, 208, 158), sm(.5, .85, noise(13, 10, 3) * .6 + noise(40, 32, 4) * .4) * .5)
for x0 in (-13.5, -6.5, 6.5, 13.5):                                    # накатанные колеи
    d = np.abs(X - x0 - .5 * np.sin(Z / L * 2 * np.pi + x0)); over(C(190, 122, 76), sm(1.7, .5, d) * .42)
def capsule(x, z, ln, ang, r):
    dz = (Z - z + L / 2) % L - L / 2; dx = X - x; c, s = np.cos(ang), np.sin(ang); t = np.clip(dx * c + dz * s, -ln, ln); return np.hypot(dx - t * c, dz - t * s) - r
for _ in range(170):                                                   # крошки
    x, z = R.uniform(-25, 25), R.uniform(0, L); r = R.uniform(.12, .3); over(C(168, 104, 62), sm(.08, -.08, capsule(x, z, 0, 0, r)) * .6)
def icing(d, col, lt):                                                 # d < 0 внутри глазури
    over(C(140, 78, 84), sm(1.0, 0, d) * (d > 0) * .5); over(col, sm(.09, -.09, d)); over(lt, sm(-.15, -.4, d) * sm(-.95, -.55, d) * .7); return d
wave = 24.6 + 1.5 * np.abs(np.sin(np.pi * Z / 6)) ** .7 + .7 * np.sin(2 * np.pi * Z / L * 3)
edge = icing(wave - np.abs(X), C(255, 138, 188), C(255, 208, 228))
for z in (12, 36): icing(capsule(0, z, 5.4, np.pi / 2, .85) + .12 * np.sin(Z / L * 2 * np.pi * 9), C(255, 246, 238), C(255, 255, 255))
COL = [C(255, 86, 110), C(255, 214, 84), C(96, 208, 232), C(140, 226, 150), C(178, 126, 240), C(255, 250, 244)]
def sprinkle(x, z):
    d = capsule(x, z, .55, R.uniform(0, np.pi), .24); c = COL[R.integers(6)]; over(C(130, 74, 80), sm(.35, 0, d) * .4); over(c, sm(.06, -.06, d)); over(C(255, 255, 255), sm(.0, -.1, d + .13) * .4)
pts = []
def place(n, f, gap):
    k = 0
    while n and k < 4000:
        k += 1; x, z = f(), R.uniform(0, L)
        if abs(x) < 2.2 or any(np.hypot(x - a, min(abs(z - b), L - abs(z - b))) < gap for a, b in pts): continue
        pts.append((x, z)); sprinkle(x, z); n -= 1
place(44, lambda: R.choice((-1, 1)) * R.uniform(26.6, 29.4), 1.7); place(52, lambda: R.uniform(-23, 23), 4)
Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(sys.argv[1], optimize=True)
