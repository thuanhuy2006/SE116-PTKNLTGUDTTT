@tool
class_name CuttableVine
extends StaticBody3D

## Dây leo chắn lối (GDD 5.4 – chướng ngại của Kiếm): mành dây leo xanh treo kín lối đi.
## Chém `hits_required` nhát (group `tail_hittable` + `on_tail_hit`, Foxy3D.strike_objects gọi) thì đứt rơi xuống,
## lối mở vĩnh viễn. Gốc node ở tâm mép dưới, mành trải theo trục X cục bộ.

signal cut

@export var width := 4.0
@export var height := 3.2
@export var hits_required := 2

var _hits := 0
var _done := false
var _visual: Node3D
var _shape: CollisionShape3D
var _strands: Array[Node3D] = []


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	if SaveManager.is_cleared(self):
		_done = true
		_shape.set_deferred("disabled", true)
		_visual.visible = false
		cut.emit.call_deferred()
		return
	add_to_group("tail_hittable")


func _build() -> void:
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(width, height + 2.0, 0.8)
	_shape.shape = b
	_shape.position.y = (height + 2.0) / 2.0
	add_child(_shape)
	_visual = Node3D.new()
	add_child(_visual)
	var stem := StandardMaterial3D.new()
	stem.albedo_color = Color(0.2, 0.45, 0.2)
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color(0.3, 0.68, 0.28)
	var flower := StandardMaterial3D.new()
	flower.albedo_color = Color(1.0, 0.85, 0.4)
	flower.emission_enabled = true
	flower.emission = Color(1.0, 0.8, 0.3)
	flower.emission_energy_multiplier = 0.4
	var rng := RandomNumberGenerator.new()
	rng.seed = int(width * 31.0 + height * 7.0)
	# Thanh ngang trên cùng (cành cây) để mành treo vào
	var bar := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.16
	bc.bottom_radius = 0.16
	bc.height = width + 0.6
	bc.radial_segments = 6
	bar.mesh = bc
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.38, 0.27, 0.18)
	bar.material_override = bark
	bar.rotation.z = PI / 2
	bar.position.y = height
	_visual.add_child(bar)
	var n := maxi(4, int(width / 0.45))
	for i in n:
		var s := Node3D.new()
		s.position = Vector3(-width / 2.0 + (i + 0.5) * width / n, height, rng.randf_range(-0.12, 0.12))
		_visual.add_child(s)
		_strands.append(s)
		var strand_len := height * rng.randf_range(0.8, 1.0)
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.05
		c.bottom_radius = 0.035
		c.height = strand_len
		c.radial_segments = 4
		mi.mesh = c
		mi.material_override = stem
		mi.position.y = -strand_len / 2.0
		s.add_child(mi)
		var k := int(strand_len / 0.35)
		for j in k:
			var l := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.26, 0.04, 0.16)
			l.mesh = lm
			l.material_override = leaf
			l.position = Vector3(0.1 if j % 2 == 0 else -0.1, -0.2 - j * 0.35, 0.03)
			l.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, 0.5 if j % 2 == 0 else -0.5)
			s.add_child(l)
			if rng.randf() < 0.12:
				var f := MeshInstance3D.new()
				var fm := SphereMesh.new()
				fm.radius = 0.07
				fm.height = 0.14
				fm.radial_segments = 6
				fm.rings = 3
				f.mesh = fm
				f.material_override = flower
				f.position = l.position + Vector3(0, 0, 0.06)
				s.add_child(f)


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	if _done:
		return
	if not WeaponGate.check(self, &"Sword", _from):
		return
	_hits += 1
	Sfx.play_3d(&"object_cut", global_position, -1.0, 0.08)
	if _hits < hits_required:
		# Rung mành, lá rơi
		for s in _strands:
			var t := s.create_tween()
			t.tween_property(s, "rotation:x", randf_range(-0.35, 0.35), 0.06)
			t.tween_property(s, "rotation:x", 0.0, 0.25).set_trans(Tween.TRANS_ELASTIC)
		return
	_done = true
	SaveManager.mark_cleared(self)
	_shape.set_deferred("disabled", true)
	remove_from_group("tail_hittable")
	for s in _strands:
		var t := s.create_tween().set_parallel()
		t.tween_property(s, "position:y", s.position.y - height * 0.7, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(randf() * 0.12)
		t.tween_property(s, "scale", Vector3(1, 0.05, 1), 0.45).set_delay(0.15)
	var tw := create_tween()
	tw.tween_interval(0.7)
	tw.tween_callback(func() -> void:
		for s in _strands:
			s.visible = false)
	cut.emit()


## "Vũ khí là chìa khóa" (12/2026): chỉ Kiếm tác dụng – huy hiệu InteractHighlight hiện icon Kiếm, vũ khí khác nảy lại
func interact_weapon() -> StringName:
	return &"Sword"
