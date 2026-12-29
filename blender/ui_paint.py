# Значки интерфейса той же краской, что и экран загрузки: свет -> сине-серая рампа, мазки в нормалях, фильтр Кувахары, рваный край.
# python blender/ui_paint.py <папка с signs.png и minis.png> <куда>
import sys, os, numpy as np, cv2
from multiprocessing import Pool
from PIL import Image
sys.path.insert(0, __file__.replace("\\", "/").rsplit("/", 1)[0])
import load_sheet as ls
RAMP = [(0, (48, 55, 72)), (.17, (80, 92, 116)), (.33, (74, 98, 144)), (.5, (92, 114, 158)), (.67, (120, 137, 172)), (.84, (170, 182, 210)), (1, (232, 238, 250))]
WARM = [(0, (66, 46, 58)), (.17, (120, 62, 58)), (.33, (178, 82, 52)), (.5, (222, 122, 56)), (.67, (242, 164, 78)), (.84, (252, 208, 132)), (1, (255, 242, 214))]
HOT = {2, 3, 7, 10, 12, 13, 24, 29, 37, 41, 48, 50, 69, 76, 80}          # огонь, солнце, опасность, подарок, звезда: вторая, тёплая краска
def ramp(t, R): return np.stack([np.interp(t, [p for p, _ in R], [c[i] / 255 for _, c in R]) for i in range(3)], 2).astype("f4")
def dabs(h, w, step, seed):
    """мазки: ячейки Вороного с гнутыми краями, у каждой свой наклон"""
    r = np.random.default_rng(seed); gy, gx = np.mgrid[0:h // step + 3, 0:w // step + 3]; n = gy.size
    pts = np.stack([(gx.ravel() - 1 + r.random(n)) * step, (gy.ravel() - 1 + r.random(n)) * step], 1); val = r.random((n, 2)) * 2 - 1
    from scipy.spatial import cKDTree
    y, x = np.mgrid[0:h, 0:w]; x = x + ls.field(h, w, step, seed + 1) * step * .5; y = y + ls.field(h, w, step, seed + 2) * step * .5
    return val[cKDTree(pts).query(np.stack([x.ravel(), y.ravel()], 1))[1]].reshape(h, w, 2).astype("f4")
def kuwahara(img, k, r):
    """мягкий Кувахара по 8 секторам: пятно берёт цвет самого ровного соседа"""
    y, x = np.mgrid[-r:r + 1, -r:r + 1]; an = np.arctan2(y, x); g = np.exp(-(x * x + y * y) / (2 * (r * .55) ** 2)); num = 0; den = 0
    for i in range(8):
        d = np.abs((an - i * np.pi / 4 + np.pi) % (2 * np.pi) - np.pi); m = (g * np.clip(1.25 - d / (np.pi / 8), 0, 1)).astype("f4"); m[r, r] = g[r, r]; m /= m.sum()
        q = np.maximum(cv2.filter2D(k, -1, m), 1e-4); a = cv2.filter2D(img * k[..., None], -1, m) / q[..., None]; v = np.maximum(cv2.filter2D(img * img * k[..., None], -1, m) / q[..., None] - a * a, 0).sum(2)
        w = q / (1 + (np.sqrt(v) * 255 / 4) ** 4); num = num + a * w[..., None]; den = den + w
    return num / den[..., None]
def cell(im, seed, hue, warm=False, Z=384, dab=.3, even=False):
    a = np.asarray(im.convert("RGBA")).astype("f4") / 255; a[..., :3] *= a[..., 3:]; a = np.clip(cv2.resize(a, (Z, Z), interpolation=cv2.INTER_CUBIC), 0, 1)
    k = a[..., 3]; c = a[..., :3] / np.maximum(k, .02)[..., None]; s = np.clip((k - .5) * 4 + .5, 0, 1)
    L = c @ np.array((.3, .59, .11), "f4"); body = L[(k > .6) & (L > .3)]
    if body.size and not even: lo, hi = np.percentile(body, (4, 96)); T = np.clip((L - lo) / max(hi - lo, .22), 0, 1) * .62 + L * .38     # тона растянуты: мелкий знак должен читаться
    else: T = L
    d = cv2.distanceTransform((k > .5).astype("u1"), cv2.DIST_L2, 5) / Z; hgt = np.sqrt(np.clip(d / .11, 0, 1)); hgt = cv2.GaussianBlur(hgt.astype("f4"), (0, 0), Z * .018)
    nx, ny = -cv2.Sobel(hgt, -1, 1, 0) * Z * .02, -cv2.Sobel(hgt, -1, 0, 1) * Z * .02; b = dabs(Z, Z, Z // 9, seed); nx += b[..., 0] * dab; ny += b[..., 1] * dab
    nz = 1 / np.sqrt(1 + nx * nx + ny * ny); lit = np.clip((-.45 * nx - .62 * ny + .75) * nz, 0, 1.15)
    ink = np.clip((.30 - L) / .12, 0, 1)                                    # контур и чёрные места остаются самой тёмной краской
    t = np.clip(.34 + .56 * T + .34 * (lit - .55), 0, 1) * (1 - ink) + (.04 + .1 * lit) * ink; p = ramp(t, WARM if warm else RAMP)
    if hue > 0:                                                             # капля родного цвета, чтобы знак узнавался
        m = c - L[..., None]; p = np.clip(p + m * hue * (1 - ink)[..., None] * (.55 + .45 * lit)[..., None], 0, 1)
    p = kuwahara(p.astype("f4"), s + 1e-3, 9); return np.concatenate([p, s[..., None]], 2)
def one(a):
    src, w, cols, i, hue = a; im = Image.open(src); box = (i % cols * w, i // cols * w); c = im.crop(box + (box[0] + w, box[1] + w))
    if not c.getbbox(): return None
    f = "%s.%d.tmp.png" % (src, i); Image.fromarray((cell(c, i * 7, hue, hue == 0 and i in HOT).clip(0, 1) * 255).astype("u1"), "RGBA").save(f)
    q = ls.small(ls.ragged(f, i % 5 * 10, 3.2), w, w); os.remove(f); return box, q
def sheet(src, w, cols, out, hue, pool):
    im = Image.open(src); q = Image.new("RGBA", im.size); assert max(im.size) <= 1024
    for r in pool.map(one, [(src, w, cols, i, hue) for i in range(cols * (im.height // w))]):
        if r: q.paste(r[1], r[0])
    q.save(out); print(out, q.size)
if __name__ == "__main__":
    d, o = sys.argv[1], sys.argv[2]
    with Pool(6) as pool: sheet(d + "/signs.png", 96, 10, o + "/ui_signs.png", 0, pool); sheet(d + "/minis.png", 128, 8, o + "/ui_minis.png", .5, pool)
