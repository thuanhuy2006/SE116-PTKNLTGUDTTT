class_name FogBank
extends Node3D

## Vách sương dày che lối khu ẩn (cần Quạt): các khối sương trắng xanh trong suốt chồng lên nhau, phủ `size` (x, y, z,
## gốc ở tâm mặt đất). `source` (WeaponObstacle LEAF_PILE ẩn – chắn va chạm) bị thổi (`is_on`) → sương tan dần.

@export var source: NodePath
@export var size := Vector3(6, 4, 3)

var _gone := false


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for i in 14:
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 12
		sm.rings = 6
		m.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.82, 0.9, 0.86, 0.34)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(rng.randf_range(-0.5, 0.5) * size.x, rng.randf_range(0.2, 0.8) * size.y, rng.randf_range(-0.5, 0.5) * size.z)
		m.scale = Vector3(rng.randf_range(1.6, 2.6), rng.randf_range(1.2, 2.0), rng.randf_range(1.4, 2.2))
		add_child(m)


func _process(_delta: float) -> void:
	if _gone:
		return
	var s := get_node_or_null(source)
	if s and bool(s.get("is_on")):
		_gone = true
		var tw := create_tween().set_parallel()
		for c in get_children():
			if c is MeshInstance3D:
				var mat := (c as MeshInstance3D).material_override as StandardMaterial3D
				tw.tween_property(mat, "albedo_color:a", 0.0, 1.6)
				tw.tween_property(c, "position:y", (c as Node3D).position.y + 2.5, 1.6)
		tw.chain().tween_callback(hide)
