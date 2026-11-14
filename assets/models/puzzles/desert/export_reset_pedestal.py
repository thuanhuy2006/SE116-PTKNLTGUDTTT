import bpy
import os

blend_file = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_reset_pedestal.blend"
glb_output = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_reset_pedestal.glb"

bpy.ops.wm.open_mainfile(filepath=blend_file)

# Xóa collection StudioStage
stage_col = bpy.data.collections.get("StudioStage")
if stage_col:
    for obj in list(stage_col.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(stage_col)

# Đảm bảo fallback PBR cho glTF exporter
pbr_configs = {
    'Mat_Sandstone_Main': {
        'Base Color': (0.80, 0.62, 0.38, 1.0),
        'Roughness': 0.82,
        'Metallic': 0.0
    },
    'Mat_Sandstone_Dark': {
        'Base Color': (0.44, 0.30, 0.17, 1.0),
        'Roughness': 0.88,
        'Metallic': 0.0
    },
    'Mat_Ancient_Bronze': {
        'Base Color': (0.68, 0.46, 0.22, 1.0),
        'Roughness': 0.38,
        'Metallic': 0.88
    },
    'Mat_Runic_Turquoise': {
        'Base Color': (0.18, 0.94, 0.86, 1.0),
        'Emission Color': (0.20, 0.95, 0.88, 1.0),
        'Emission Strength': 3.5,
        'Roughness': 0.2
    },
    'Mat_Amber_Crystal': {
        'Base Color': (0.95, 0.44, 0.06, 1.0),
        'Emission Color': (1.0, 0.48, 0.08, 1.0),
        'Emission Strength': 1.5,
        'Roughness': 0.1,
        'Metallic': 0.0
    }
}

for mat_name, props in pbr_configs.items():
    mat = bpy.data.materials.get(mat_name)
    if mat and mat.node_tree:
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            for prop_name, val in props.items():
                if prop_name in bsdf.inputs and not bsdf.inputs[prop_name].links:
                    bsdf.inputs[prop_name].default_value = val

# Chọn tất cả các object của pedestal
bpy.ops.object.select_all(action='DESELECT')
pedestal_col = bpy.data.collections.get("DesertResetPedestal")
if pedestal_col:
    for obj in pedestal_col.objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = pedestal_col.objects[0]

# Xuất GLB
bpy.ops.export_scene.gltf(
    filepath=glb_output,
    export_format='GLB',
    use_selection=True,
    export_apply=True,
    export_yup=True
)

print(f"[EXPORT OK] Exported GLB to {glb_output}")
