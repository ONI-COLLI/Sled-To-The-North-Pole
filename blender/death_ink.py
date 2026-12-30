# Штриховка сцены смерти: где света хватает — светлая краска, в полутени косые полоски, дальше ночь. python blender/death_ink.py — проба
import numpy as np
from PIL import Image
DARK, DUSK, LITE, SNOW = [np.array(c, "f4") / 255 for c in ((17, 22, 37), (50, 65, 104), (118, 142, 200), (247, 251, 255))]
def load(p, size=None):
    im = Image.open(p).convert("RGBA")
    if size: a = np.asarray(im).astype("f4") / 255; a[..., :3] *= a[..., 3:]; a = np.stack([np.asarray(Image.fromarray(a[..., i]).resize(size, Image.LANCZOS)) for i in range(4)], 2).clip(0, 1); a[..., :3] /= np.maximum(a[..., 3:], 1e-3); return a.clip(0, 1)
    return np.asarray(im).astype("f4") / 255
lum = lambda a: a[..., :3] @ np.array((.3, .59, .11), "f4")
def ink(v, alpha, period=9., lo=.26, hi=.62):
    """v 0..1 — сколько света. period — шаг полосок в точках"""
    h, w = v.shape; y, x = np.mgrid[0:h, 0:w]; s = np.abs(((x + y) / period) % 1 * 2 - 1); q = (np.clip(v, 0, 1) - lo) / (hi - lo)
    k = np.clip((q - s) * period / 2.4 + .5, 0, 1) * (q > -.2); k = k[..., None]; u = np.clip(v, 0, 1)[..., None]
    c = (DARK + (DUSK - DARK) * np.clip(u / lo, 0, 1)) * (1 - k) + (LITE + (SNOW - LITE) * np.clip((u - .3) / .6, 0, 1)) * k
    return Image.fromarray((np.concatenate([c, alpha[..., None]], 2).clip(0, 1) * 255 + .5).astype("u1"), "RGBA")
def hand(p, n=512):
    a = load(p, (n, n)); y, x = np.mgrid[0:n, 0:n] / (n - 1.); f = np.clip((1 - np.hypot(x - .42, y - .45) / .62) * 5, 0, 1); return ink(lum(a) ** .8 * 1.5 + .04, a[..., 3] * f)
def body(p, gain=1., n=512, sweep=None, crop=0):
    """кадр load_paint.py в штриховке; sweep — где сейчас полоса света, 0 слева снизу, 1 справа сверху"""
    a = load(p, (n, n)); v = np.clip((lum(a) - .2) * 1.45, 0, 1)
    if sweep is not None: y, x = np.mgrid[0:n, 0:n] / (n - 1.); q = (x + 1 - y) / 2; v = v * (.42 + .85 * np.clip((sweep - q) / .22 + .5, 0, 1)) + .35 * np.exp(-((q - sweep) / .07) ** 2) * (v > .02)
    return ink(v * gain, np.clip((a[..., 3] - .5) * 2 + .5, 0, 1), 8.)
