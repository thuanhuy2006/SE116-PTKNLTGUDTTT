"""
Script xuất toàn bộ 14 mô hình 3D trong Rail Puzzle Kit ra định dạng .glb chuẩn Godot:
1. rail_fixed_straight.glb
2. rail_fixed_corner.glb
3. rail_fixed_half.glb
4. rail_switch_day_straight.glb
5. rail_switch_day_corner.glb
6. rail_switch_day_half.glb
7. rail_switch_night_straight.glb
8. rail_switch_night_corner.glb
9. rail_switch_night_half.glb
10. pad_start_blue.glb
11. pad_station_grey.glb
12. pad_goal_red.glb
13. puzzle_ball_orb.glb
14. rail_day_night_totem.glb

Mỗi collection Col_<Name> được chọn riêng, gốc (0,0,0), xuất GLB với export_yup=True, export_apply=True.
"""

import bpy
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
BLEND_FILE = os.path.join(SCRIPT_DIR, "desert_rail_kit.blend")

# Mở file .blend nếu chưa được nạp
if not bpy.data.filepath or not os.path.exists(bpy.data.filepath):
    if os.path.exists(BLEND_FILE):
        bpy.ops.wm.open_mainfile(filepath=BLEND_FILE)
    else:
        print(f"[ERROR] Không tìm thấy file blend: {BLEND_FILE}")
        sys.exit(1)

EXPORT_ITEMS = [
    # Fixed Rails
    ("Col_Rail_Fixed_Straight",         "rail_fixed_straight.glb"),
    ("Col_Rail_Fixed_Corner",           "rail_fixed_corner.glb"),
    ("Col_Rail_Fixed_Half",             "rail_fixed_half.glb"),
    
    # Switch Day Rails
    ("Col_Rail_Switch_Day_Straight",    "rail_switch_day_straight.glb"),
    ("Col_Rail_Switch_Day_Corner",      "rail_switch_day_corner.glb"),
    ("Col_Rail_Switch_Day_Half",        "rail_switch_day_half.glb"),
    
    # Switch Night Rails
    ("Col_Rail_Switch_Night_Straight",  "rail_switch_night_straight.glb"),
    ("Col_Rail_Switch_Night_Corner",    "rail_switch_night_corner.glb"),
    ("Col_Rail_Switch_Night_Half",      "rail_switch_night_half.glb"),
    
    # Pads
    ("Col_Pad_Start_Blue",              "pad_start_blue.glb"),
    ("Col_Pad_Station_Grey",            "pad_station_grey.glb"),
    ("Col_Pad_Goal_Red",                "pad_goal_red.glb"),
    
    # Ball Orb & Totem
    ("Col_Puzzle_Ball_Orb",             "puzzle_ball_orb.glb"),
    ("Col_Rail_Day_Night_Totem",        "rail_day_night_totem.glb"),
]

print("\n==========================================")
print(f"BẮT ĐẦU XUẤT 14 TÀI NGUYÊN .GLB TỪ BLENDER")
print("==========================================")

success_count = 0

for col_name, glb_filename in EXPORT_ITEMS:
    col = bpy.data.collections.get(col_name)
    if not col:
        print(f"[FAIL] Không tìm thấy collection: {col_name}")
        continue
        
    out_path = os.path.join(SCRIPT_DIR, glb_filename)
    
    # Kích hoạt collection trong View Layer để có thể chọn object
    lc = bpy.context.view_layer.layer_collection.children.get(col_name)
    if lc:
        lc.exclude = False
        
    # Bỏ chọn tất cả
    bpy.ops.object.select_all(action='DESELECT')
    
    # Chỉ chọn các object thuộc collection cần xuất
    valid_objs = [obj for obj in col.objects if obj.type == 'MESH']
    if not valid_objs:
        print(f"[WARN] Collection {col_name} không có mesh nào!")
        if lc:
            lc.exclude = True
        continue
        
    for obj in valid_objs:
        obj.select_set(True)
        
    bpy.context.view_layer.objects.active = valid_objs[0]
    
    # Xuất GLB
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True
    )
    
    # Ẩn lại collection khỏi View Layer sau khi xuất
    if lc:
        lc.exclude = True
        
    file_size_kb = os.path.getsize(out_path) / 1024.0
    print(f"[EXPORT OK] {glb_filename:30s} -> {file_size_kb:7.1f} KB ({len(valid_objs)} mesh objects)")
    success_count += 1

print("==========================================")
print(f"XUẤT THÀNH CÔNG {success_count}/{len(EXPORT_ITEMS)} FILE .GLB")
print("==========================================")

if success_count < len(EXPORT_ITEMS):
    sys.exit(1)
