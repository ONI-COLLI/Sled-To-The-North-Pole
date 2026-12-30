"""Лист второй четвёрки подарков: ряд спереди сверху, сзади и снизу, красный подарок рядом для роста.
python blender/paint_gifts2_sheet.py ПАПКА_СНИМКОВ (в ней row.png, rowback.png, rowlow.png от paint_gifts2_view.py)"""
import json, sys
from PIL import Image, ImageDraw, ImageFont
D = sys.argv[1]; R = [Image.open(f"{D}/{n}.png").convert("RGB") for n in ("row", "rowback", "rowlow")]; w = R[0].width; H = 96
N = [("GiftRed", "Красный (для роста)"), ("GiftHop", "Прыгучий"), ("GiftBig", "Большой"), ("GiftCozy", "Тёплый"), ("GiftBoom", "С салютом")]; X = [.085, .225, .48, .735, .885]
im = Image.new("RGB", (w, sum(i.height for i in R) + H), (235, 239, 250)); y = 0
for i in R: im.paste(i, (0, y)); y += i.height
d = ImageDraw.Draw(im); f = lambda n, s: ImageFont.truetype(f"C:/Windows/Fonts/{n}.ttf", s); num = lambda q: f"{q:.2f}".replace(".", ",")
for (n, t), x in zip(N, X):
    j = json.load(open(f"Models/{'GiftsPainted' if n == 'GiftRed' else 'GiftsPainted2'}/{n}.json", encoding="utf8")); d.text((x * w, y + 26), t, (40, 36, 60), f("arialbd", 24), anchor="mm")
    d.text((x * w, y + 54), " × ".join(num(q) for q in j["size"]), (110, 114, 134), f("arial", 17), anchor="mm"); d.text((x * w, y + 76), f"{j['tris']} треугольников", (110, 114, 134), f("arial", 17), anchor="mm")
im.save("Models/GiftsPainted2/sheet.jpg", quality=92)
