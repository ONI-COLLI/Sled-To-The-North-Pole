# Кольцо воронки смерча: усечённый конус, верх в K раз шире низа. Кольца, каждое в K раз больше прежнего, складываются в воронку.
# blender --background --factory-startup --python blender/vfx_funnel.py -- картинка.png
import bpy, math, sys, os
K, SEG, ROWS, OVER = 1.28, 28, 5, 1.75
os.makedirs('Models/Vfx', exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
v, f, uv = [], [], []
for j in range(ROWS + 1):
    t = j / ROWS * OVER; r = K ** t
    for i in range(SEG + 1): a = i / SEG * math.tau; v.append((math.cos(a) * r, math.sin(a) * r, (K ** t - 1) / (K - 1))); uv.append((i / SEG, j / ROWS))
for j in range(ROWS):
    for i in range(SEG): a = j * (SEG + 1) + i; f.append((a, a + 1, a + SEG + 2, a + SEG + 1))
me = bpy.data.meshes.new('FunnelRing'); me.from_pydata(v, [], f); me.update()
l = me.uv_layers.new(name='UVMap')
for p in me.polygons:
    p.use_smooth = True
    for k in p.loop_indices: l.data[k].uv = uv[me.loops[k].vertex_index]
ob = bpy.data.objects.new('FunnelRing', me); bpy.context.scene.collection.objects.link(ob)
m = bpy.data.materials.new('F'); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = 1
im = nt.nodes.new('ShaderNodeTexImage'); im.image = bpy.data.images.load(os.path.abspath('assets/vfx/funnel.png'))
nt.links.new(im.outputs['Color'], b.inputs['Base Color']); nt.links.new(im.outputs['Alpha'], b.inputs['Alpha']); me.materials.append(m)
ob.select_set(True); bpy.context.view_layer.objects.active = ob
print('tris', sum(len(p.vertices) - 2 for p in me.polygons))
bpy.ops.export_scene.fbx(filepath=os.path.abspath('Models/Vfx/FunnelRing.fbx'), use_selection=True, apply_scale_options='FBX_SCALE_ALL', path_mode='STRIP', add_leaf_bones=False)
# проба: девять колец
z, s = 0, 1
for i in range(9):
    for sc, rot in ((1, i * 1.3), (0.8, i * 2.1)):
        o = ob.copy(); bpy.context.scene.collection.objects.link(o); o.scale = (s * sc * 0.9, s * sc * 0.9, s); o.location = (math.sin(i * 0.7) * s * 0.35, 0, z); o.rotation_euler.z = rot
    z += s; s *= K
ob.hide_render = True
w = bpy.data.worlds.new('W'); bpy.context.scene.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.35, 0.45, 0.6, 1)
su = bpy.data.objects.new('S', bpy.data.lights.new('S', 'SUN')); su.data.energy = 3; su.rotation_euler = (0.7, 0.5, 0); bpy.context.scene.collection.objects.link(su)
c = bpy.data.objects.new('C', bpy.data.cameras.new('C')); bpy.context.scene.collection.objects.link(c); bpy.context.scene.camera = c
c.location = (0, -z * 1.7, z * 0.35); c.rotation_euler = (math.radians(95), 0, 0); c.data.clip_end = 999
R = bpy.context.scene.render; R.resolution_x = 700; R.resolution_y = 800; R.filepath = sys.argv[-1]
eng = [e.identifier for e in R.bl_rna.properties['engine'].enum_items]; R.engine = 'BLENDER_EEVEE_NEXT' if 'BLENDER_EEVEE_NEXT' in eng else 'BLENDER_EEVEE'
bpy.ops.render.render(write_still=True)
