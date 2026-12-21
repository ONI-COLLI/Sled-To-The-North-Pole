# Этикетки консервов: одна банка, разные картинки. Запуск: python blender/can_labels.py
# Пишет Models/Textures/T_Label<Имя>_Color.png (512×128, u — вокруг банки, v — снизу вверх) и плоскую нормаль.
# Пиктограмма стоит дважды (u = 0.25 и 0.75), так что видна с любой стороны.
import os, math
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Models", "Textures")
W, H = 512, 128
S = 4  # рисуем крупно и уменьшаем: ровные края

CREAM = (250, 236, 200)
LABELS = {
    "Stew":  {"bg": (176, 38, 36),  "band": CREAM, "word": "STEW",  "ink": (120, 24, 22)},
    "Fish":  {"bg": (38, 92, 168),  "band": CREAM, "word": "FISH",  "ink": (24, 60, 120)},
    "Peas":  {"bg": (52, 128, 60),  "band": CREAM, "word": "PEAS",  "ink": (30, 86, 36)},
    "Peach": {"bg": (232, 132, 40), "band": CREAM, "word": "PEACH", "ink": (160, 80, 20)},
}

def font(px):
    for f in ("arialbd.ttf", "Arial Bold.ttf", "DejaVuSans-Bold.ttf"):
        try: return ImageFont.truetype(f, px)
        except OSError: pass
    return ImageFont.load_default()

def stew(d, cx, cy, s):     # кусочки мяса и морковь
    for dx, dy, r, c in ((-26, 6, 17, (150, 70, 52)), (4, -8, 19, (170, 84, 60)), (30, 8, 15, (150, 70, 52)), (-4, 18, 8, (236, 128, 40)), (20, -18, 7, (236, 128, 40))):
        d.rounded_rectangle([(cx + dx * s - r * s, cy + dy * s - r * s * .8), (cx + dx * s + r * s, cy + dy * s + r * s * .8)], radius=r * s * .5, fill=c, outline=(90, 40, 30), width=2 * s)

def fish(d, cx, cy, s):
    c, o = (150, 186, 210), (40, 70, 100)
    d.ellipse([(cx - 40 * s, cy - 17 * s), (cx + 26 * s, cy + 17 * s)], fill=c, outline=o, width=3 * s)
    d.polygon([(cx + 20 * s, cy), (cx + 44 * s, cy - 18 * s), (cx + 44 * s, cy + 18 * s)], fill=c, outline=o)
    d.ellipse([(cx - 30 * s, cy - 6 * s), (cx - 20 * s, cy + 4 * s)], fill=(30, 40, 50))
    d.arc([(cx - 22 * s, cy - 14 * s), (cx + 2 * s, cy + 14 * s)], 300, 60, fill=o, width=3 * s)

def peas(d, cx, cy, s):
    d.ellipse([(cx - 44 * s, cy - 16 * s), (cx + 44 * s, cy + 16 * s)], fill=(120, 180, 70), outline=(50, 100, 40), width=3 * s)
    for k in range(4):
        x = cx + (-30 + k * 20) * s
        d.ellipse([(x - 10 * s, cy - 10 * s), (x + 10 * s, cy + 10 * s)], fill=(150, 210, 90), outline=(60, 120, 40), width=2 * s)

def peach(d, cx, cy, s):
    for dx in (-18, 18):
        x = cx + dx * s
        d.ellipse([(x - 22 * s, cy - 20 * s), (x + 22 * s, cy + 20 * s)], fill=(250, 170, 70), outline=(180, 90, 30), width=3 * s)
        d.ellipse([(x - 8 * s, cy - 7 * s), (x + 8 * s, cy + 7 * s)], fill=(200, 90, 40))
    d.polygon([(cx - 4 * s, cy - 24 * s), (cx + 16 * s, cy - 36 * s), (cx + 8 * s, cy - 20 * s)], fill=(80, 150, 60))

PICT = {"Stew": stew, "Fish": fish, "Peas": peas, "Peach": peach}

def make(name, L):
    im = Image.new("RGB", (W * S, H * S), L["bg"])
    d = ImageDraw.Draw(im)
    # тонкие кремовые полоски у кромок и широкая полоса под пиктограмму
    for y0, y1 in ((8, 14), (H - 14, H - 8)):
        d.rectangle([(0, y0 * S), (W * S, y1 * S)], fill=L["band"])
    for u in (0.25, 0.75):
        cx = u * W * S
        d.rounded_rectangle([(cx - 92 * S, 22 * S), (cx + 92 * S, (H - 22) * S)], radius=18 * S, fill=L["band"])
        PICT[name](d, cx, 58 * S, S)
        f = font(22 * S)
        tw = d.textlength(L["word"], font=f)
        d.text((cx - tw / 2, 80 * S), L["word"], font=f, fill=L["ink"])
    im = im.resize((W, H), Image.LANCZOS)
    im.save(os.path.join(OUT, f"T_Label{name}_Color.png"))
    Image.new("RGB", (8, 8), (128, 128, 255)).save(os.path.join(OUT, f"T_Label{name}_Normal.png"))
    print("label", name)

if __name__ == "__main__":
    for n, L in LABELS.items(): make(n, L)
