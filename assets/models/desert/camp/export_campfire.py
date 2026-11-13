"""
Script xuất GLB cho Model 3: DesertExtinguishedCampfire (Lửa Trại Tàn).
- Mở desert_campfire.blend
- Xóa các đối tượng phụ trợ render (SandGround, SunDesert, SkyFill, CampfireCamera)
- Chọn và xuất toàn bộ các bộ phận của lửa trại ra desert_campfire.glb với chuẩn Y-up, PBR nhúng.
"""

import bpy
import os
import shutil

blend_file = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp\desert_campfire.blend"
glb_dest1 = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp\desert_campfire.glb"
glb_dest2 = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\desert_campfire.glb"

print(f"Loading {blend_file}...")
bpy.ops.wm.open_mainfile(filepath=blend_file)

helpers = ["SandGround", "SunDesert", "SkyFill", "CampfireCamera"]
for name in helpers:
    obj = bpy.data.objects.get(name)
    if obj:
        bpy.data.objects.remove(obj, do_unlink=True)
        print(f"Removed helper: {name}")

bpy.ops.object.select_all(action='DESELECT')

selected_count = 0
for obj in bpy.data.objects:
    if obj.name.startswith("Campfire_"):
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        selected_count += 1
        print(f"Selected: {obj.name}")

print(f"Total campfire parts selected: {selected_count}")

os.makedirs(os.path.dirname(glb_dest1), exist_ok=True)
os.makedirs(os.path.dirname(glb_dest2), exist_ok=True)

bpy.ops.export_scene.gltf(
    filepath=glb_dest1,
    export_format='GLB',
    use_selection=True,
    export_apply=True,
    export_yup=True
)

shutil.copyfile(glb_dest1, glb_dest2)
print(f"[OK] Đã xuất GLB thành công ra {glb_dest1} và copy sang {glb_dest2}")
