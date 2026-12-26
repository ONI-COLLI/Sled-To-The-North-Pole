"""Полоса кадров из листа live_view -> gif. python blender/live_gif.py out.gif высота кадр_мс лист.png:столбцов:кадров ..."""
import sys
from PIL import Image
out, H, ms = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]); S = []
for a in sys.argv[4:]:
    f, c, n = a.rsplit(":", 2) if a.count(":") > 2 else a.split(":"); c, n = int(c), int(n); im = Image.open(f).convert("RGB"); r = -(-n // c); w, h = im.width / c, im.height / r; S.append([im.crop((int(i % c * w), int(i // c * h), int(i % c * w + w), int(i // c * h + h))).resize((int(H * w / h), H), Image.LANCZOS) for i in range(n)])
N = max(map(len, S)); fr = []
for i in range(N):
    o = Image.new("RGB", (sum(s[0].width for s in S), H)); x = 0
    for s in S: o.paste(s[i % len(s)], (x, 0)); x += s[0].width
    fr.append(o.quantize(128, method=Image.Quantize.FASTOCTREE, dither=0))
fr[0].save(out, save_all=True, append_images=fr[1:], duration=ms, loop=0, optimize=True); print(out, len(fr), fr[0].size)
