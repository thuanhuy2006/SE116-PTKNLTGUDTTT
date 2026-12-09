"""
Render ảnh xem trước cho model Map Núi (chạy sau khi build_<tên>.py đã xuất .blend).
  blender -b <file.blend> -P render_preview.py -- <out_prefix> [game|all] [extra.glb[@x,y,z[@gócZ]] ...]
Vật ghép thêm không tính vào khung camera (camera vẫn nhắm model chính). Mesh nhập có màu đỉnh (cây cổ thụ
xuất từ Godot) được gán vật liệu màu đỉnh x vỏ cây sơn tay chiếu hộp như trong game.
Ra <out_prefix>_game.png (góc camera trong game: nhìn vào mặt trước model (+Y Blender), chúc ~42°)
và <out_prefix>_34.png (góc 3/4 Tây Nam), <out_prefix>_front.png (nhìn thẳng mặt trước).
Đèn mặt trời + trời xám xanh như Map Núi; nền mặt đất đá xám để thấy bóng.
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "//preview"
MODE = argv[1] if len(argv) > 1 else "all"
EXTRA = argv[2:]  # các .glb ghép thêm để xem chung (ví dụ boss đặt trong Đài Phong Ấn)

scene = bpy.context.scene
MAIN = {ob.name for ob in scene.objects}
BARK_TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "textures", "tree_bark_painted.png")


def _vertex_color_material(ob) -> None:
    """Vật liệu màu đỉnh (x vỏ cây chiếu hộp nếu tên mesh là Bark) – giống material của cây trong Godot."""
    mat = bpy.data.materials.new(ob.name + "_VC")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.9
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = ob.data.color_attributes[0].name
    col = attr.outputs["Color"]
    if "bark" in ob.name.lower() and os.path.exists(BARK_TEX):
        coord = nt.nodes.new("ShaderNodeTexCoord")
        mapping = nt.nodes.new("ShaderNodeMapping")
        mapping.inputs["Scale"].default_value = (0.6, 0.6, 0.4)
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(BARK_TEX)
        tex.projection = "BOX"
        tex.projection_blend = 0.3
        nt.links.new(coord.outputs["Object"], mapping.inputs["Vector"])
        nt.links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        nt.links.new(col, mix.inputs[6])
        nt.links.new(tex.outputs["Color"], mix.inputs[7])
        col = mix.outputs[2]
    nt.links.new(col, bsdf.inputs["Base Color"])
    ob.data.materials.clear()
    ob.data.materials.append(mat)


for spec in EXTRA:  # "<đường dẫn.glb>[@x,y,z[@gócZ]]" – dời / xoay vật ghép thêm (tọa độ Blender)
    parts = spec.split("@")
    path = parts[0]
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = set(bpy.data.objects) - before
    off = Vector(tuple(float(v) for v in parts[1].split(","))) if len(parts) > 1 else Vector()
    rot = math.radians(float(parts[2])) if len(parts) > 2 else 0.0
    for ob in new:
        if ob.type == "MESH" and len(ob.data.color_attributes) > 0:
            _vertex_color_material(ob)
        if ob.parent is None:
            ob.matrix_world = Matrix.Translation(off) @ Matrix.Rotation(rot, 4, "Z") @ ob.matrix_world
for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = eng
        break
    except TypeError:
        continue
scene.render.resolution_x = 1280
scene.render.resolution_y = 800
scene.render.film_transparent = False
scene.view_settings.view_transform = "AgX" if "AgX" in [i.identifier for i in scene.view_settings.bl_rna.properties["view_transform"].enum_items] else "Filmic"

# Khung bao toàn bộ mesh (bỏ qua các object ẩn render)
mins = Vector((math.inf,) * 3)
maxs = Vector((-math.inf,) * 3)
for ob in scene.objects:
    if ob.type != "MESH" or ob.hide_render or ob.name not in MAIN:
        continue
    for c in ob.bound_box:
        w = ob.matrix_world @ Vector(c)
        mins = Vector(map(min, mins, w))
        maxs = Vector(map(max, maxs, w))
center = (mins + maxs) * 0.5
size = maxs - mins
radius = max(size.x, size.y, size.z) * 0.5

# Trời + ánh sáng môi trường
world = bpy.data.worlds.new("PreviewWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
bg.inputs["Color"].default_value = (0.32, 0.38, 0.46, 1.0)
bg.inputs["Strength"].default_value = 0.9

sun_data = bpy.data.lights.new("PreviewSun", "SUN")
sun_data.energy = 3.2
sun_data.angle = math.radians(3.0)
sun = bpy.data.objects.new("PreviewSun", sun_data)
scene.collection.objects.link(sun)
sun.rotation_euler = (math.radians(48.0), 0.0, math.radians(-35.0))

# Mặt đất
bpy.ops.mesh.primitive_plane_add(size=radius * 8.0 + 40.0, location=(center.x, center.y, mins.z - 0.01))
ground = bpy.context.active_object
gm = bpy.data.materials.new("PreviewGround")
gm.use_nodes = True
gb = gm.node_tree.nodes.get("Principled BSDF")
gb.inputs["Base Color"].default_value = (0.20, 0.20, 0.21, 1.0)
gb.inputs["Roughness"].default_value = 0.95
ground.data.materials.append(gm)

cam_data = bpy.data.cameras.new("PreviewCam")
cam_data.lens = 40.0
cam = bpy.data.objects.new("PreviewCam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam


def shoot(name: str, yaw_deg: float, pitch_deg: float, dist_mul: float = 2.6) -> None:
    dist = radius * dist_mul + 2.0
    yaw = math.radians(yaw_deg)
    pitch = math.radians(pitch_deg)
    # yaw 0 = camera ở phía +Y = mặt trước model theo quy ước kit (đặt trong Godot quay 180° để mặt trước
    # nhìn về phía Nam / camera game)
    off = Vector((math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch))) * dist
    cam.location = center + off
    direction = center - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = f"{OUT}_{name}.png"
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scene.render.filepath)


shoot("game", 0.0, 42.0)
if MODE == "all":
    shoot("34", -38.0, 26.0)
    shoot("front", 0.0, 8.0, 2.3)
if MODE == "wide":
    shoot("34", -38.0, 26.0)
    shoot("wide", 0.0, 42.0, 5.5)
