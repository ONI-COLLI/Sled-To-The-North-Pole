"""Лист превью: python blender/sheet.py out.jpg Раздел [Модель ...]  (--old: рядом прежняя версия из Models/_old)"""
import sys, os, json
from PIL import Image
a = [x for x in sys.argv[1:] if x != "--old"]; old = "--old" in sys.argv
out, sec, names = a[0], a[1], a[2:]
names = names or list(json.load(open(f"Models/{sec}/manifest.json", encoding="utf-8"))["models"])
c = 4; w, h = 480, 373; cells = [(f"Models/{r}{sec}/preview/{n}.png") for n in names for r in (("_old/", "") if old else ("",))]
A = Image.new("RGB", (c * w, -(-len(cells) // c) * h))
for i, p in enumerate(cells): A.paste(Image.open(p).convert("RGB").resize((w, h), Image.LANCZOS), (i % c * w, i // c * h))
A.save(out, quality=88)
