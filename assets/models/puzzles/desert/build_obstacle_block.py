"""
Script chính dựng Model 3: DesertObstacleBlock (Khối vật cản ô lưới phế tích sa mạc).
Tạo hình tảng đá cự thạch sa thạch tự nhiên gồ ghề (Natural Rugged Desert Rock Boulder):
- Các mặt vỡ địa chất chém vát sắc cạnh (Planar Chisel Cleavage)
- Vết nứt vỉa trầm tích sa mạc (Sedimentary Strata)
- Mặt tiếp đất vững chãi phẳng tại Z = 0
- Khổ 1.84m x 1.84m x 1.88m (lọt gọn an toàn trong ô lưới 2x2m Sokoban)
"""

import bpy
import bmesh
import math
import os
import mathutils
from mathutils import Vector, Euler, Matrix

bpy.ops.wm.read_factory_settings(use_empty=True)

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 18
scene.cycles.use_denoising = True
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
scene.render.film_transparent = False

world = bpy.data.worlds.new("DesertWorld")
scene.world = world
world.use_nodes = True
bg_node = world.node_tree.nodes.get("Background")
if bg_node:
    bg_node.inputs["Color"].default_value = (0.07, 0.06, 0.045, 1.0)
    bg_node.inputs["Strength"].default_value = 0.6

TEX_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\textures"

def create_materials():
    materials = {}
    tex_main_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_sandstone_main.png"))
    tex_dark_img = bpy.data.images.load(filepath=os.path.join(TEX_DIR, "tex_sandstone_dark.png"))

    mat_main = bpy.data.materials.new(name="Mat_Sandstone_Main")
    mat_main.use_nodes = True
    bsdf_m = mat_main.node_tree.nodes.get("Principled BSDF")
    bsdf_m.inputs["Roughness"].default_value = 0.88
    bsdf_m.inputs["Metallic"].default_value = 0.0
    bsdf_m.inputs["Base Color"].default_value = (0.80, 0.62, 0.38, 1.0)
    tex_node_m = mat_main.node_tree.nodes.new('ShaderNodeTexImage')
    tex_node_m.image = tex_main_img
    mat_main.node_tree.links.new(tex_node_m.outputs['Color'], bsdf_m.inputs['Base Color'])
    materials["main"] = mat_main

    mat_dark = bpy.data.materials.new(name="Mat_Sandstone_Dark")
    mat_dark.use_nodes = True
    bsdf_d = mat_dark.node_tree.nodes.get("Principled BSDF")
    bsdf_d.inputs["Roughness"].default_value = 0.94
    bsdf_d.inputs["Metallic"].default_value = 0.0
    bsdf_d.inputs["Base Color"].default_value = (0.44, 0.30, 0.17, 1.0)
    tex_node_d = mat_dark.node_tree.nodes.new('ShaderNodeTexImage')
    tex_node_d.image = tex_dark_img
    mat_dark.node_tree.links.new(tex_node_d.outputs['Color'], bsdf_d.inputs['Base Color'])
    materials["dark"] = mat_dark

    return materials

mats = create_materials()

def create_natural_desert_rock(collection, name="DesertObstacleBlock", location=(0,0,0), rot_z=0.0):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)

    bm = bmesh.new()
    
    # Khối hộp nền 1.84 x 1.84 x 1.88m
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= 1.84
        v.co.y *= 1.84
        v.co.z *= 1.88
        v.co.z += 1.88 * 0.5  # Base chạm đất tại Z = 0

    # Các mặt cắt chém vát góc (Planar cleavages)
    chisel_cuts = [
        # Mặt vát góc lớn Đông Bắc (+X, +Y)
        (Vector((0.62, 0.58, 1.65)), Vector((0.70, 0.60, 0.50))),
        # Mặt chém góc Tây Bắc (-X, +Y)
        (Vector((-0.65, 0.60, 1.55)), Vector((-0.65, 0.65, 0.45))),
        # Mặt chém góc Tây Nam (-X, -Y)
        (Vector((-0.68, -0.62, 1.48)), Vector((-0.70, -0.60, 0.48))),
        # Mặt chém góc Đông Nam (+X, -Y)
        (Vector((0.66, -0.64, 1.60)), Vector((0.60, -0.70, 0.50))),
        # Vát dốc đỉnh từ Tây sang Đông
        (Vector((0.0, 0.15, 1.80)), Vector((0.15, -0.20, 0.95))),
        # Vách vát sườn phía Đông (+X)
        (Vector((0.86, 0.05, 0.95)), Vector((0.85, 0.10, 0.20))),
        # Vách vát sườn phía Tây (-X)
        (Vector((-0.86, -0.05, 0.90)), Vector((-0.85, -0.15, 0.22))),
        # Vết đứt gãy sườn Nam (-Y)
        (Vector((0.10, -0.86, 1.05)), Vector((0.18, -0.85, 0.28))),
        # Vết đứt gãy sườn Bắc (+Y)
        (Vector((-0.10, 0.86, 1.15)), Vector((-0.15, 0.85, 0.32))),
    ]

    for pt, norm in chisel_cuts:
        norm = norm.normalized()
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        res = bmesh.ops.bisect_plane(
            bm,
            geom=geom,
            plane_co=pt,
            plane_no=norm,
            clear_inner=False,
            clear_outer=True
        )
        cut_edges = [e for e in res['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
        if cut_edges:
            try:
                bmesh.ops.edgenet_fill(bm, edges=cut_edges)
            except Exception:
                pass

    # Tầng trầm tích ngang sa mạc (Sedimentary strata cut)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(
        bm,
        geom=geom,
        plane_co=Vector((0, 0, 0.95)),
        plane_no=Vector((0.05, -0.02, 1.0)).normalized(),
        clear_inner=False,
        clear_outer=False
    )

    # Subdivide Simple (chia lưới mà không làm cong phồng cạnh sắc)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)

    # Thêm độ gồ ghề vi mô phong hóa tự nhiên
    for v in bm.verts:
        if v.co.z <= 0.06:
            v.co.z = 0.0
            continue
        
        pos_scale = v.co * 1.6
        noise_val = mathutils.noise.fractal(pos_scale, 2.0, 3, 3)
        turb_val = mathutils.noise.turbulence(pos_scale * 2.5, 3, False)
        disp = (noise_val * 0.065 + (turb_val - 0.5) * 0.045)
        
        v.co += v.normal * disp
        
        # Bó gọn chuẩn trong ô lưới Sokoban 1.90m
        v.co.x = max(-0.93, min(0.93, v.co.x))
        v.co.y = max(-0.93, min(0.93, v.co.y))
        v.co.z = max(0.0, min(1.92, v.co.z))

    bm.to_mesh(mesh)
    bm.free()

    bpy.context.view_layer.objects.active = obj
    obj.location = location

    # Decimate Collapse nhẹ để chốt các diện vách đá phẳng sắc sảo
    mod_dec = obj.modifiers.new("Decimate", 'DECIMATE')
    mod_dec.decimate_type = 'COLLAPSE'
    mod_dec.ratio = 0.58
    bpy.ops.object.modifier_apply(modifier="Decimate")

    # Box UV Mapping & Phẳng đáy
    bm2 = bmesh.new()
    bm2.from_mesh(obj.data)

    min_z = min(v.co.z for v in bm2.verts)
    for v in bm2.verts:
        v.co.z -= min_z
        if v.co.z < 0.06:
            v.co.z = 0.0

    uv_layer = bm2.loops.layers.uv.new("UVMap")
    for face in bm2.faces:
        norm = face.normal
        ax, ay, az = abs(norm.x), abs(norm.y), abs(norm.z)
        for loop in face.loops:
            co = loop.vert.co
            if ax >= ay and ax >= az:
                u, v = co.y, co.z
            elif ay >= ax and ay >= az:
                u, v = co.x, co.z
            else:
                u, v = co.x, co.y
            loop[uv_layer].uv = (u * 0.5, v * 0.5)

    bm2.to_mesh(obj.data)
    bm2.free()

    obj.data.materials.append(mats["main"])

    # Flat Shading
    for p in obj.data.polygons:
        p.use_smooth = False

    if rot_z != 0.0:
        obj.rotation_euler.z = rot_z

    return obj

col_obs = bpy.data.collections.new("DesertObstacleBlock")
scene.collection.children.link(col_obs)

boulder_main = create_natural_desert_rock(col_obs, "NaturalObstacleBlock", location=(0,0,0))

# Ánh sáng sa mạc
lamp_sun = bpy.data.lights.new(name="DesertSun", type='SUN')
lamp_sun.color = (1.0, 0.93, 0.82)
lamp_sun.energy = 4.5
lamp_sun.angle = math.radians(4.0)
obj_sun = bpy.data.objects.new("DesertSun", lamp_sun)
scene.collection.objects.link(obj_sun)
obj_sun.rotation_euler = Euler((math.radians(52), math.radians(20), math.radians(-35)), 'XYZ')

lamp_fill = bpy.data.lights.new(name="SkyFill", type='SUN')
lamp_fill.color = (0.65, 0.78, 0.95)
lamp_fill.energy = 0.9
obj_fill = bpy.data.objects.new("SkyFill", lamp_fill)
scene.collection.objects.link(obj_fill)
obj_fill.rotation_euler = Euler((math.radians(-40), 0, math.radians(130)), 'XYZ')

cam = bpy.data.cameras.new("RenderCamera")
cam.lens = 42.0
cam_obj = bpy.data.objects.new("RenderCamera", cam)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

def setup_camera(cam_obj, eye_pos, target_pos):
    cam_obj.location = eye_pos
    direction = Vector(target_pos) - Vector(eye_pos)
    rot_quat = direction.to_track_quat('-Z', 'Y')
    cam_obj.rotation_mode = 'QUATERNION'
    cam_obj.rotation_quaternion = rot_quat

output_dir = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert"
output_renders_dir = os.path.join(output_dir, "renders")
os.makedirs(output_renders_dir, exist_ok=True)
output_blend = os.path.join(output_dir, "desert_obstacle_block.blend")

# 1. Render Toàn cảnh Isometric 3/4
setup_camera(cam_obj, (-3.8, -4.5, 3.2), (0.0, 0.0, 0.95))
scene.render.filepath = os.path.join(output_renders_dir, "obstacle_block_render_overview.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered overview to {scene.render.filepath}")

# 2. Render Cận cảnh diện vách đá gồ ghề
setup_camera(cam_obj, (1.8, -2.4, 2.2), (0.2, -0.2, 1.1))
scene.render.filepath = os.path.join(output_renders_dir, "obstacle_block_render_closeup_fissure.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered closeup to {scene.render.filepath}")

# 3. Render Mô phỏng 2 Khối đặt cạnh nhau trong ô lưới giải đố (xoay 0 độ và xoay 110 độ)
col_duo = bpy.data.collections.new("TempDuoArena")
scene.collection.children.link(col_duo)
boulder2 = create_natural_desert_rock(col_duo, "NaturalBlocker2", location=(2.4, 0.0, 0), rot_z=math.radians(110))

setup_camera(cam_obj, (-1.5, -6.8, 4.2), (1.2, 0.0, 0.95))
scene.render.filepath = os.path.join(output_renders_dir, "obstacle_block_render_duo_grid.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered duo grid to {scene.render.filepath}")

for obj in list(col_duo.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
bpy.data.collections.remove(col_duo)

bpy.ops.wm.save_as_mainfile(filepath=output_blend)
print(f"[OK] Saved .blend to: {output_blend}")
print("[NATURAL RUGGED DESERT ROCK COMPLETE]")
