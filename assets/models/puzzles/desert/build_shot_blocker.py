"""
Script chính dựng Model 4: DesertShotBlocker (Cột cự thạch sa thạch cao chắn đạn 2.0m x 3.5m x 2.0m).
Tạo hình trụ cự thạch sa thạch tự nhiên vươn cao (Tall Monolithic Sandstone Spire):
- Thân thon dần lên đỉnh nhọn 3.5m (asymmetrical rock pinnacle)
- Các diện vách đá chém vát góc cạnh sắc sảo (Planar Chisel Cleavages)
- Vết nứt vỉa trầm tích sa mạc ngang (Sedimentary Strata)
- Mặt tiếp đất vững chãi phẳng tại Z = 0
- Khổ 1.84m x 1.84m tại chân đế, cao 3.50m (lọt gọn an toàn trong ô lưới 2.0m, chắn toàn bộ tầm bắn thẳng)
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

def create_desert_shot_spire(collection, name="DesertShotBlocker", location=(0,0,0), rot_z=0.0):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)

    bm = bmesh.new()
    
    # Khối hộp nền 1.84m x 1.84m x 3.50m
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= 1.84
        v.co.y *= 1.84
        v.co.z *= 3.50
        v.co.z += 3.50 * 0.5  # Base chạm đất tại Z = 0

    # Độ thon tự nhiên theo phương thẳng đứng (tapering upwards)
    for v in bm.verts:
        if v.co.z > 0.8:
            t = (v.co.z - 0.8) / 2.7
            scale_fac = 1.0 - t * 0.40  # Đỉnh thon còn ~60% kích thước chân đế
            v.co.x *= scale_fac
            v.co.y *= scale_fac

    # Các mặt chém vát địa chất (Bisect cuts) tạo hình chóp cự thạch vươn cao
    spire_cuts = [
        # 1. Chém vát đỉnh nhọn bất đối xứng (Pinnacle shear từ Tây Nam lên Đông Bắc)
        (Vector((0.2, 0.1, 3.25)), Vector((0.35, 0.25, 0.90))),
        # 2. Vát sườn đỉnh phía Tây Bắc
        (Vector((-0.35, 0.35, 3.10)), Vector((-0.60, 0.60, 0.52))),
        # 3. Vát sườn đỉnh phía Đông Nam
        (Vector((0.40, -0.35, 2.95)), Vector((0.65, -0.55, 0.50))),
        # 4. Vách chém đứng sườn phía Đông (+X) chạy từ Z=1.2 đến 3.2m
        (Vector((0.72, 0.05, 2.1)), Vector((0.88, 0.12, 0.15))),
        # 5. Vách chém đứng sườn phía Tây (-X) chạy từ Z=1.0 đến 3.0m
        (Vector((-0.72, -0.05, 2.0)), Vector((-0.88, -0.15, 0.18))),
        # 6. Chém góc chân tháp Đông Bắc (+X, +Y, thấp)
        (Vector((0.68, 0.65, 1.4)), Vector((0.70, 0.65, 0.35))),
        # 7. Chém góc chân tháp Tây Nam (-X, -Y, thấp)
        (Vector((-0.70, -0.66, 1.3)), Vector((-0.68, -0.65, 0.38))),
        # 8. Vết đứt gãy sườn Nam (-Y)
        (Vector((0.08, -0.74, 1.8)), Vector((0.15, -0.88, 0.22))),
        # 9. Vết đứt gãy sườn Bắc (+Y)
        (Vector((-0.08, 0.74, 2.2)), Vector((-0.18, 0.88, 0.25))),
    ]

    for pt, norm in spire_cuts:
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

    # 2 Vỉa tầng trầm tích ngang sa mạc (Sedimentary strata cuts tại Z=1.2m và Z=2.3m)
    for strata_z, tilt in [(1.20, (0.04, -0.02, 1.0)), (2.35, (-0.03, 0.04, 1.0))]:
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(
            bm,
            geom=geom,
            plane_co=Vector((0, 0, strata_z)),
            plane_no=Vector(tilt).normalized(),
            clear_inner=False,
            clear_outer=False
        )

    # Subdivide Simple để tăng mật độ lưới mà giữ nguyên diện phẳng vách đá
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)

    # Thêm độ gồ ghề vi mô phong hóa tự nhiên dọc theo chiều cao
    for v in bm.verts:
        if v.co.z <= 0.06:
            v.co.z = 0.0
            continue
        
        pos_scale = v.co * 1.5
        noise_val = mathutils.noise.fractal(pos_scale, 2.0, 3, 3)
        turb_val = mathutils.noise.turbulence(pos_scale * 2.4, 3, False)
        disp = (noise_val * 0.065 + (turb_val - 0.5) * 0.045)
        
        v.co += v.normal * disp
        
        # Bó gọn chuẩn trong khổ ô lưới 2.0m và chiều cao 3.5m
        v.co.x = max(-0.93, min(0.93, v.co.x))
        v.co.y = max(-0.93, min(0.93, v.co.y))
        v.co.z = max(0.0, min(3.52, v.co.z))

    bm.to_mesh(mesh)
    bm.free()

    bpy.context.view_layer.objects.active = obj
    obj.location = location

    # Decimate Collapse để tạo các facet vách đá sắc sảo
    mod_dec = obj.modifiers.new("Decimate", 'DECIMATE')
    mod_dec.decimate_type = 'COLLAPSE'
    mod_dec.ratio = 0.55
    bpy.ops.object.modifier_apply(modifier="Decimate")

    # UV Mapping & Đáy phẳng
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
            loop[uv_layer].uv = (u * 0.4, v * 0.4)

    bm2.to_mesh(obj.data)
    bm2.free()

    obj.data.materials.append(mats["main"])

    # Flat Shading
    for p in obj.data.polygons:
        p.use_smooth = False

    if rot_z != 0.0:
        obj.rotation_euler.z = rot_z

    return obj

col_spire = bpy.data.collections.new("DesertShotBlocker")
scene.collection.children.link(col_spire)

spire_main = create_desert_shot_spire(col_spire, "NaturalShotSpire", location=(0,0,0))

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
cam.lens = 45.0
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
output_blend = os.path.join(output_dir, "desert_shot_blocker.blend")

# 1. Render Toàn cảnh Trụ cự thạch vươn cao 3.5m (Isometric 3/4)
setup_camera(cam_obj, (-5.5, -6.5, 4.5), (0.0, 0.0, 1.75))
scene.render.filepath = os.path.join(output_renders_dir, "shot_blocker_render_overview.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered overview to {scene.render.filepath}")

# 2. Render Cận cảnh Đỉnh tháp & Thớ nứt trầm tích
setup_camera(cam_obj, (1.8, -2.5, 3.6), (0.1, -0.1, 2.5))
scene.render.filepath = os.path.join(output_renders_dir, "shot_blocker_render_closeup_spire.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered closeup to {scene.render.filepath}")

# 3. Render Cặp trụ đặt tại Tầng 3 (DuneShotBlocker_1 và 2 với góc xoay 0° và 120°)
col_duo = bpy.data.collections.new("TempDuoArena")
scene.collection.children.link(col_duo)
spire2 = create_desert_shot_spire(col_duo, "NaturalShotSpire2", location=(0.0, -2.4, 0), rot_z=math.radians(120))

setup_camera(cam_obj, (-6.8, -4.5, 4.8), (0.0, -1.2, 1.75))
scene.render.filepath = os.path.join(output_renders_dir, "shot_blocker_render_duo_arena.png")
bpy.ops.render.render(write_still=True)
print(f"[OK] Rendered duo arena to {scene.render.filepath}")

for obj in list(col_duo.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
bpy.data.collections.remove(col_duo)

bpy.ops.wm.save_as_mainfile(filepath=output_blend)
print(f"[OK] Saved .blend to: {output_blend}")
print("[NATURAL DESERT SHOT SPIRE COMPLETE]")
