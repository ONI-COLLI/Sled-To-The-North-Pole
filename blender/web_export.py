# Выгрузка раздела в glTF для сайта-просмотрщика.
# Запуск: blender --background <Раздел.blend> --python web_export.py -- <папка web> <Раздел>
# Каждая модель — пустой узел с именем модели, внутри её меши (и скелет с анимацией, если есть).
import bpy, os, sys
argv = sys.argv[sys.argv.index("--") + 1:]
OUT, SECTION = os.path.abspath(argv[0]), argv[1]
os.makedirs(OUT, exist_ok=True)

SKIP = set(next((a[5:].split(",") for a in argv if a.startswith("skip=")), []))   # skip=A,B: модели, которых нет на сайте
for ob in list(bpy.data.objects):
    if ob.type in {'CAMERA', 'LIGHT'} or ob.name == "Ground" or ob.name.split("_", 1)[0] in SKIP:
        bpy.data.objects.remove(ob, do_unlink=True)

scene = bpy.context.scene
roots = {}
for ob in list(scene.objects):
    if ob.parent is not None or ob.type not in {'MESH', 'ARMATURE'}:
        continue
    model = ob.name.split("_", 1)[0]
    if model not in roots:
        e = bpy.data.objects.new(model, None)
        scene.collection.objects.link(e)
        roots[model] = e
    ob.parent = roots[model]

bpy.ops.export_scene.gltf(
    filepath=os.path.join(OUT, SECTION + ".gltf"),
    export_format='GLTF_SEPARATE', export_texture_dir="tex", export_image_format='JPEG',
    export_yup=True, export_apply=False, export_animations=True, export_animation_mode='ACTIONS',
    export_skins=True, export_materials='EXPORT', use_visible=False,
    export_normals="lite" not in argv)      # lite: без нормалей — файл в разы меньше, грани плоские
print("WEB EXPORT", SECTION, len(roots))
