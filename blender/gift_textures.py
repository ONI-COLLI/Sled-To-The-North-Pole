"""Картинки сияния подарков и ёлки: белые, с прозрачностью, цвет даёт игра. python blender/gift_textures.py -> assets/vfx/gift_*.png
orb — круглый мягкий огонёк, star — звёздочка с четырьмя лучами, rays — веер лучей (крутится за подарком), snow — снежинка"""
import os
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "vfx")
def grid(n): t = (np.arange(n) + .5) / n * 2 - 1; return np.meshgrid(t, t)
def sm(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
def save(name, a):
    # края картинки совсем прозрачные, белый цвет и под прозрачным: иначе по краю частицы видна тёмная кайма
    n = a.shape[0]; x, y = grid(n); a = np.clip(a, 0, 1) * sm(1, .9, np.maximum(abs(x), abs(y))); d = np.random.default_rng(3).uniform(-.5, .5, a.shape)
    im = np.full((n, n, 4), 255, np.uint8); im[..., 3] = np.clip(a * 255 + d * (a > .004), 0, 255).round(); Image.fromarray(im).save(os.path.join(OUT, f"gift_{name}.png"))
def orb(n=256):
    x, y = grid(n); r = np.hypot(x, y); save("orb", (.62 * np.exp(-(r / .2) ** 2) + .5 * np.exp(-(r / .45) ** 2)) * sm(1, .55, r))
def star(n=256):
    x, y = grid(n); r = np.hypot(x, y); q = lambda u, v, w: np.exp(-(np.abs(v) / (w * (1 - np.minimum(np.abs(u), 1)) ** 1.6 + 1e-3)) ** 1.5) * sm(1, .1, np.abs(u))
    s = .7071; d = (x + y) * s, (x - y) * s
    save("star", np.maximum.reduce([q(x, y, .085), q(y, x, .085), .55 * q(d[0] * 1.9, d[1] * 1.9, .1), .55 * q(d[1] * 1.9, d[0] * 1.9, .1)]) + .55 * np.exp(-(r / .16) ** 2) + .28 * np.exp(-(r / .42) ** 2) * sm(1, .5, r))
def rays(n=512):
    x, y = grid(n); r = np.hypot(x, y); a = np.arctan2(y, x); g = np.random.default_rng(11); s = np.zeros_like(r)
    for k in range(12):
        c = k / 12 * 2 * np.pi + g.uniform(-.08, .08); w = g.uniform(.07, .12) if k % 2 == 0 else g.uniform(.035, .06); L = 1 if k % 2 == 0 else g.uniform(.62, .8); d = np.abs((a - c + np.pi) % (2 * np.pi) - np.pi); s += np.exp(-(d / w) ** 2) * sm(L, .1, r) * (.95 if k % 2 == 0 else .7)
    save("rays", s * sm(.05, .22, r) * .8 + .5 * np.exp(-(r / .2) ** 2))
def snow(n=256):
    x, y = grid(n); r = np.hypot(x, y); a = np.arctan2(y, x) + np.pi / 6; a = np.abs((a / (np.pi / 3) + .5) % 1 - .5) * np.pi / 3; u, v = r * np.cos(a), r * np.sin(a); w = .05
    d = np.maximum(v - w, u - .86)
    for c, l in ((.34, .2), (.58, .26)): t = (u - c); d = np.minimum(d, np.maximum(np.abs(t - v * .577) * .866 - w * .85, v - l))
    d = np.minimum(d, u - .15); save("snow", sm(.018, -.018, d) + .3 * np.exp(-(np.maximum(d, 0) / .07) ** 2) * sm(1, .8, r))
if __name__ == "__main__": orb(); star(); rays(); snow()
