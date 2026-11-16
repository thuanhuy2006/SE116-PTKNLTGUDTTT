import bpy
import os

blend_file = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_obstacle_block.blend"
glb_output = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_obstacle_block.glb"

if os.path.exists(blend_file):
    bpy.ops.wm.open_mainfile(filepath=blend_file)

    pbr_configs = {
        'Mat_Sandstone_Main': {
            'Base Color': (0.80, 0.62, 0.38, 1.0),
            'Roughness': 0.88,
            'Metallic': 0.0
        },
        'Mat_Sandstone_Dark': {
            'Base Color': (0.44, 0.30, 0.17, 1.0),
            'Roughness': 0.92,
            'Metallic': 0.0
        },
        'Mat_Dune_Sand': {
            'Base Color': (0.86, 0.72, 0.46, 1.0),
            'Roughness': 0.95,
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

    bpy.ops.object.select_all(action='DESELECT')
    block_col = bpy.data.collections.get("DesertObstacleBlock")
    if block_col:
        for obj in block_col.objects:
            obj.select_set(True)
        if block_col.objects:
            bpy.context.view_layer.objects.active = block_col.objects[0]

    bpy.ops.export_scene.gltf(
        filepath=glb_output,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True
    )

    print(f"[EXPORT OK] Exported Desert Obstacle Block GLB to {glb_output}")
