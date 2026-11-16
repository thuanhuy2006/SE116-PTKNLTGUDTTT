import bpy
import math
import os

bpy.ops.wm.read_factory_settings(use_empty=True)

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 18
scene.cycles.use_denoising = True
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
scene.render.film_transparent = False

# World
world = bpy.data.worlds.new("DesertSunWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs["Color"].default_value = (0.92, 0.82, 0.68, 1.0)
    bg.inputs["Strength"].default_value = 0.55

# Sunlight (desert sun, morning golden warm)
sun_data = bpy.data.lights.new(name="DesertSun", type='SUN')
sun_data.energy = 4.5
sun_data.color = (1.0, 0.95, 0.88)
sun_data.angle = math.radians(2.0)
sun_obj = bpy.data.objects.new(name="DesertSun", object_data=sun_data)
sun_obj.rotation_euler = (math.radians(52), math.radians(18), math.radians(-35))
scene.collection.objects.link(sun_obj)

# Ground Plane (sand)
bpy.ops.mesh.primitive_plane_add(size=35, location=(0, 0, 0))
ground = bpy.context.active_object
ground.name = "DesertSandGround"
sand_mat = bpy.data.materials.new(name="DuneSand")
sand_mat.use_nodes = True
bsdf = sand_mat.node_tree.nodes.get("Principled BSDF")
if bsdf:
    bsdf.inputs["Base Color"].default_value = (0.84, 0.72, 0.52, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.92
ground.data.materials.append(sand_mat)

MODELS_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models"

def import_and_parent(filepath, empty_name, loc=(0,0,0), rot=(0,0,0)):
    if not os.path.exists(filepath):
        return None
    # Track existing objects before import
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=filepath)
    new_objs = [o for o in bpy.data.objects if o not in before]
    
    empty = bpy.data.objects.new(empty_name, None)
    scene.collection.objects.link(empty)
    
    for o in new_objs:
        if o.parent is None:
            o.parent = empty
    empty.location = loc
    empty.rotation_euler = rot
    return empty

# 1. Gate at center (0, 0, 0)
gate_path = os.path.join(MODELS_DIR, "puzzles", "desert", "desert_ruin_gate.glb")
import_and_parent(gate_path, "RuinGate_Root", loc=(0, 0, 0))

# 2. Left Pillar at (-2.55, 0, 0)
pillar_path = os.path.join(MODELS_DIR, "puzzles", "desert", "desert_ruin_pillar.glb")
import_and_parent(pillar_path, "Pillar_L_Root", loc=(-2.55, 0, 0))

# 3. Right Pillar at (2.55, 0, 0) rotated 180 deg
import_and_parent(pillar_path, "Pillar_R_Root", loc=(2.55, 0, 0), rot=(0, 0, math.pi))

# 4. Small Tent at West (-5.8, -4.8, 0) rotated -25 deg
tent_path = os.path.join(MODELS_DIR, "desert", "desert_tent_small.glb")
import_and_parent(tent_path, "Tent_Small_Root", loc=(-5.8, -4.8, 0), rot=(0, 0, math.radians(-25)))

# 5. Campfire at West (-3.6, -6.0, 0)
camp_path = os.path.join(MODELS_DIR, "desert", "desert_campfire.glb")
import_and_parent(camp_path, "Campfire_Root", loc=(-3.6, -6.0, 0))

# Camera: viewing from South looking towards the gate & outpost
cam_data = bpy.data.cameras.new("OutpostGateCam")
cam_data.lens = 30
cam_obj = bpy.data.objects.new("OutpostGateCam", cam_data)
cam_obj.location = (1.5, -18.0, 4.8)
cam_obj.rotation_euler = (math.radians(76), 0, math.radians(12))
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

OUT_PATH = r"C:\Users\thuan_fr3ixwx\.gemini\antigravity\brain\546b517f-2b33-49d0-8821-1bccf47b5dfc\north_gate_outpost_preview.png"
scene.render.filepath = OUT_PATH
bpy.ops.render.render(write_still=True)
print("Rendered successfully:", OUT_PATH)
