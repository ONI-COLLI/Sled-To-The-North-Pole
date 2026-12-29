# Рваный край мазка и сборка листов для экрана загрузки. python blender/load_sheet.py <папка кадров load_paint.py> <куда>
import sys, glob, numpy as np
from PIL import Image
def field(h, w, step, seed):
    r = np.random.default_rng(seed); g = r.random((h // step + 3, w // step + 3)).astype("f4") * 2 - 1
    return np.asarray(Image.fromarray(g).resize((w, h), Image.BICUBIC, box=(0, 0, w / step, h / step)))
def ragged(p, seed, amp=2.6):
    a = np.asarray(Image.open(p).convert("RGBA")).astype("f4") / 255; a[..., :3] *= a[..., 3:]; h, w = a.shape[:2]
    dx = field(h, w, 5, seed) * amp + field(h, w, 17, seed + 1) * amp * .8; dy = field(h, w, 5, seed + 2) * amp + field(h, w, 17, seed + 3) * amp * .8
    y, x = np.mgrid[0:h, 0:w]; b = a[np.clip(y + dy, 0, h - 1).astype(int), np.clip(x + dx, 0, w - 1).astype(int)]
    k = b[..., 3:]; c = np.clip((k - .5) * 2.2 + .5, 0, 1); b = np.concatenate([np.where(k > 0, b[..., :3] / np.maximum(k, 1e-4), 0) * c, c], 2); return b
def small(b, cw, ch):
    q = np.stack([np.asarray(Image.fromarray(b[..., i]).resize((cw, ch), Image.LANCZOS)) for i in range(4)], 2).clip(0, 1); k = q[..., 3:]
    rgb = np.where(k > .003, q[..., :3] / np.maximum(k, .003), np.array((84, 108, 158)) / 255).clip(0, 1); return Image.fromarray((np.concatenate([rgb, k], 2) * 255 + .5).astype("u1"), "RGBA")
def sheet(out, frames, cw, ch, cols):
    im = Image.new("RGBA", (cw * cols, ch * -(-len(frames) // cols)))
    assert max(im.size) <= 1024, "Roblox ужмёт лист, и клетки съедут"
    for i, (p, seed) in enumerate(frames): im.paste(small(ragged(p, seed), cw, ch), (i % cols * cw, i // cols * ch))
    im.save(out); print(out, im.size)
if __name__ == "__main__":
    d, o = sys.argv[1], sys.argv[2]; F = {k: [(p, i % 3 * 10) for i, p in enumerate(sorted(glob.glob(d + "/" + k + "_*.png")))] for k in ("float", "flake", "sit", "sled", "ice")}
    for j in range(3): sheet(o + "/load_float%d.png" % (j + 1), F["float"][j * 4:j * 4 + 4], 512, 512, 2)
    sheet(o + "/load_flake.png", [(F["flake"][(i - 4) % 16][0], i % 3 * 10) for i in range(9)], 340, 340, 3)   # -4..4 от положения лицом
    sheet(o + "/load_sit.png", F["sit"], 256, 256, 4); sheet(o + "/load_sled.png", F["sled"], 1024, 340, 1); sheet(o + "/load_ice.png", F["ice"], 384, 384, 2)
