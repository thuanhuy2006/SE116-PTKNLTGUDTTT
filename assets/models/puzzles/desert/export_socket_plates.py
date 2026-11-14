import bpy
import os

blend_file = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_socket_plate.blend"
out_1cell = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_socket_plate_1cell.glb"
out_2cell = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_socket_plate_2cell.glb"

# 1. Xuất 1Cell
bpy.ops.wm.open_mainfile(filepath=blend_file)
for c_name in ["StudioStage", "DesertSocketPlate_2Cell"]:
    c = bpy.data.collections.get(c_name)
    if c:
        for obj in list(c.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(c)

col1 = bpy.data.collections.get("DesertSocketPlate_1Cell")
if col1:
    bpy.ops.object.select_all(action='DESELECT')
    for obj in col1.objects:
        obj.location.x += 2.0
        obj.select_set(True)
    bpy.context.view_layer.objects.active = col1.objects[0]

bpy.ops.export_scene.gltf(
    filepath=out_1cell,
    export_format='GLB',
    use_selection=True,
    export_yup=True,
    export_apply=True
)
print(f"[EXPORT OK] Exported Socket 1Cell to {out_1cell}")

# 2. Xuất 2Cell
bpy.ops.wm.open_mainfile(filepath=blend_file)
for c_name in ["StudioStage", "DesertSocketPlate_1Cell"]:
    c = bpy.data.collections.get(c_name)
    if c:
        for obj in list(c.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(c)

col2 = bpy.data.collections.get("DesertSocketPlate_2Cell")
if col2:
    bpy.ops.object.select_all(action='DESELECT')
    for obj in col2.objects:
        obj.location.x -= 2.0
        obj.select_set(True)
    bpy.context.view_layer.objects.active = col2.objects[0]

bpy.ops.export_scene.gltf(
    filepath=out_2cell,
    export_format='GLB',
    use_selection=True,
    export_yup=True,
    export_apply=True
)
print(f"[EXPORT OK] Exported Socket 2Cell to {out_2cell}")
