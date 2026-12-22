class_name FellTree
extends StaticBody3D

## Cây khô chặt được (map Rừng đêm – P2 và lối tắt): thân bạc khô có vết nứt tím phát sáng (bị nhiễm) → nhìn là biết
## khác cây thường. Chém bằng KIẾM `hits_required` nhát: cây đổ về hướng +Z cục bộ (xoay node để chọn hướng), nằm thành
## khúc gỗ đi được (làm cầu qua suối / mở lối). Đổ đè quái trên đường đổ thì quái bị đánh trúng.

signal felled

@export var height := 9.0
@export var radius := 0.5
@export var hits_required := 3
@export var log_width := 1.8

var _hits := 0
var _done := false
var _pivot: Node3D
var _shape: CollisionShape3D


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	if SaveManager.is_cleared(self):
		_lay_down(false)
		return
	add_to_group("tail_hittable")


func _build() -> void:
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.62, 0.62, 0.66)
	bark.roughness = 0.9
	var trunk := CylinderMesh.new()
	trunk.top_radius = radius * 0.55
	trunk.bottom_radius = radius
	trunk.height = height
	trunk.radial_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = trunk
	mi.material_override = bark
	mi.position.y = height * 0.5
	_pivot.add_child(mi)
	# vết nứt tím phát sáng
	var crack := StandardMaterial3D.new()
	crack.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crack.albedo_color = Color(0.85, 0.4, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 911
	for i in 7:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, rng.randf_range(0.6, 1.4), 0.05)
		var c := MeshInstance3D.new()
		c.mesh = bm
		c.material_override = crack
		var a := rng.randf() * TAU
		var y := rng.randf_range(0.6, height * 0.75)
		var r := lerpf(radius, radius * 0.55, y / height) + 0.01
		c.position = Vector3(cos(a) * r, y, sin(a) * r)
		c.rotation = Vector3(0, -a, rng.randf_range(-0.4, 0.4))
		_pivot.add_child(c)
	# vài cành trụi
	for i in 3:
		var br := CylinderMesh.new()
		br.top_radius = 0.04
		br.bottom_radius = 0.1
		br.height = 1.6
		br.radial_segments = 6
		var b := MeshInstance3D.new()
		b.mesh = br
		b.material_override = bark
		var a := i * 2.1 + 0.4
		b.position = Vector3(cos(a) * 0.5, height * (0.55 + i * 0.12), sin(a) * 0.5)
		b.rotation = Vector3(sin(a) * 0.9, 0, -cos(a) * 0.9)
		_pivot.add_child(b)
	_shape = CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	_shape.shape = cyl
	_shape.position.y = height * 0.5
	add_child(_shape)


func interact_weapon() -> StringName:
	return &"Sword"


func can_highlight() -> bool:
	return not _done


func highlight_point(_from: Vector3) -> Vector3:
	return global_position + Vector3.UP * 1.2


func on_tail_hit(from: Vector3, _from_echo := false) -> void:
	if _done:
		return
	if not WeaponGate.check(self, &"Sword", from):
		return
	_hits += 1
	Sfx.play_3d(&"object_cut", global_position, -1.0, 0.08)
	var tw := create_tween()
	tw.tween_property(_pivot, "rotation:z", 0.04, 0.05)
	tw.tween_property(_pivot, "rotation:z", -0.04, 0.05)
	tw.tween_property(_pivot, "rotation:z", 0.0, 0.05)
	if _hits >= hits_required:
		_done = true
		SaveManager.mark_cleared(self)
		remove_from_group("tail_hittable")
		_lay_down(true)


func _lay_down(anim: bool) -> void:
	_done = true
	_shape.set_deferred("disabled", true)
	if anim:
		var tw := create_tween()
		tw.tween_property(_pivot, "rotation:x", PI * 0.5, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(_make_bridge)
		tw.tween_property(_pivot, "position:y", radius - 0.05, 0.12)
	else:
		_pivot.rotation.x = PI * 0.5
		_pivot.position.y = radius - 0.05
		_make_bridge()


func _make_bridge() -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(log_width, 0.5, height)
	cs.shape = bs
	cs.position = Vector3(0, radius * 2.0 - 0.25, height * 0.5)
	add_child(cs)
	felled.emit()
	get_tree().call_group("firefly_guide", "on_step")
	# đổ đè quái
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node3D and e.has_method("take_damage"):
			var lp: Vector3 = to_local((e as Node3D).global_position)
			if absf(lp.x) < 1.5 and lp.z > 0.0 and lp.z < height:
				e.call("take_damage", 40)
