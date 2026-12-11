"""Giảm tam giác Rồng Gió (chiêu R Quạt, 12/2026): WindDragon_Fly.glb có 326.890 tam giác
→ bản nhẹ dùng trong game; giữ nguyên xương, hoạt ảnh, vật liệu, ảnh.
Chạy: blender -b --factory-startup -P tools/blender/reduce_wind_dragon.py -- <WindDragon_Fly.glb> <ra.glb> <số tam giác>
"""
import bpy, sys
src, out, want = sys.argv[sys.argv.index('--') + 1:][:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
for o in [o for o in bpy.data.objects if o.type == 'MESH']:
    if not any(m.type == 'ARMATURE' for m in o.modifiers):   # khối phụ của bộ nhập glTF (hình xương)
        print('bỏ', o.name); bpy.data.objects.remove(o); continue
    bpy.context.view_layer.objects.active = o
    for x in bpy.data.objects: x.select_set(x is o)
    n0 = sum(len(p.vertices) - 2 for p in o.data.polygons)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.remove_doubles(threshold=0.0001); bpy.ops.object.mode_set(mode='OBJECT')
    d = o.modifiers.new('d', 'DECIMATE'); d.ratio = float(want) / n0
    while o.modifiers[0] != d: bpy.ops.object.modifier_move_up(modifier='d')
    bpy.ops.object.modifier_apply(modifier='d')
    print(o.name, n0, '→', sum(len(p.vertices) - 2 for p in o.data.polygons), 'đỉnh', len(o.data.vertices), [m.name for m in o.data.materials])
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animations=True, export_yup=True, export_tangents=False)
