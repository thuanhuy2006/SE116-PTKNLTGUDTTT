@tool
class_name FerryBell
extends StaticBody3D

## Chuông gọi phà ở bến: cột gỗ treo chuông đồng. Chém hoặc bắn trúng → chuông lắc + vòng sáng lan, phà (`ferry`,
## `FloatingProp` chế độ "ferry") đang ở bến kia chạy về bến này (`call_to(at_end)`; `at_end` = bến này là đầu cuối
## tuyến). Phà chưa nổi được / đang chạy / còn buộc → chuông kêu "cạch" (tia lửa xám), không có gì xảy ra.
## Gốc node ở chân cột.

@export var ferry: NodePath
@export var at_end := false

var _bell: Node3D
var _cool := 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	if not Engine.is_editor_hint():
		add_to_group("tail_hittable")
		add_to_group("gun_target")
	_build()


func is_aimable() -> bool:
	return true


func aim_cone() -> float:
	return 30.0


func can_highlight() -> bool:
	return true


func on_tail_hit(_from: Vector3, _from_echo := false) -> void:
	ring()


func on_shot(_impact: Vector3) -> void:
	ring()


## Rung chuông: gọi phà về bến này. Trả về true nếu phà bắt đầu chạy về.
func ring() -> bool:
	if _cool > 0.0:
		return false
	_cool = 0.8
	if _bell:
		var tw := create_tween()
		tw.tween_property(_bell, "rotation:z", 0.6, 0.12)
		tw.tween_property(_bell, "rotation:z", -0.45, 0.2)
		tw.tween_property(_bell, "rotation:z", 0.2, 0.2)
		tw.tween_property(_bell, "rotation:z", 0.0, 0.25)
	var f := get_node_or_null(ferry)
	var ok := f != null and f.has_method("call_to") and bool(f.call("call_to", at_end))
	Sfx.play_3d(&"pickup_material", global_position, 0.5, 0.04, 0.78 if ok else 0.62)
	_wave(Color(1.0, 0.85, 0.4) if ok else Color(0.6, 0.6, 0.6))
	if ok:
		get_tree().call_group("hud", "flash_message", "Gọi phà về bến…", 1.6)
	return ok


func _process(delta: float) -> void:
	if not Engine.is_editor_hint():
		_cool = maxf(_cool - delta, 0.0)


func _wave(col: Color) -> void:
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.5
	tm.outer_radius = 0.6
	r.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	r.material_override = m
	r.rotation.x = PI * 0.5
	r.position = Vector3(0, 2.3, 0)
	add_child(r)
	var tw := r.create_tween().set_parallel()
	tw.tween_property(r, "scale", Vector3.ONE * 4.0, 0.6)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.6)
	tw.chain().tween_callback(r.queue_free)


func _build() -> void:
	for ch in get_children():
		if ch.has_meta("gen"):
			remove_child(ch)
			ch.free()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.31, 0.21)
	var cs := CollisionShape3D.new()
	cs.set_meta("gen", true)
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.9, 2.8, 0.9)
	cs.shape = bs
	cs.position.y = 1.4
	add_child(cs)
	var post := MeshInstance3D.new()
	post.set_meta("gen", true)
	var pm := BoxMesh.new()
	pm.size = Vector3(0.22, 2.9, 0.22)
	post.mesh = pm
	post.material_override = wood
	post.position.y = 1.45
	add_child(post)
	var beam := MeshInstance3D.new()
	beam.set_meta("gen", true)
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, 0.16, 0.16)
	beam.mesh = bm
	beam.material_override = wood
	beam.position = Vector3(0.4, 2.8, 0)
	add_child(beam)
	_bell = Node3D.new()
	_bell.set_meta("gen", true)
	_bell.position = Vector3(0.75, 2.72, 0)
	add_child(_bell)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.85, 0.66, 0.3)
	brass.metallic = 0.6
	brass.roughness = 0.35
	brass.emission_enabled = true
	brass.emission = Color(0.6, 0.45, 0.2)
	brass.emission_energy_multiplier = 0.3
	var bell := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.32
	cm.height = 0.42
	bell.mesh = cm
	bell.material_override = brass
	bell.position.y = -0.3
	_bell.add_child(bell)
