import bpy
import os

blend_file = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_ruin_gate.blend"
glb_output = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_ruin_gate.glb"

if os.path.exists(blend_file):
    bpy.ops.wm.open_mainfile(filepath=blend_file)

    # Đảm bảo fallback PBR cho glTF exporter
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
        'Mat_Ancient_Bronze': {
            'Base Color': (0.68, 0.46, 0.22, 1.0),
            'Roughness': 0.42,
            'Metallic': 0.85
        },
        'Mat_Cyan_Crystal': {
            'Base Color': (0.12, 0.86, 0.82, 1.0),
            'Roughness': 0.12,
            'Metallic': 0.1,
            'Emission Color': (0.12, 0.86, 0.82, 1.0),
            'Emission Strength': 2.0
        },
        'Mat_Runic_Turquoise': {
            'Base Color': (0.18, 0.94, 0.86, 1.0),
            'Roughness': 0.22,
            'Metallic': 0.0,
            'Emission Color': (0.18, 0.94, 0.86, 1.0),
            'Emission Strength': 3.2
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

    # Chọn tất cả các object của DesertRuinGate
    bpy.ops.object.select_all(action='DESELECT')
    gate_col = bpy.data.collections.get("DesertRuinGate")
    if gate_col:
        for obj in gate_col.objects:
            obj.select_set(True)
        # Gán một object làm active
        if gate_col.objects:
            bpy.context.view_layer.objects.active = gate_col.objects[0]

    # Xuất GLB
    bpy.ops.export_scene.gltf(
        filepath=glb_output,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True
    )

    print(f"[EXPORT OK] Exported Desert Ruin Gate GLB to {glb_output}")
