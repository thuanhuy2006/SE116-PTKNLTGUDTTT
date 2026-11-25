class_name SwampScatter
extends Node3D

## Rải nhiều bản một mesh (cỏ, lá mục, cành khô, vũng nước…) bằng MultiMesh, chia ô `chunk` m để còn cắt khung hình.
## Dữ liệu lưu trong scene (`items`), MultiMesh dựng lúc `_ready` (builder chạy headless không giữ được dữ liệu
## MultiMesh). Mỗi bản 10 số: x, y, z (thế giới), góc y, scale x, y, z, màu r, g, b (nhân với màu đỉnh / albedo –
## material phải bật vertex color). Không va chạm, không đổ bóng.

const STRIDE := 10

@export var mesh: Mesh
@export var material: Material
@export var items := PackedFloat32Array()
@export var chunk := 32.0
@export var cast_shadows := false


func _ready() -> void:
	if mesh == null or items.is_empty():
		return
	var groups := {}
	var n := items.size() / STRIDE
	for i in n:
		var b := i * STRIDE
		var key := Vector2i(floori(items[b] / chunk), floori(items[b + 2] / chunk))
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(b)
	for key in groups:
		var idx: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = idx.size()
		for k in idx.size():
			var b: int = idx[k]
			var basis := Basis(Vector3.UP, items[b + 3]).scaled(Vector3(items[b + 4], items[b + 5], items[b + 6]))
			mm.set_instance_transform(k, Transform3D(basis, Vector3(items[b], items[b + 1], items[b + 2]) - global_position))
			mm.set_instance_color(k, Color(items[b + 7], items[b + 8], items[b + 9]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if material:
			mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
