import bpy
import os

blend_file = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_step_block.blend"
out_1cell = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_step_block_1cell.glb"
out_2cell = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_step_block_2cell.glb"

# ==========================================
# 1. XUẤT KHỐI 1 Ô (1CELL)
# ==========================================
bpy.ops.wm.open_mainfile(filepath=blend_file)

# Xóa Stage và 2Cell
for c_name in ["StudioStage", "DesertStepBlock_2Cell"]:
    c = bpy.data.collections.get(c_name)
    if c:
        for obj in list(c.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(c)

# Dời khối 1Cell về tâm X = 0 (gốc thiết kế ở ox = -1.8)
col1 = bpy.data.collections.get("DesertStepBlock_1Cell")
if col1:
    bpy.ops.object.select_all(action='DESELECT')
    for obj in col1.objects:
        obj.location.x += 1.8
        obj.select_set(True)
    bpy.context.view_layer.objects.active = col1.objects[0]

bpy.ops.export_scene.gltf(
    filepath=out_1cell,
    export_format='GLB',
    use_selection=True,
    export_yup=True,
    export_apply=True
)
print(f"[EXPORT OK] Exported 1Cell to {out_1cell}")

# ==========================================
# 2. XUẤT KHỐI 2 Ô (2CELL)
# ==========================================
bpy.ops.wm.open_mainfile(filepath=blend_file)

for c_name in ["StudioStage", "DesertStepBlock_1Cell"]:
    c = bpy.data.collections.get(c_name)
    if c:
        for obj in list(c.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(c)

# Dời khối 2Cell về tâm X = 0 (gốc thiết kế ở ox = +1.8)
col2 = bpy.data.collections.get("DesertStepBlock_2Cell")
if col2:
    bpy.ops.object.select_all(action='DESELECT')
    for obj in col2.objects:
        obj.location.x -= 1.8
        obj.select_set(True)
    bpy.context.view_layer.objects.active = col2.objects[0]

bpy.ops.export_scene.gltf(
    filepath=out_2cell,
    export_format='GLB',
    use_selection=True,
    export_yup=True,
    export_apply=True
)
print(f"[EXPORT OK] Exported 2Cell to {out_2cell}")
