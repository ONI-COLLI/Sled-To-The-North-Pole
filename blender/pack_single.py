# Собирает web/ в один файл share/Sled_Models_Viewer.html (открывается двойным кликом).
# Запуск из корня проекта: python blender/pack_single.py
import json, base64, os

def uri(p):
    return "data:image/jpeg;base64," + base64.b64encode(open(p, "rb").read()).decode()

os.chdir("web")
models = json.load(open("models.json", encoding="utf-8"))
E = {"models.json": models, "thumb": {}}
for s in models:
    g = json.load(open(s["key"] + ".json", encoding="utf-8"))
    for im in g.get("images", []):
        if "uri" in im and not im["uri"].startswith("data:"):
            im["uri"] = uri(im["uri"])
    E[s["key"] + ".json"] = g
    for m in s["models"]:
        E["thumb"][m["name"]] = uri("thumb/" + m["name"] + ".jpg")
html = open("index.html", encoding="utf-8").read()
rep = [
    ("fetch('models.json').then(r => r.json())", "Promise.resolve(EMBED['models.json'])"),
    ("const getJson = async (url, k) => {",
     "const getJson = async (url, k) => { if (EMBED[url]) { await new Promise(r => setTimeout(r, 0)); got[k] = tot[k] = 1; prog(); return JSON.parse(JSON.stringify(EMBED[url])); }"),
    ("src=\"thumb/' + esc(m.name) + '.jpg\"", "src=\"' + EMBED.thumb[m.name] + '\""),
    ("<script src=\"https://cdn.jsdelivr.net/npm/three@0.147.0/build/three.min.js\">",
     "<script>window.EMBED=" + json.dumps(E, separators=(",", ":")).replace("</", "<\\/") +
     ";</script>\n<script src=\"https://cdn.jsdelivr.net/npm/three@0.147.0/build/three.min.js\">"),
]
for a, b in rep:
    assert html.count(a) == 1, a
    html = html.replace(a, b)
os.makedirs("../share", exist_ok=True)
out = "../share/Sled_Models_Viewer.html"
open(out, "w", encoding="utf-8").write(html)
print(round(os.path.getsize(out) / 1e6, 1), "MB")
