# Бесшовные текстуры для моделей (цвет + карта нормалей OpenGL, 1024x1024).
# Запуск: blender --background --python textures.py -- <папка вывода>
# Шум строится через FFT, поэтому каждая текстура тайлится без шва.
import bpy, sys, os
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else "Models/Textures")
os.makedirs(OUT, exist_ok=True)
N = 1024
X, Y = np.meshgrid(np.arange(N) / N, np.arange(N) / N)   # X — вдоль U (столбцы), Y — вдоль V (строки)

def fnoise(seed, beta=2.0, ax=1.0, ay=1.0, kmin=1.0):
    """периодический фрактальный шум 0..1; ax > 1 — вытянут вдоль U, ay > 1 — вдоль V"""
    r = np.random.default_rng(seed)
    F = np.fft.fft2(r.standard_normal((N, N)))
    k = np.fft.fftfreq(N) * N
    KX, KY = np.meshgrid(k, k)
    K = np.sqrt((KX * ax) ** 2 + (KY * ay) ** 2)
    filt = np.where(K < kmin, 0.0, 1.0 / np.maximum(K, 1e-6) ** (beta / 2))
    o = np.real(np.fft.ifft2(F * filt))
    return (o - o.min()) / (o.max() - o.min())

def ramp(t, stops):
    t = np.clip(t, 0, 1)
    pos = [p for p, _ in stops]
    return np.stack([np.interp(t, pos, [c[i] / 255 for _, c in stops]) for i in range(3)], -1)

def wrapd(a, b):
    d = np.abs(a - b)
    return np.minimum(d, 1 - d)

def normal_from(h, strength):
    # мягкий рельеф: перепад высоты 0..1 = ~1/40 размера текстуры
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * N / 2 / 40
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * N / 2 / 40
    n = np.stack([-dx * strength, -dy * strength, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5

def save(name, rgb, data=False):
    img = bpy.data.images.new(name, N, N, alpha=False)
    if data:
        img.colorspace_settings.name = 'Non-Color'
    rgba = np.concatenate([np.clip(rgb, 0, 1), np.ones((N, N, 1))], -1).astype(np.float32)
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = os.path.join(OUT, name + ".png")
    img.file_format = 'PNG'
    img.save()

def tex(name, rgb, h, strength):
    save(name + "_Color", rgb)
    save(name + "_Normal", normal_from(h, strength), data=True)

# ---------------------------------------------------------------- бревно: волокна вдоль U, сучки
def wood_log():
    g = fnoise(11, 2.4, ax=14, ay=1, kmin=2)
    fine = fnoise(12, 1.4, ax=8, ay=1, kmin=4)
    # годичные линии вдоль U с изгибами
    lines = (np.sin(2 * np.pi * (Y * 22 + g * 5)) * 0.5 + 0.5) ** 3
    h = 0.55 * lines + 0.45 * fine
    rr = np.random.default_rng(13)
    knot = np.zeros((N, N))
    for _ in range(5):
        cx, cy = rr.random(2)
        d = np.sqrt((wrapd(X, cx) * 1.0) ** 2 + (wrapd(Y, cy) * 2.2) ** 2)
        knot = np.maximum(knot, np.clip(1 - d / 0.035, 0, 1))
    t = 0.3 + 0.35 * g + 0.15 * fine - 0.3 * lines - 0.35 * knot
    rgb = ramp(t, [(0, (78, 46, 26)), (0.45, (128, 82, 48)), (0.75, (160, 108, 66)), (1, (186, 132, 84))])
    tex("T_WoodLog", rgb, h - knot * 0.6, 1.2)

# ---------------------------------------------------------------- доски: 4 ряда вдоль U, стыки вразбежку
def planks(name, dark, light, seed):
    rows = 4
    row = np.floor(Y * rows).astype(int)
    vy = Y * rows - row
    rr = np.random.default_rng(seed)
    offs = rr.random(rows)
    ux = (X + offs[row]) % 1.0
    plank_id = row * 10 + np.floor(ux * 2).astype(int)
    tint = rr.random(rows * 10 + 2)[plank_id] * 0.25
    g = fnoise(seed + 1, 2.2, ax=12, ay=1, kmin=2)
    fine = fnoise(seed + 2, 1.3, ax=6, ay=1, kmin=4)
    grain = (np.sin(2 * np.pi * (Y * 48 + g * 4 + plank_id * 0.37)) * 0.5 + 0.5) ** 3
    gap = np.clip(1 - np.minimum(vy, 1 - vy) / 0.018, 0, 1)
    endgap = np.clip(1 - np.minimum((ux * 2) % 1, 1 - (ux * 2) % 1) / 0.006, 0, 1)
    gaps = np.maximum(gap, endgap)
    t = 0.6 - 0.35 * grain - tint + 0.25 * fine
    rgb = ramp(t, [(0, dark), (1, light)]) * (1 - 0.7 * gaps[..., None])
    h = 0.3 * grain + 0.2 * fine - gaps * 0.9 - (vy - 0.5) ** 2 * 0.3
    tex(name, rgb, h, 1.5)

# ---------------------------------------------------------------- черепица
def shingles():
    rows, cols = 8, 8
    row = np.floor(Y * rows).astype(int)
    v = Y * rows - row
    u = (X * cols + 0.5 * (row % 2)) % cols
    cid = np.floor(u).astype(int)
    fu = u - cid
    edge = 0.22 * (1 - (2 * fu - 1) ** 2)       # скруглённый нижний край
    inside = v > (0.22 - edge)
    rr = np.random.default_rng(31)
    tint = rr.random((rows, cols))[row, cid] * 0.3
    fine = fnoise(32, 1.6, kmin=3)
    t = 0.45 + 0.35 * v - tint + 0.2 * fine
    rgb = ramp(t, [(0, (110, 24, 24)), (0.6, (176, 40, 38)), (1, (214, 70, 60))])
    shade = np.where(inside, 1.0, 0.45)
    rgb *= shade[..., None]
    h = np.where(inside, v * 0.8, 0.0) + 0.1 * fine
    tex("T_Shingles", rgb, h, 2.0)

# ---------------------------------------------------------------- снег
def snow():
    a = fnoise(41, 2.6, kmin=1)
    b = fnoise(42, 1.6, kmin=6)
    t = 0.6 * a + 0.4 * b
    rgb = ramp(t, [(0, (218, 230, 246)), (0.5, (240, 246, 255)), (1, (255, 255, 255))])
    sp = np.random.default_rng(43).random((N, N)) > 0.9985
    rgb[sp] = 1.0
    tex("T_Snow", rgb, a * 0.8 + b * 0.2, 0.35)

# ---------------------------------------------------------------- камень (периодический Вороной)
def stone():
    rr = np.random.default_rng(51)
    pts = rr.random((26, 2))
    f1 = np.full((N, N), 9.0); f2 = np.full((N, N), 9.0); idx = np.zeros((N, N), int)
    for i, (px, py) in enumerate(pts):
        d = np.sqrt(wrapd(X, px) ** 2 + wrapd(Y, py) ** 2)
        closer = d < f1
        f2 = np.where(closer, f1, np.minimum(f2, d))
        idx = np.where(closer, i, idx)
        f1 = np.where(closer, d, f1)
    border = f2 - f1
    mortar = np.clip(1 - border / 0.012, 0, 1)
    tint = rr.random(len(pts))[idx] * 0.35
    fine = fnoise(52, 1.8, kmin=3)
    t = 0.35 + 0.45 * fine - tint * 0.6 + np.clip(border * 4, 0, 0.25)
    rgb = ramp(t, [(0, (82, 86, 98)), (0.5, (124, 128, 140)), (1, (168, 172, 182))])
    rgb = rgb * (1 - 0.65 * mortar[..., None])
    h = np.clip(border * 6, 0, 1) * 0.8 + 0.2 * fine - mortar * 0.5
    tex("T_Stone", rgb, h, 2.5)

# ---------------------------------------------------------------- хвоя
def needles():
    # штрихи-иголки в двух диагональных направлениях
    s1 = fnoise(61, 0.6, ax=1, ay=14, kmin=20)
    s2 = fnoise(62, 0.6, ax=14, ay=1, kmin=20)
    s1 = np.clip((s1 - 0.55) * 5, 0, 1); s2 = np.clip((s2 - 0.55) * 5, 0, 1)
    big = fnoise(63, 2.6, kmin=1)
    t = 0.2 + 0.4 * big + 0.45 * np.maximum(s1, s2)
    rgb = ramp(t, [(0, (14, 62, 40)), (0.5, (28, 104, 66)), (1, (66, 150, 92))])
    tex("T_Needles", rgb, np.maximum(s1, s2), 1.0)

# ---------------------------------------------------------------- табло (тёмная доска)
def board():
    a = fnoise(71, 2.4, kmin=1)
    b = fnoise(72, 1.2, kmin=10)
    rgb = ramp(0.6 * a + 0.4 * b, [(0, (26, 36, 48)), (1, (46, 60, 76))])
    tex("T_Board", rgb, b * 0.3, 0.4)

# ---------------------------------------------------------------- верёвка
def rope():
    tw = np.sin((X * 24 + Y * 6) * 2 * np.pi) * 0.5 + 0.5
    fine = fnoise(81, 1.2, ax=1, ay=4, kmin=10)
    t = 0.65 * tw + 0.35 * fine
    rgb = ramp(t, [(0, (70, 56, 40)), (1, (150, 124, 90))])
    tex("T_Rope", rgb, tw, 1.5)

# ---------------------------------------------------------------- ткань палатки (плетение)
def canvas():
    k = 96
    wu = np.sin(2 * np.pi * X * k) * 0.5 + 0.5
    wv = np.sin(2 * np.pi * Y * k) * 0.5 + 0.5
    cell = (np.floor(X * k) + np.floor(Y * k)) % 2
    weave = np.where(cell > 0, wu, wv)
    big = fnoise(91, 2.6, kmin=1)
    t = 0.35 + 0.3 * weave + 0.35 * big
    rgb = ramp(t, [(0, (150, 100, 44)), (0.6, (206, 150, 70)), (1, (232, 186, 110))])
    tex("T_Canvas", rgb, weave * 0.5 + big * 0.5, 0.8)

# ---------------------------------------------------------------- ржавый металл
def rust():
    a = fnoise(101, 2.4, kmin=1)
    b = fnoise(102, 1.4, kmin=6)
    pits = np.clip((fnoise(103, 1.0, kmin=30) - 0.62) * 6, 0, 1)
    t = 0.55 * a + 0.45 * b - 0.4 * pits
    rgb = ramp(t, [(0, (62, 32, 20)), (0.4, (122, 58, 30)), (0.7, (168, 86, 40)), (1, (196, 120, 62))])
    tex("T_Rust", rgb, b * 0.6 - pits * 0.6 + a * 0.2, 1.2)

# ---------------------------------------------------------------- краска грузовика с пятнами ржавчины
def truck_paint():
    a = fnoise(111, 2.6, kmin=1)
    b = fnoise(112, 1.5, kmin=5)
    rmask = np.clip((0.7 * a + 0.3 * b - 0.66) * 9, 0, 1)
    edge = np.clip(1 - np.abs(0.7 * a + 0.3 * b - 0.64) / 0.03, 0, 1)
    paint = ramp(0.5 + 0.3 * (b - 0.5), [(0, (30, 70, 116)), (1, (58, 110, 160))])
    rst = ramp(b, [(0, (90, 44, 24)), (1, (170, 90, 44))])
    rgb = paint * (1 - rmask[..., None]) + rst * rmask[..., None]
    rgb *= (1 - 0.35 * edge)[..., None]
    tex("T_TruckPaint", rgb, -rmask * 0.4 + b * 0.15, 1.0)

# ---------------------------------------------------------------- подарочная бумага: красная со снежинками
def gift_paper():
    rgb = ramp(0.5 + 0.2 * (fnoise(121, 2.6, kmin=1) - 0.5), [(0, (176, 24, 34)), (1, (222, 52, 56))])
    h = np.zeros((N, N))
    k = 6
    for oy in (0.0, 0.5):
        cx = (X * k + oy) % 1 - 0.5
        cy = (Y * k + oy * 2) % 1 - 0.5
        r = np.sqrt(cx ** 2 + cy ** 2)
        a = np.arctan2(cy, cx)
        arms = np.clip(1 - np.abs(np.sin(a * 3)) * r * 9, 0, 1) * (r < 0.28)
        dot = (r < 0.05).astype(float)
        flake = np.clip(arms + dot, 0, 1)
        h = np.maximum(h, flake)
    rgb = rgb * (1 - h[..., None]) + np.array([1.0, 0.97, 0.92]) * h[..., None]
    tex("T_GiftPaper", rgb, h * 0.3, 0.5)

# ---------------------------------------------------------------- скала (гранит с прожилками)
def rock():
    a = fnoise(131, 2.2, kmin=1)
    b = fnoise(132, 1.3, kmin=8)
    vein = np.clip(1 - np.abs(fnoise(133, 2.0, ax=3.0, kmin=2) - 0.5) / 0.02, 0, 1)
    speck = np.clip((fnoise(134, 0.6, kmin=60) - 0.7) * 5, 0, 1)
    t = 0.6 * a + 0.4 * b - 0.25 * vein + 0.2 * speck
    rgb = ramp(t, [(0, (78, 82, 92)), (0.45, (118, 122, 132)), (0.8, (152, 156, 164)), (1, (182, 184, 190))])
    tex("T_Rock", rgb, 0.7 * b + 0.3 * a - 0.4 * vein, 1.0)

# ---------------------------------------------------------------- лёд: голубой, с трещинами и пузырьками
def ice():
    a = fnoise(141, 2.4, kmin=1)
    crack = np.clip(1 - np.abs(fnoise(142, 2.2, kmin=2) - 0.5) / 0.012, 0, 1)
    crack2 = np.clip(1 - np.abs(fnoise(143, 1.9, kmin=4) - 0.5) / 0.008, 0, 1) * 0.7
    bub = np.clip((fnoise(144, 0.5, kmin=70) - 0.74) * 6, 0, 1)
    c = np.maximum(crack, crack2)
    rgb = ramp(a, [(0, (110, 170, 214)), (0.6, (160, 210, 238)), (1, (205, 236, 250))])
    rgb = rgb * (1 - c[..., None] * 0.5) + np.array([1.0, 1.0, 1.0]) * (c * 0.5 + bub * 0.4)[..., None]
    tex("T_Ice", np.clip(rgb, 0, 1), a * 0.3 - c * 0.5, 0.7)

# ---------------------------------------------------------------- мех: короткие пряди вдоль V
def fur(name, c0, c1, c2, seed):
    strands = fnoise(seed, 1.1, ay=8.0, kmin=20)
    clump = fnoise(seed + 1, 2.2, kmin=2)
    t = 0.55 * strands + 0.45 * clump
    rgb = ramp(t, [(0, c0), (0.55, c1), (1, c2)])
    tex(name, rgb, strands * 0.8 + clump * 0.2, 0.9)

# ---------------------------------------------------------------- северное сияние: занавес, снизу ярко-зелёный, вверху фиолетовый, на чёрном
def aurora():
    streak = fnoise(171, 1.4, ay=10.0, kmin=6)
    wave = fnoise(172, 2.4, ay=4.0, kmin=1)
    v = Y
    body = np.clip((v - 0.06) / 0.08, 0, 1) * np.clip(1 - (v - 0.15) / 0.8, 0, 1) ** 1.4
    inten = body * (0.35 + 0.65 * streak) * (0.6 + 0.4 * wave)
    edge = np.exp(-((v - 0.1) / 0.03) ** 2) * (0.6 + 0.4 * streak)
    green = np.array([0.25, 1.0, 0.55]); purple = np.array([0.6, 0.25, 0.95])
    mix = np.clip((v - 0.2) / 0.6, 0, 1)[..., None]
    rgb = (green * (1 - mix) + purple * mix) * inten[..., None] + np.array([0.7, 1.0, 0.8]) * edge[..., None] * 0.6
    save("T_Aurora_Color", np.clip(rgb, 0, 1))
    save("T_Aurora_Normal", np.ones((N, N, 3)) * np.array([0.5, 0.5, 1.0]), data=True)

rock()
ice()
aurora()
fur("T_FurGrey", (78, 82, 92), (124, 128, 138), (170, 172, 178), 151)
fur("T_FurDark", (34, 34, 42), (62, 62, 72), (96, 96, 104), 155)
fur("T_FurLight", (180, 178, 172), (220, 218, 212), (244, 242, 238), 159)
fur("T_FurBrown", (100, 64, 38), (150, 100, 62), (190, 140, 96), 163)
gift_paper()
rust(); truck_paint()
planks("T_PlanksYellow", (206, 150, 18), (255, 206, 64), 27)
canvas()
wood_log()
planks("T_PlanksDark", (62, 38, 22), (112, 74, 46), 21)
planks("T_PlanksLight", (168, 128, 84), (226, 192, 142), 25)
shingles(); snow(); stone(); needles(); board(); rope()
print("TEXTURES DONE", OUT)
