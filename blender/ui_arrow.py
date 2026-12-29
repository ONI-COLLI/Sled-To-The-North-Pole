# Стрелка-метка обучения и луч над целью, той же краской, что значки. python blender/ui_arrow.py <куда>
# ui_arrow.png — лист 512: вниз, вверх / вправо, влево (снег всегда сверху, поэтому не поворот). ui_ray.png — луч для Beam, белый, красит игра.
import sys, os, tempfile, numpy as np, cv2
from PIL import Image
sys.path.insert(0, __file__.replace("\\", "/").rsplit("/", 1)[0])
import load_sheet as ls, ui_paint as up
Z = 384
def body(turn):
    """толстая стрелка с короткой ножкой, углы скруглены"""
    p = np.array([(0, 128), (-128, 2), (-52, 2), (-52, -112), (52, -112), (52, 2), (128, 2)], "f4"); c, s = np.cos(turn), np.sin(turn)
    p = p @ np.array([[c, s], [-s, c]], "f4") + Z / 2 + np.array((0, 8)); m = np.zeros((Z * 2, Z * 2), "u1"); q = (p * 2).astype("i4")
    cv2.fillPoly(m, [q], 255); m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (61, 61))); return cv2.GaussianBlur(cv2.resize(m, (Z, Z), interpolation=cv2.INTER_AREA), (0, 0), 1.2)
def snow(m, seed):
    """шапка: полоса под верхним краем, нижний край волной, с подтёками"""
    on = m > 127; top = np.where(on.any(0), on.argmax(0), Z); x = np.arange(Z); r = np.random.default_rng(seed); a, b = r.random(2) * 6
    deep = 30 + 9 * np.sin(x / 15 + a) + 6 * np.sin(x / 8.3 + b); y = np.mgrid[0:Z, 0:Z][0]; w = np.where(on.any(0))[0]
    end = np.clip(np.minimum(x - w[0], w[-1] - x) / 26, 0, 1); lim = top + deep * np.sqrt(end)
    lift = cv2.GaussianBlur(top.astype("f4").reshape(1, -1), (0, 0), 5)[0]; k = (y < lim) & (y > np.minimum(top, lift) - 9 * np.sqrt(end)) & (end > 0)
    k = cv2.morphologyEx(k.astype("u1") * 255, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (11, 11))); return cv2.GaussianBlur(k, (0, 0), 2.2)
def flat(m, tone, line):
    e = cv2.erode(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (line, line))); L = np.where(e > 127, tone, .1).astype("f4"); k = m.astype("f4") / 255
    return Image.fromarray((np.stack([L, L, L, k], 2).clip(0, 1) * 255).astype("u1"), "RGBA")
def arrow(turn, seed):
    m = body(turn); s = snow(m, seed); y = np.mgrid[0:Z, 0:Z][0] / Z
    f = up.cell(flat(m, .74 - .12 * y, 21), seed, 0, True, dab=.42, even=True); g = up.cell(flat(s, .97, 9), seed + 3, 0, dab=.3, even=True)
    k = g[..., 3:]; f[..., :3] = f[..., :3] * (1 - k) + g[..., :3] * k; f[..., 3:] = np.maximum(f[..., 3:], k)
    p = os.path.join(tempfile.mkdtemp(), "a.png"); Image.fromarray((f.clip(0, 1) * 255).astype("u1"), "RGBA").save(p); return ls.small(ls.ragged(p, seed, 2.8), 256, 256)
def ray(w=256, h=512):
    """луч: мягкие мазки вдоль, к краям и кверху тает; низ листа — у цели"""
    y, x = np.mgrid[0:h, 0:w].astype("f4"); u = (x + ls.field(h, w, 120, 3) * 10) / w * 2 - 1
    d = cv2.resize(up.dabs(h // 6, w, 30, 7), (w, h), interpolation=cv2.INTER_CUBIC)[..., 0]; d = cv2.GaussianBlur(d, (0, 0), 5, sigmaY=22)
    a = np.clip(1 - np.abs(u) ** 1.7, 0, 1) ** 1.25 * (.66 + .34 * d); t = y / h; a = a * np.clip(t * 1.15 - .05, 0, 1) ** 1.3 * np.clip((1 - t) / .06, 0, 1)
    c = np.ones((h, w, 3), "f4"); return Image.fromarray((np.concatenate([c, a.clip(0, 1)[..., None]], 2) * 255 + .5).astype("u1"), "RGBA")
if __name__ == "__main__":
    o = sys.argv[1]; q = Image.new("RGBA", (512, 512))
    for i, t in enumerate((0, np.pi, -np.pi / 2, np.pi / 2)): q.paste(arrow(t, 11 + i * 7), (i % 2 * 256, i // 2 * 256))
    q.save(o + "/ui_arrow.png"); ray().save(o + "/ui_ray.png")
