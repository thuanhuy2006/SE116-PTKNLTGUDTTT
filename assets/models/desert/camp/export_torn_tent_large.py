"""
Script xuất GLB cho Model 1: TornTentLarge (Lều Du Mục Lớn Sa Mạc).
- Mở desert_tent_large.blend
- Xóa các đối tượng phụ trợ render (GroundSand, Lights, Camera)
- Xuất toàn bộ mesh của lều ra desert_tent_large.glb với chuẩn Y-up, vật liệu PBR nhúng.
"""

import bpy
import os
import shutil

blend_file = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp\desert_tent_large.blend"
glb_dest1 = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp\desert_tent_large.glb"
glb_dest2 = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\desert_tent_large.glb"

print(f"Loading {blend_file}...")
bpy.ops.wm.open_mainfile(filepath=blend_file)

# Xóa các đối tượng hỗ trợ render
for obj_name in ["GroundSand", "DesertSun", "SkyFill", "TentInteriorWarmth", "RenderCamera"]:
    obj = bpy.data.objects.get(obj_name)
    if obj:
        bpy.data.objects.remove(obj, do_unlink=True)
        print(f"Removed helper: {obj_name}")

# Chọn toàn bộ mesh còn lại thuộc lều
bpy.ops.object.select_all(action='DESELECT')
tent_mesh_names = [
    "TentStrawMat",
    "TentFrame",
    "TentStakes",
    "TentRopes",
    "TentCanopy",
    "TentPennants",
    "TentWalls"
]

selected_count = 0
for name in tent_mesh_names:
    obj = bpy.data.objects.get(name)
    if obj:
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        selected_count += 1
        print(f"Selected: {name}")

print(f"Total tent parts selected: {selected_count}")

# Xuất file GLB
os.makedirs(os.path.dirname(glb_dest1), exist_ok=True)
os.makedirs(os.path.dirname(glb_dest2), exist_ok=True)

bpy.ops.export_scene.gltf(
    filepath=glb_dest1,
    export_format='GLB',
    use_selection=True,
    export_apply=True,
    export_yup=True
)

print(f"[OK] Exported GLB to {glb_dest1}")

# Copy sang thư mục đích desert/
shutil.copy2(glb_dest1, glb_dest2)
print(f"[OK] Copied GLB to {glb_dest2}")
