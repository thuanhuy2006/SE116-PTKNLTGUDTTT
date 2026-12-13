@tool
extends Node3D

## Gắn 3 ShaderMaterial dùng chung (Hoa / Lá / Cuống) cho Sen.glb.
## Chỉnh màu trực tiếp trong:
##   - res://assets/models/jungle/tree/sen_mat_bloom.tres (Cánh hoa sen)
##   - res://assets/models/jungle/tree/sen_mat_leaf.tres  (Lá sen)
##   - res://assets/models/jungle/tree/sen_mat_stem.tres  (Cuống sen)
## là toàn bộ Sen trên sông đổi màu realtime ngay lập tức!

@export var bloom_material: ShaderMaterial = preload("res://assets/models/jungle/tree/sen_mat_bloom.tres"):
	set(v):
		bloom_material = v
		if is_node_ready():
			_apply()

@export var leaf_material: ShaderMaterial = preload("res://assets/models/jungle/tree/sen_mat_leaf.tres"):
	set(v):
		leaf_material = v
		if is_node_ready():
			_apply()

@export var stem_material: ShaderMaterial = preload("res://assets/models/jungle/tree/sen_mat_stem.tres"):
	set(v):
		stem_material = v
		if is_node_ready():
			_apply()


func _ready() -> void:
	_apply()


func _apply() -> void:
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var n := mi.name.to_lower()
		var mat: ShaderMaterial = null
		if "bloom" in n or "petal" in n or "flower" in n:
			mat = bloom_material
		elif "leaf" in n or "leaves" in n:
			mat = leaf_material
		elif "stem" in n:
			mat = stem_material
		if mat:
			for s in range(mi.mesh.get_surface_count()):
				mi.set_surface_override_material(s, mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
