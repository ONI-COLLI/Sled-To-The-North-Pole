# Обновляет файлы просмотрщика в web/ из собранных разделов Models/<Раздел>.
# Запуск из корня проекта: python blender/web_update.py [Раздел ...]   (без аргументов — все)
# Нужен Blender; текстуры в web/tex не трогает (они уже уменьшены до 512).
import json, base64, os, sys, subprocess, tempfile, shutil
from PIL import Image

BLENDER = r"C:\Program Files\Blender Foundation\Blender 4.5\blender.exe"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB = os.path.join(ROOT, "web")
LITE = set()           # разделы без нормалей (грани плоские)
PACK = {"Sled", "Decor"}   # большие гладкие разделы: сжатые нормали, без UV у одноцветных материалов
SKIN = ["SleighCandy", "SleighPine", "SleighIce", "SleighGinger", "SleighMidnight", "SleighGold", "SleighAurora"]
SKIP = {"Sled": SKIN}  # скины на сайте не показываем

def pack(g, folder):
    """нормали — 3 байта вместо 12 (KHR_mesh_quantization), UV только там, где есть текстура"""
    import numpy as np
    raw = open(os.path.join(folder, g["buffers"][0]["uri"]), "rb").read()
    acc, views, out = g["accessors"], g["bufferViews"], bytearray()
    textured = [("baseColorTexture" in m.get("pbrMetallicRoughness", {})) or "normalTexture" in m for m in g.get("materials", [])]
    normals, drop, pos = set(), set(), {}
    for nd in g["nodes"]:                      # координаты — int16 в рамке меша, масштаб уходит в узел
        if "mesh" not in nd or nd.keys() & {"rotation", "scale", "matrix", "skin"}:
            continue
        ids = [p["attributes"]["POSITION"] for p in g["meshes"][nd["mesh"]]["primitives"]]
        if any(i in pos for i in ids):
            continue
        lo = np.min([acc[i]["min"] for i in ids], axis=0); hi = np.max([acc[i]["max"] for i in ids], axis=0)
        c, e = (lo + hi) / 2, float(max(hi - lo)) / 2 or 1.0
        for i in ids: pos[i] = (c, e)
        nd["translation"] = [float(a + b) for a, b in zip(nd.get("translation", [0, 0, 0]), c)]
        nd["scale"] = [e] * 3
    for me in g["meshes"]:
        for p in me["primitives"]:
            normals.add(p["attributes"]["NORMAL"])
            if not textured[p["material"]] and "TEXCOORD_0" in p["attributes"]:
                drop.add(p["attributes"].pop("TEXCOORD_0"))
    keep = [i for i in range(len(acc)) if i not in drop]
    remap, nacc, nviews = {o: n for n, o in enumerate(keep)}, [], []
    for i in keep:
        a = dict(acc[i]); v = views[a["bufferView"]]
        size = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]] * {5126: 4, 5123: 2, 5125: 4, 5121: 1}[a["componentType"]]
        off = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        data = raw[off:off + size * a["count"]]
        nv = {k: v[k] for k in ("buffer", "target") if k in v}
        if i in normals:
            q = np.zeros((a["count"], 4), np.int8)
            q[:, :3] = np.round(np.frombuffer(data, np.float32).reshape(-1, 3) * 127)
            data = q.tobytes(); a["componentType"] = 5120; a["normalized"] = True; nv["byteStride"] = 4
        if i in pos:
            c, e = pos[i]; q = np.zeros((a["count"], 4), np.int16)
            q[:, :3] = np.clip(np.round((np.frombuffer(data, np.float32).reshape(-1, 3) - c) / e * 32767), -32767, 32767)
            data = q.tobytes(); a["componentType"] = 5122; a["normalized"] = True; nv["byteStride"] = 8
            a["min"], a["max"] = q[:, :3].min(0).tolist(), q[:, :3].max(0).tolist()
        a.pop("byteOffset", None); a["bufferView"] = len(nviews)
        nv["byteOffset"], nv["byteLength"] = len(out), len(data)
        out += data + b"\0" * (-len(data) % 4)
        nviews.append(nv); nacc.append(a)
    for me in g["meshes"]:
        for p in me["primitives"]:
            p["attributes"] = {k: remap[x] for k, x in p["attributes"].items()}
            p["indices"] = remap[p["indices"]]
    used = {a["bufferView"] for a in acc if "bufferView" in a}
    assert all("bufferView" in im or "uri" in im for im in g.get("images", [])) and len(used) == len(views)
    g["accessors"], g["bufferViews"] = nacc, nviews
    g["buffers"][0]["byteLength"] = len(out)
    for k in ("extensionsUsed", "extensionsRequired"):
        g[k] = sorted(set(g.get(k, [])) | {"KHR_mesh_quantization"})
    open(os.path.join(folder, g["buffers"][0]["uri"]), "wb").write(out)

mj = json.load(open(os.path.join(WEB, "models.json"), encoding="utf-8"))
keys = sys.argv[1:] or [s["key"] for s in mj]
tmp = tempfile.mkdtemp()
try:
    for k in keys:
        subprocess.run([BLENDER, "--background", os.path.join(ROOT, "Models", k, k + ".blend"), "--python",
                        os.path.join(ROOT, "blender", "web_export.py"), "--", tmp, k] + (["lite"] if k in LITE else []) + (["skip=" + ",".join(SKIP[k])] if k in SKIP else []),
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        g = json.load(open(os.path.join(tmp, k + ".gltf"), encoding="utf-8"))
        if k in PACK:
            pack(g, tmp)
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
# один лист превью (12 в ряд, порядок как в models.json) — страница грузит его вместо 160 картинок
names = [m["name"] for s in mj for m in s["models"]]
W0, H0 = 240, 187
atlas = Image.new("RGB", (W0 * 12, H0 * -(-len(names) // 12)), (232, 243, 250))
for i, n in enumerate(names):
    atlas.paste(Image.open(os.path.join(WEB, "thumb", n + ".jpg")).convert("RGB").resize((W0, H0), Image.LANCZOS), (i % 12 * W0, i // 12 * H0))
atlas.save(os.path.join(WEB, "thumb", "atlas.jpg"), quality=86)
Image.new("RGBA", (W0, H0), (0, 0, 0, 0)).save(os.path.join(WEB, "thumb", "blank.png"))
