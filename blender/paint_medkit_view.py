"""Снимки аптечки из готового FBX: тот же снимок, что у подарков (paint_gifts_view.py), другая папка.
blender --background --factory-startup --python blender/paint_medkit_view.py -- ПАПКА_СНИМКОВ [размер] [Medkit] [виды: front,back,side,low,top,far]"""
import os
s = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "paint_gifts_view.py"), encoding="utf-8").read()
exec(s.replace("Models/GiftsPainted", "Models/MedkitPainted").replace('["GiftRed", "GiftBlue", "GiftGold"]', '["Medkit"]').replace("dict(front=", "dict(face=(0, 8, 5.0), front="))
