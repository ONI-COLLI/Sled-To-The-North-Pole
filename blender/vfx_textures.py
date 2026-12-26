# Картинки для частиц: клубы дыма, огонь, волна, трещины, иней, снежный ветер, воронка. python blender/vfx_textures.py имя…
import sys, numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage, spatial
OUT = 'assets/vfx/'

def noise(h, w, cell, seed, tile=False):
    # плавный шум: редкая сетка, растянутая сглаженно
    r = np.random.default_rng(seed); ny, nx = max(2, int(np.ceil(h / cell))) , max(2, int(np.ceil(w / cell)))
    g = r.random((ny + 1, nx + 1))
    if tile: g[-1] = g[0]; g[:, -1] = g[:, 0]
    y, x = np.linspace(0, ny, h, endpoint=False), np.linspace(0, nx, w, endpoint=False)
    i, j = y.astype(int), x.astype(int); fy, fx = y - i, x - j
    fy, fx = (fy * fy * (3 - 2 * fy))[:, None], (fx * fx * (3 - 2 * fx))[None]
    a, b, c, d = g[np.ix_(i, j)], g[np.ix_(i, j + 1)], g[np.ix_(i + 1, j)], g[np.ix_(i + 1, j + 1)]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy
def fbm(h, w, cell, seed, n=4, tile=False):
    s, a, t = 0, 1, 0
    for k in range(n): s = s + noise(h, w, max(2, cell / 2 ** k), seed + k * 31, tile) * a; t += a; a *= 0.5
    return s / t
def sm(x, a, b): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
def save(name, rgb, a):
    im = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)]); Image.fromarray((im * 255 + 0.5).astype('uint8'), 'RGBA').save(OUT + name + '.png'); print(name, im.shape)
def ramp(v, stops):
    xs = [s[0] for s in stops]; return np.dstack([np.interp(v, xs, [s[1][c] / 255 for s in stops]) for c in range(3)])

N = 256
Y, X = np.mgrid[0:N, 0:N] / N * 2 - 1
def blur(a, r): return ndimage.gaussian_filter(a, r)
def puff(t, seed, wild, soft):
    # клуб из шаров: растёт, расползается и рвётся. soft — насколько мягко сходятся шары
    r = np.random.default_rng(seed); S = np.zeros((N, N))
    x, y = X, Y
    for cell, k in ((90, 0.34), (38, 0.17), (17, 0.075)):
        x = x + (fbm(N, N, cell, seed + cell) - 0.5) * k * wild * (1 + 0.9 * t); y = y + (fbm(N, N, cell, seed + cell + 7) - 0.5) * k * wild * (1 + 0.9 * t)
    for k in range(34):
        a, d = r.random() * 6.283, r.random() ** 0.55 * 0.5; R = 0.2 + 0.2 * r.random(); g = 0.78 + 0.5 * t ** 0.6
        R *= 0.85 + 0.4 * t; q = 1 - ((x - np.cos(a) * d * g) ** 2 + (y - np.sin(a) * d * g) ** 2) / R ** 2
        S += np.exp(soft * np.sqrt(np.clip(q, 0, 1)) * R * 2.0) - 1
    return np.log1p(S) / soft
def light(H, k):
    gy, gx = np.gradient(H * N / 2 * k); n = 1 / np.sqrt(gx * gx + gy * gy + 1)
    return np.clip((gx * 0.45 + gy * 0.75) * n * 0.6 + n * 0.55, 0, 1) # свет слева сверху
def flip(fn, name):
    S = np.zeros((N * 4, N * 4, 4))
    for f in range(16): S[f // 4 * N:f // 4 * N + N, f % 4 * N:f % 4 * N + N] = fn(f / 15)
    save(name, S[..., :3], S[..., 3])
EDGE = sm(1 - np.hypot(X, Y), 0.0, 0.16)
def smoke(t):
    H = blur(puff(t, 11, 0.62, 9), 3 + 3 * t)
    L = 0.70 + 0.36 * sm(light(H, 0.62), 0.1, 0.85)
    holes = fbm(N, N, 58, 33, 5)
    a = sm(H, 0.04, 0.34 + 0.2 * t) * (1 - sm(t * 1.35 - 0.42, holes - 0.3, holes + 0.3))
    return np.dstack([L * 0.975, L * 0.985, L, blur(a, 1.2 + 2.5 * t) * EDGE])
WARM = [(0, (52, 34, 34)), (0.22, (112, 38, 22)), (0.42, (226, 74, 18)), (0.62, (255, 146, 30)), (0.8, (255, 216, 96)), (1, (255, 252, 226))]
COLD = [(0, (40, 34, 62)), (0.22, (74, 34, 128)), (0.42, (132, 54, 224)), (0.62, (186, 104, 255)), (0.8, (226, 184, 255)), (1, (252, 244, 255))]
def fire(stops):
    def f(t):
        H = blur(puff(t * 0.85, 26, 1.35, 10), 2.4); n = fbm(N, N, 42, 50, 5)
        body = sm(H, 0.05, 0.5)
        heat = (-0.10 + 0.66 * body + 0.95 * (n - 0.5) + 0.35 * (light(H, 0.6) - 0.5)) * 1.25 * (1.12 - 0.72 * t) + 0.22 * (1 - t) ** 3
        h2 = fbm(N, N, 46, 63, 5)
        a = sm(H, 0.05, 0.22) * (1 - sm(t * 1.3 - 0.32, h2 - 0.16, h2 + 0.16))
        return np.dstack([ramp(np.clip(heat, 0, 1), stops), blur(a, 1.0) * EDGE])
    return f
def wave():
    n = 512; y, x = np.mgrid[0:n, 0:n] / n * 2 - 1; r, a = np.hypot(x, y), np.arctan2(y, x)
    j = (np.interp((a / 6.2832 + 0.5) * 64, np.arange(65), np.r_[(q := np.random.default_rng(3).random(64)), q[0]]) - 0.5)
    R = 0.86 + 0.05 * j
    ring = np.exp(-((r - R) / 0.03) ** 2) + 0.42 * np.exp(-np.clip(R - r, 0, 9) / 0.2) * (r < R)
    streak = np.interp((a / 6.2832 + 0.5) * 180, np.arange(181), np.r_[(q := np.random.default_rng(4).random(180)), q[0]])
    save('wave', np.ones((n, n, 3)), ring * (0.55 + 0.45 * streak) * sm(1 - r, 0, 0.05))
def spark():
    n = 128; y, x = np.mgrid[0:n, 0:n] / n * 2 - 1
    w = 0.16 * sm(1 - abs(y), 0, 0.9) + 1e-3
    save('spark', np.ones((n, n, 3)), np.exp(-(x / w) ** 2) * sm(1 - abs(y), 0, 0.5) + 0.35 * np.exp(-(x * x * 14 + y * y * 5)))
def crack():
    # земля раскололась на куски: рёбра многоугольников, у середины шире, к краю тоньше и пропадают
    n = 1024; r = np.random.default_rng(12); y, x = np.mgrid[0:n, 0:n] / n * 2 - 1
    pts = [(0, 0)]
    for ring, (R, k) in enumerate(((0.2, 6), (0.4, 9), (0.66, 12), (0.98, 15), (1.3, 16))):
        for j in range(k): a = (j + r.uniform(-0.36, 0.36)) / k * 6.283 + ring * 0.5; q = R * r.uniform(0.84, 1.16); pts.append((np.cos(a) * q, np.sin(a) * q))
    pts = np.array(pts)
    wx, wy = (fbm(n, n, 46, 3, 4) - 0.5) * 0.045, (fbm(n, n, 46, 9, 4) - 0.5) * 0.045
    tree = spatial.cKDTree(pts); d, i = tree.query(np.dstack([x + wx, y + wy]).reshape(-1, 2), k=2)
    p, q = pts[i[:, 0]], pts[i[:, 1]]
    edge = ((d[:, 1] ** 2 - d[:, 0] ** 2) / (2 * np.linalg.norm(p - q, axis=1))).reshape(n, n) # расстояние до ребра
    R = np.hypot(x, y)
    # у каждого ребра своя длина жизни: часть трещин обрывается раньше
    key = (np.minimum(i[:, 0], i[:, 1]) * 131 + np.maximum(i[:, 0], i[:, 1])) % 997; live = np.random.default_rng(1).random(997)[key].reshape(n, n)
    w = 0.036 * np.clip(1 - R / (0.45 + 0.6 * live), 0, 1) ** 0.8 * (0.7 + 0.6 * fbm(n, n, 60, 21))
    c = (1 - sm(edge, w * 0.75, w + 0.004)) * (w > 0.002)
    tone = np.random.default_rng(2).random(len(pts))[i[:, 0]].reshape(n, n) # куски чуть разной яркости — будто наклонились
    lip = (1 - sm(edge, w, w * 2.2 + 0.008)) * (w > 0.002) - c
    fade = sm(1 - R, 0.02, 0.45)
    soot = (0.18 + 0.4 * tone) * (1 - sm(R, 0.25, 0.85))
    c = blur(c, 0.8); lip = np.clip(blur(lip, 1), 0, 1)
    col = 0.12 * c + (1 - c) * (0.34 + 0.58 * lip)
    save('crack', np.dstack([col * 0.94, col * 0.97, col * 1.08]), np.maximum(c * sm(1 - R, 0.02, 0.2), np.maximum(soot, lip * 0.8) * fade))
    v = c * sm(1 - R, 0.02, 0.2); g = blur(v, 9)
    save('veins', np.dstack([0.8 + 0.2 * v, 0.6 + 0.4 * v, 0.6 + 0.4 * v]), np.clip(v + g * 0.9, 0, 1))
def gust():
    # полосы летящего снега: вытянуты вдоль ветра, края мягкие
    h, w = 512, 512
    y, x = np.mgrid[0:h, 0:w] / h * 2 - 1
    yy = y + 0.10 * np.sin(x * 2.4 + 0.6)
    g = 0
    for k, (cy, cx) in enumerate(((90, 460), (40, 300), (18, 190))):
        r = np.random.default_rng(40 + k); g0 = r.random((int(h / cy) + 3, int(w / cx) + 3))
        im = np.array(Image.fromarray((g0 * 255).astype('uint8')).resize((w, h), Image.BICUBIC)) / 255.; g = g + im * (0.5 ** k)
    g = g / 1.75
    ii = np.clip(((yy + 1) / 2 * h).astype(int), 0, h - 1); g = g[ii, np.arange(w)[None].repeat(h, 0)]
    a = sm(g, 0.42, 0.86) * sm(1 - abs(x), 0, 0.5) * sm(1 - abs(y), 0, 0.42)
    save('gust', np.ones((h, w, 3)), blur(a, 2) * 0.95)
def flakes():
    n = 256; r = np.random.default_rng(6); y, x = np.mgrid[0:n, 0:n]; a = np.zeros((n, n))
    for _ in range(26):
        cx, cy, s = r.uniform(18, n - 18), r.uniform(18, n - 18), r.uniform(1.6, 5.2) ; d = np.hypot(x - cx, y - cy); a = np.maximum(a, (1 - sm(d, s * 0.55, s * 1.25)) * r.uniform(0.6, 1))
    save('flakes', np.ones((n, n, 3)), a)
def frost():
    # иней по краям экрана: иглы растут от рамки внутрь
    from PIL import ImageDraw
    w, h = 1024, 576; r = np.random.default_rng(5); im = Image.new('L', (w, h), 0); d = ImageDraw.Draw(im)
    def fern(x, y, a, L, wd, deep):
        st = 7; k = 0; T = L
        while L > 0:
            nx, ny = x + np.cos(a) * st, y + np.sin(a) * st; q = L / T
            d.line([(x, y), (nx, ny)], fill=int(120 + 135 * q), width=max(1, int(wd * q + 0.5)))
            if deep < 2 and k % 2 == 1:
                for s in (-1, 1): r.random() < 0.8 and fern(nx, ny, a + s * r.uniform(0.7, 1.15), L * r.uniform(0.25, 0.75) * (0.8 if deep == 0 else 0.5), wd * 0.6, deep + 1)
            x, y, a, L, k = nx, ny, a + r.uniform(-0.14, 0.14), L - st, k + 1
    for _ in range(84):
        s = r.integers(4); u = r.random(); c = 2 * abs(u - 0.5)
        L = r.uniform(30, 90) + 95 * c ** 3
        if s == 0: fern(u * w, 0, 1.57 + r.uniform(-0.5, 0.5), L, 3, 0)
        elif s == 1: fern(u * w, h, -1.57 + r.uniform(-0.5, 0.5), L, 3, 0)
        elif s == 2: fern(0, u * h, r.uniform(-0.5, 0.5), L * 1.15, 3, 0)
        else: fern(w, u * h, 3.14 + r.uniform(-0.5, 0.5), L * 1.15, 3, 0)
    y, x = np.mgrid[0:h, 0:w]; e = np.minimum(np.minimum(x, w - x) / 1.25, np.minimum(y, h - y)) + (fbm(h, w, 90, 2) - 0.5) * 60
    haze = (1 - sm(e, -10, 120))
    c = np.array(im) / 255.; b = np.array(im.filter(ImageFilter.GaussianBlur(3))) / 255.
    save('frost', np.dstack([0.84 + 0.16 * c, 0.93 + 0.07 * c, np.ones((h, w))]), np.clip(c * 0.8 * (1 - sm(e, 60, 190)) + b * 0.3 + haze * 0.75, 0, 1))
def glow():
    n = 64; x = np.linspace(-1, 1, n)[None].repeat(8, 0) if False else np.linspace(-1, 1, n)[:, None].repeat(n, 1)
    save('glow', np.ones((n, n, 3)), np.exp(-(x / 0.09) ** 2) + 0.42 * np.exp(-(x / 0.36) ** 2) * sm(1 - abs(x), 0, 0.3))
def funnel():
    # стенка воронки: косые струи; по кругу и по высоте картинка сходится сама с собой
    h, w = 512, 1024; y, x = np.mgrid[0:h, 0:w]; g = 0
    for k, (cy, cx) in enumerate(((128, 512), (64, 256), (32, 128), (16, 64), (8, 32))):
        ny, nx = h // cy, w // cx; q = np.pad(np.random.default_rng(70 + k).random((ny, nx)), 2, mode='wrap')
        big = ndimage.zoom(q, (cy, cx), order=3, mode='nearest', grid_mode=True); g = g + big[2 * cy:2 * cy + h, 2 * cx:2 * cx + w] * 0.66 ** k
    g = g / sum(0.66 ** k for k in range(5)); g = g[(y + x // 2) % h, x] # наклон: целое число высот за оборот
    L = 0.36 + 0.7 * sm(g, 0.3, 0.72); v = 1 - y / h; a = (0.3 + 0.7 * sm(g, 0.36, 0.62)) * sm(v, 0, 0.42) * (1 - sm(v, 0.58, 1)) # края тают: кольца заходят друг на друга
    save('funnel', np.dstack([L * 0.96, L * 0.985, L * 1.03]), a)
ALL = {'smoke': lambda: flip(smoke, 'smoke'), 'fire': lambda: flip(fire(WARM), 'fire'), 'magic': lambda: flip(fire(COLD), 'magic'), 'wave': wave, 'spark': spark, 'crack': crack, 'gust': gust, 'flakes': flakes, 'frost': frost, 'glow': glow, 'funnel': funnel}
for k in sys.argv[1:] or ALL: ALL[k]()
