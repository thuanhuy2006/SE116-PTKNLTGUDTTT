class_name LakeWaterMesh
extends MeshInstance3D

## Mặt nước của MỘT hồ: dựng lúc `_ready` từ các ô của bản đồ hồ (`lake_map`) mang số `lake_id` (gộp từng hàng thành
## dải chữ nhật), nằm ở y = 0 cục bộ – `SwampWaterLevel` dời node theo mực nước. Dùng shader nước chảy
## (`flow_water.gdshader`): UV = mét thế giới, bề rộng ảo rất lớn nên không có hiệu ứng bờ dòng.

@export var lake_map: NodePath
@export var lake_id := 0
@export var water_material: ShaderMaterial


func _ready() -> void:
	var lm := get_node_or_null(lake_map) as SwampLakeMap
	if lm == null:
		return
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var c := lm.cell
	for j in lm.depth:
		var i := 0
		while i < lm.width:
			if lm.ids[j * lm.width + i] != lake_id:
				i += 1
				continue
			var i0 := i
			while i < lm.width and lm.ids[j * lm.width + i] == lake_id:
				i += 1
			var x0 := lm.origin.x + i0 * c - 0.05
			var x1 := lm.origin.x + i * c + 0.05
			var z0 := lm.origin.y + j * c - 0.05
			var z1 := lm.origin.y + (j + 1) * c + 0.05
			var b := verts.size()
			for v in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]:
				verts.append(Vector3(v.x, 0, v.y))
				uvs.append(Vector2(v.x + 2000.0, v.y))
				norms.append(Vector3.UP)
			idx.append_array([b, b + 2, b + 1, b + 1, b + 2, b + 3])
	if verts.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if water_material:
		var mat := water_material.duplicate() as ShaderMaterial
		FlowWater.lite_swap(mat, true)   # điện thoại: shader nước bản nhẹ, không trong suốt
		mat.set_shader_parameter(&"width", 8000.0)
		mat.set_shader_parameter(&"length_m", 8000.0)
		material_override = mat
