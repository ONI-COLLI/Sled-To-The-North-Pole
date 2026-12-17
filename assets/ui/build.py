# Картинки общего стиля GUI: снежная шапка на плашки (бесшовная по ширине) и узор снежинок для окон.
# python assets/ui/build.py  ->  assets/ui/snowcap.png, assets/ui/flakes.png
import math, os
from PIL import Image, ImageDraw, ImageFilter, ImageChops
HERE = os.path.dirname(os.path.abspath(__file__))
K = 4  # рисуем крупнее и сжимаем: гладкие края
INK = (10, 22, 44, 255)

def snowcap():
    W, H = 256 * K, 64 * K
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)
    # верх: мягкие бугры, период делит ширину — шов не виден
    top = [(x, int((10 + 4 * math.sin(x / W * 2 * math.pi * 3) + 2 * math.sin(x / W * 2 * math.pi * 7)) * K)) for x in range(0, W + 1, K)]
    base = 30 * K
    d.polygon(top + [(W, base), (0, base)], fill=255)
    # сосульки-капли снизу: круги разных размеров, повторяются с периодом 256
    drips = [(18, 9, 14), (52, 6, 9), (86, 11, 18), (128, 7, 11), (160, 10, 15), (200, 6, 8), (232, 9, 13)]
    for cx, r, depth in drips:
        for off in (-256, 0, 256):
            x = (cx + off) * K
            d.ellipse((x - r * K, base - r * K, x + r * K, base + r * K), fill=255)
            d.ellipse((x - r * 0.7 * K, base + (depth - r) * K - r * 0.7 * K, x + r * 0.7 * K, base + (depth - r) * K + r * 0.7 * K), fill=255)
            d.rectangle((x - r * 0.7 * K, base, x + r * 0.7 * K, base + (depth - r) * K), fill=255)
    # бугры между каплями
    for i in range(0, 256, 32):
        x = (i + 8) * K
        d.ellipse((x - 14 * K, base - 8 * K, x + 14 * K, base + 6 * K), fill=255)
    m = m.filter(ImageFilter.GaussianBlur(K * 0.6)).point(lambda v: 255 if v > 127 else 0)
    # обводка: расширенная маска
    outline = m.filter(ImageFilter.MaxFilter(K * 2 * 2 + 1))
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    img.paste(Image.new("RGBA", (W, H), INK), (0, 0), outline)
    # снег: белый сверху, голубой в тени снизу
    snow = Image.new("RGBA", (W, H))
    sd = ImageDraw.Draw(snow)
    for y in range(H):
        t = min(1, max(0, (y / K - 14) / 30))
        c = tuple(int(a + (b - a) * t) for a, b in zip((255, 255, 255), (190, 222, 248)))
        sd.line((0, y, W, y), fill=c + (255,))
    img.paste(snow, (0, 0), m)
    # блик сверху
    hl = m.filter(ImageFilter.MinFilter(K * 4 * 2 + 1))
    shift = ImageChops.offset(hl, 0, K * 3)
    band = ImageChops.subtract(hl, shift)
    img.paste(Image.new("RGBA", (W, H), (255, 255, 255, 255)), (0, 0), band)
    # сверху обрезаем на 2 px, чтобы шапка лежала ровно на краю плашки
    img = img.resize((256, 64), Image.LANCZOS)
    img.save(os.path.join(HERE, "snowcap.png"))

def flake(d, cx, cy, r, w):
    for a in range(6):
        ang = a * math.pi / 3
        x2, y2 = cx + r * math.cos(ang), cy + r * math.sin(ang)
        d.line((cx, cy, x2, y2), fill=(255, 255, 255, 255), width=w)
        for f in (0.55, 0.8):
            bx, by = cx + r * f * math.cos(ang), cy + r * f * math.sin(ang)
            for s in (-1, 1):
                b = ang + s * math.pi / 4
                d.line((bx, by, bx + r * 0.25 * math.cos(b), by + r * 0.25 * math.sin(b)), fill=(255, 255, 255, 255), width=w)
    d.ellipse((cx - w, cy - w, cx + w, cy + w), fill=(255, 255, 255, 255))

def flakes():
    S = 256 * K
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pts = [(40, 50, 22), (170, 30, 14), (120, 140, 26), (220, 170, 18), (60, 210, 16), (200, 90, 9), (20, 130, 8), (150, 230, 10), (95, 80, 7)]
    for x, y, r in pts:
        for ox in (-256, 0, 256):
            for oy in (-256, 0, 256):
                flake(d, (x + ox) * K, (y + oy) * K, r * K, max(K, int(r * K / 7)))
    img = img.resize((256, 256), Image.LANCZOS)
    img.save(os.path.join(HERE, "flakes.png"))

snowcap()
flakes()
print("ok")

# --- вязаная полоса (Fair Isle) под заголовком окна: бесшовная по ширине
def knit():
    W, H = 128, 24  # клетка 4 px — «петли»
    C = {"r": (196, 40, 48, 255), "w": (250, 250, 255, 255), "d": (120, 20, 30, 255), "g": (40, 130, 70, 255)}
    rows = [
        "dddddddddddddddddddddddddddddddd",
        "rwrrrwrrrwrrrwrrrwrrrwrrrwrrrwrr",
        "rrwrwrrrrrwrwrrrrrwrwrrrrrwrwrrr",
        "rrrwrrrgrrrwrrrgrrrwrrrgrrrwrrrg",
        "rrwrwrrrrrwrwrrrrrwrwrrrrrwrwrrr",
        "dddddddddddddddddddddddddddddddd",
    ]
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            px, py = x * 4, y * 4
            d.rectangle((px, py, px + 3, py + 3), fill=C[ch])
            # «петля»: светлее сверху слева
            d.point((px, py), fill=tuple(min(255, v + 30) for v in C[ch][:3]) + (255,))
    img = img.resize((W * 2, H * 2), Image.NEAREST)
    img.save(os.path.join(HERE, "knit.png"))

# --- веточка остролиста для угла окна
def holly():
    S = 128 * K
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    def leaf(cx, cy, ang, L):
        pts = []
        for i in range(0, 361, 10):
            t = math.radians(i)
            r = L * (0.5 + 0.12 * math.cos(t * 6) ** 2)
            x, y = r * math.cos(t), r * 0.62 * math.sin(t)
            if i % 60 == 30: x *= 1.08; y *= 1.25
            pts.append((x, y))
        a = math.radians(ang)
        P = [(cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)) for x, y in pts]
        return P, a
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for cx, cy, ang in [(46, 70, -25), (82, 72, 205), (64, 44, 80)]:
        P, a = leaf(cx * K, cy * K, ang, 34 * K)
        d.polygon(P, fill=(46, 150, 80, 255), outline=None)
        # жилка
        d.line((cx * K - 26 * K * math.cos(a), cy * K - 26 * K * math.sin(a), cx * K + 26 * K * math.cos(a), cy * K + 26 * K * math.sin(a)), fill=(120, 210, 140, 255), width=2 * K)
    for bx, by in [(58, 74), (72, 78), (64, 88)]:
        d.ellipse((bx * K - 10 * K, by * K - 10 * K, bx * K + 10 * K, by * K + 10 * K), fill=(220, 36, 48, 255))
        d.ellipse((bx * K - 6 * K, by * K - 7 * K, bx * K - 1 * K, by * K - 2 * K), fill=(255, 170, 170, 255))
    a = layer.getchannel("A")
    outline = a.filter(ImageFilter.MaxFilter(K * 3 * 2 + 1))
    img.paste(Image.new("RGBA", (S, S), INK), (0, 0), outline)
    img.alpha_composite(layer)
    img = img.resize((128, 128), Image.LANCZOS)
    img.save(os.path.join(HERE, "holly.png"))

knit()
holly()
print("ok2")
