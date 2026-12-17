# Обновляет файлы просмотрщика в web/ из собранных разделов Models/<Раздел>.
# Запуск из корня проекта: python blender/web_update.py [Раздел ...]   (без аргументов — все)
# Нужен Blender; текстуры в web/tex не трогает (они уже уменьшены до 512).
import json, base64, os, sys, subprocess, tempfile, shutil
from PIL import Image

BLENDER = r"C:\Program Files\Blender Foundation\Blender 4.5\blender.exe"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB = os.path.join(ROOT, "web")
LITE = {"Sled"}        # большие разделы выгружаются без нормалей
SKIN = ["SleighCandy", "SleighPine", "SleighIce", "SleighGinger", "SleighMidnight", "SleighGold", "SleighAurora"]
SKIP = {"Sled": SKIN}  # скины на сайте не показываем
mj = json.load(open(os.path.join(WEB, "models.json"), encoding="utf-8"))
keys = sys.argv[1:] or [s["key"] for s in mj]
tmp = tempfile.mkdtemp()
try:
    for k in keys:
        subprocess.run([BLENDER, "--background", os.path.join(ROOT, "Models", k, k + ".blend"), "--python",
                        os.path.join(ROOT, "blender", "web_export.py"), "--", tmp, k] + (["lite"] if k in LITE else []) + (["skip=" + ",".join(SKIP[k])] if k in SKIP else []),
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        g = json.load(open(os.path.join(tmp, k + ".gltf"), encoding="utf-8"))
        for b in g["buffers"]:
            b["uri"] = "data:application/octet-stream;base64," + base64.b64encode(open(os.path.join(tmp, b["uri"]), "rb").read()).decode()
        for im in g.get("images", []):
            if not os.path.exists(os.path.join(WEB, im["uri"])):
                src = os.path.join(tmp, im["uri"])
                Image.open(src).convert("RGB").resize((512, 512)).save(os.path.join(WEB, im["uri"]), quality=88)
                print("new texture", im["uri"])
        json.dump(g, open(os.path.join(WEB, k + ".json"), "w", encoding="utf-8"), separators=(",", ":"))
        man = json.load(open(os.path.join(ROOT, "Models", k, "manifest.json"), encoding="utf-8"))["models"]
        sec = next(s for s in mj if s["key"] == k)
        for m in sec["models"]:
            if m["name"] in man:
                m["tris"] = man[m["name"]]["tris"]
            pv = os.path.join(ROOT, "Models", k, "preview", m["name"] + ".png")
            if os.path.exists(pv):
                im = Image.open(pv).convert("RGB"); im.thumbnail((320, 320))
                im.save(os.path.join(WEB, "thumb", m["name"] + ".jpg"), quality=85)
        print("web", k, "ok")
finally:
    shutil.rmtree(tmp, ignore_errors=True)
json.dump(mj, open(os.path.join(WEB, "models.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
