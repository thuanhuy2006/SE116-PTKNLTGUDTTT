import bpy
import os

blend_file = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_blowable_sand_pile.blend"
glb_output = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\puzzles\desert\desert_blowable_sand_pile.glb"

if os.path.exists(blend_file):
    bpy.ops.wm.open_mainfile(filepath=blend_file)

    # Xóa collection StudioStage
    stage_col = bpy.data.collections.get("StudioStage")
    if stage_col:
        for obj in list(stage_col.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(stage_col)

    # Đảm bảo fallback PBR cho glTF exporter
    pbr_configs = {
        'Mat_Dune_Sand': {
            'Base Color': (0.86, 0.58, 0.28, 1.0),
            'Roughness': 0.88,
            'Metallic': 0.0
        },
        'Mat_Sand_Puff': {
            'Base Color': (0.95, 0.78, 0.52, 1.0),
            'Roughness': 0.82,
            'Metallic': 0.0
        },
        'Mat_Desert_Rock': {
            'Base Color': (0.40, 0.28, 0.18, 1.0),
            'Roughness': 0.85,
            'Metallic': 0.0
        },
        'Mat_Ancient_Pottery': {
            'Base Color': (0.76, 0.28, 0.12, 1.0),
            'Roughness': 0.68,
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

    # Đảm bảo các Mesh có parent là Armature để glTF import chuẩn vào Godot
    arm = bpy.data.objects.get("SandPile_Rig")
    sand_col = bpy.data.collections.get("BlowableSandPile")
    if sand_col and arm:
        for obj in sand_col.objects:
            if obj != arm and obj.type == 'MESH':
                obj.parent = arm

    # Chọn tất cả các object của BlowableSandPile
    bpy.ops.object.select_all(action='DESELECT')
    if sand_col:
        for obj in sand_col.objects:
            obj.select_set(True)
        if arm:
            bpy.context.view_layer.objects.active = arm

    # Xuất GLB kèm đầy đủ Animation
    bpy.ops.export_scene.gltf(
        filepath=glb_output,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_animations=True,
        export_skins=True,
        export_morph=True
    )

    print(f"[EXPORT OK] Exported animated GLB to {glb_output}")
