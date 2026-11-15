# Render ảnh xem trước 4 góc (front / side / top / three_quarter) cho 1 object để người dùng duyệt.
# Chạy bằng Blender headless (không ghi đè file nguồn – chỉ đọc rồi render):
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" -b --factory-startup `
#     --python .gemini/skills/build-object/scripts/render_preview.py -- <src.glb|src.blend> <out_dir> [ref_height_m=1.0]
# Đầu ra trong <out_dir>: front.png, side.png, top.png, three_quarter.png, stats.json
# Quy ước trục: Godot -Z (mặt trước) = Blender +Y sau khi import glTF; Godot +Y (lên) = Blender +Z.
import bpy
import json
import math
import os
import sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if len(argv) < 2:
    print("Usage: blender -b --python render_preview.py -- <src.glb|src.blend> <out_dir> [ref_height_m]")
    sys.exit(1)
src = os.path.abspath(argv[0])
out_dir = os.path.abspath(argv[1])
ref_h = float(argv[2]) if len(argv) > 2 else 1.0
os.makedirs(out_dir, exist_ok=True)

# 1. Nạp object (mở .blend KHÔNG lưu lại; .glb thì import vào scene rỗng)
if src.lower().endswith(".blend"):
    bpy.ops.wm.open_mainfile(filepath=src)
else:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
scene = bpy.context.scene
for ob in list(scene.objects):
    if ob.type in {"CAMERA", "LIGHT"}:
        bpy.data.objects.remove(ob, do_unlink=True)

meshes = [ob for ob in scene.objects if ob.type == "MESH" and ob.visible_get()]
if not meshes:
    print("ERROR: không tìm thấy mesh nào trong", src)
    sys.exit(2)

# 2. Thống kê: bounding box (m) + số tam giác + số vật liệu
deps = bpy.context.evaluated_depsgraph_get()
lo = Vector((math.inf,) * 3)
hi = Vector((-math.inf,) * 3)
tris = 0
mats = set()
for ob in meshes:
    for c in ob.bound_box:
        w = ob.matrix_world @ Vector(c)
        lo = Vector(map(min, lo, w))
        hi = Vector(map(max, hi, w))
    me = ob.evaluated_get(deps).to_mesh()
    tris += sum(len(p.vertices) - 2 for p in me.polygons)
    mats.update(m.name for m in ob.data.materials if m)
    ob.evaluated_get(deps).to_mesh_clear()
size = hi - lo
# Workbench hiển thị diffuse_color: lấy từ Base Color của Principled BSDF nếu có
for m in bpy.data.materials:
    nt = getattr(m, "node_tree", None)
    if nt:
        bsdf = nt.nodes.get("Principled BSDF")
        if bsdf:
            m.diffuse_color = bsdf.inputs["Base Color"].default_value

stats = {
    "source": src,
    "size_m": {"x_width": round(size.x, 3), "z_depth_godot": round(size.y, 3), "y_height_godot": round(size.z, 3)},
    "min_height_godot": round(lo.z, 3),
    "triangles": tris,
    "mesh_objects": len(meshes),
    "materials": sorted(mats),
}


# 3. Mốc tỷ lệ: hình người cao ref_h (cam) bên trái + thước kẻ 1 m (đen/trắng) phía trước
def _mat(name, rgba):
    m = bpy.data.materials.new(name)
    m.diffuse_color = rgba
    return m


ref_mat = _mat("_ref_figure", (1.0, 0.45, 0.1, 1.0))
r = max(0.12, ref_h * 0.16)
fx = lo.x - 0.6 - r
bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=ref_h - 2 * r, location=(fx, (lo.y + hi.y) * 0.5, lo.z + (ref_h - 2 * r) * 0.5 + r * 0.2))
body = bpy.context.object
bpy.ops.mesh.primitive_uv_sphere_add(radius=r * 1.1, location=(fx, (lo.y + hi.y) * 0.5, lo.z + ref_h - r * 1.1))
head = bpy.context.object
for ob in (body, head):
    ob.data.materials.append(ref_mat)

ruler_mats = [_mat("_ruler_dark", (0.05, 0.05, 0.05, 1.0)), _mat("_ruler_light", (0.95, 0.95, 0.95, 1.0))]
n_seg = max(1, math.ceil(hi.x - fx + r))
for i in range(n_seg):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(fx - r + i + 0.5, hi.y + 0.35, lo.z + 0.02))
    seg = bpy.context.object
    seg.scale = (1.0, 0.08, 0.04)
    seg.data.materials.append(ruler_mats[i % 2])

# 4. Render Workbench (nhanh, chạy được headless không cần GPU mạnh)
scene.render.engine = "BLENDER_WORKBENCH"
scene.render.resolution_x = 900
scene.render.resolution_y = 900
scene.render.film_transparent = False
sh = scene.display.shading
sh.light = "STUDIO"
sh.color_type = "TEXTURE"
sh.show_cavity = True
sh.show_shadows = True
sh.background_type = "VIEWPORT"
sh.background_color = (0.62, 0.68, 0.74)

all_lo = Vector((min(lo.x, fx - r), lo.y, lo.z))
all_hi = Vector((hi.x, hi.y + 0.45, max(hi.z, lo.z + ref_h)))
center = (all_lo + all_hi) * 0.5
extent = max((all_hi - all_lo).x, (all_hi - all_lo).y, (all_hi - all_lo).z)

cam_data = bpy.data.cameras.new("_preview_cam")
cam = bpy.data.objects.new("_preview_cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam

views = {
    "front": (Vector((0, 1, 0)), True),          # nhìn vào mặt trước (Godot -Z)
    "side": (Vector((1, 0, 0)), True),           # nhìn từ bên phải (Godot +X)
    "top": (Vector((0, 0.0001, 1)), True),       # nhìn từ trên xuống, mặt trước ở phía trên ảnh
    "three_quarter": (Vector((1, 1, 0.75)).normalized(), False),
}
for name, (dirv, ortho) in views.items():
    dist = extent * 3.0
    cam.location = center + dirv * dist
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam_data.clip_end = dist * 4.0
    if ortho:
        cam_data.type = "ORTHO"
        cam_data.ortho_scale = extent * 1.25
    else:
        cam_data.type = "PERSP"
        cam_data.lens = 50
        cam.location = center + dirv * extent * 2.6
        cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(out_dir, name + ".png")
    bpy.ops.render.render(write_still=True)

with open(os.path.join(out_dir, "stats.json"), "w", encoding="utf-8") as f:
    json.dump(stats, f, ensure_ascii=False, indent=2)
print("PREVIEW_STATS " + json.dumps(stats, ensure_ascii=False))
