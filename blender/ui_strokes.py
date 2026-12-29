# Мазки кистью для интерфейса, один лист 1024: полоса шкалы, черта под словом, пятно под окном, клавиша, мышь. python blender/ui_strokes.py <куда>
# Белые мазки красит игра (ImageColor3), клавиша и мышь уже в краске.
import sys, numpy as np, cv2
from PIL import Image
sys.path.insert(0, __file__.replace("\\", "/").rsplit("/", 1)[0])
import load_sheet as ls, ui_paint as up
K = 2; q = Image.new("RGBA", (1024, 1024))
def put(rgb, a, x, y):
    h, w = a.shape; b = np.concatenate([rgb * a[..., None], a[..., None]], 2); b = cv2.resize(b.astype("f4"), (w // K, h // K), interpolation=cv2.INTER_AREA)
    c = np.where(b[..., 3:] > .003, b[..., :3] / np.maximum(b[..., 3:], .003), 1); q.paste(Image.fromarray((np.concatenate([c, b[..., 3:]], 2).clip(0, 1) * 255 + .5).astype("u1"), "RGBA"), (x, y))
def stroke(w, h, seed, step, wave, rag=1.0, taper=0.0):
    """мазок пятнами, как на экране загрузки: ячейки с гнутыми краями, рваная кромка, концы неровные"""
    w *= K; h *= K; y, x = np.mgrid[0:h, 0:w].astype("f4"); R = np.random.default_rng(seed); m = 7 * K * rag
    x = x + ls.field(h, w, 6 * K, seed + 1) * 2.6 * K * rag + ls.field(h, w, 20 * K, seed + 2) * 5 * K * rag; y = y + ls.field(h, w, 6 * K, seed + 3) * 2.2 * K * rag + ls.field(h, w, 60 * K, seed + 4) * wave * K
    half = (h / 2 - m - wave * K * .6) * (1 - taper * (x / w) ** 2); r = min(h * .3, 26 * K)              # скруглённая полоса, к концу тоньше
    dx = np.maximum(np.abs(x - w / 2) - (w / 2 - m * 1.5 - r), 0); dy = np.maximum(np.abs(y - h / 2) - (half - r), 0); a = np.clip((r - np.hypot(dx, dy)) / (1.6 * K) + .5, 0, 1)
    d = up.dabs(h, w, step * K, seed + 5); t = .88 + d[..., 0] * .085 + ls.field(h, w, 70 * K, seed + 6) * .035; t = up.kuwahara(np.repeat(t[..., None], 3, 2).astype("f4"), np.ones((h, w), "f4"), 4 * K)
    return np.clip(t, 0, 1), a.astype("f4")
put(*stroke(1000, 78, 3, 24, 2, .8), 12, 4)                               # шкала
put(*stroke(1000, 44, 8, 22, 4, .7, .75), 12, 90)                         # черта под словом
put(*stroke(660, 474, 21, 58, 9, 1.5), 8, 148)                            # пятно под окном
def painted(draw, w, h, seed, tone):
    """ледяная клавиша: форма -> те же мазки и рампа, что у значков"""
    Z = 384; m = np.zeros((Z, Z), "u1"); lum = np.full((Z, Z), tone, "f4"); draw(m, lum); k = cv2.GaussianBlur(m, (0, 0), 2).astype("f4") / 255
    edge = cv2.erode(m, np.ones((15, 15), "u1")); lum = np.where(edge > 0, lum, .12).astype("f4"); rgb = np.repeat(lum[..., None], 3, 2)
    im = Image.fromarray((np.concatenate([rgb, k[..., None]], 2).clip(0, 1) * 255).astype("u1"), "RGBA"); return up.cell(im, seed, 0, dab=.2, even=True)
def box(m, x0, y0, x1, y1, r, v=255): cv2.rectangle(m, (x0 + r, y0), (x1 - r, y1), v, -1); cv2.rectangle(m, (x0, y0 + r), (x1, y1 - r), v, -1); [cv2.circle(m, (x, y), r, v, -1) for x in (x0 + r, x1 - r) for y in (y0 + r, y1 - r)]
def save(f, x, y, s, seed):
    import tempfile, os; p = os.path.join(tempfile.mkdtemp(), "k.png"); Image.fromarray((f.clip(0, 1) * 255).astype("u1"), "RGBA").save(p); q.paste(ls.small(ls.ragged(p, seed, 2.4), s, s), (x, y))
def key(m, L): box(m, 14, 14, 370, 370, 78); L[306:] = .45
save(painted(key, 0, 0, 5, .97), 690, 150, 160, 5)
for j in (0, 1):
    def mouse(m, L, j=j):
        box(m, 62, 8, 322, 376, 126); L[166:178] = .1; L[:170, 186:198] = .1
    f = painted(mouse, 0, 0, 9 + j, .97); y, x = np.mgrid[0:384, 0:384]; z = (y < 166) & ((x < 186) if j == 0 else (x > 198)) & (f[..., :3].mean(2) > .42)
    g = f[..., :3].mean(2); f[..., :3] = np.where(z[..., None], up.ramp(np.clip(g - .2, 0, 1), up.WARM), f[..., :3]); save(f, 690 + j * 165, 320, 160, 9 + j)
q.save(sys.argv[1] + "/ui_strokes.png"); print(q.size)
