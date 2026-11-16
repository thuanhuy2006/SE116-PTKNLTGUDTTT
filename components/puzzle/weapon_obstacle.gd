@tool
class_name WeaponObstacle
extends StaticBody3D

## Chướng ngại cần vũ khí của map SAU (GDD 5.4) – chặn lối vào khu ẩn. Người chơi thấy từ lần đầu, quay lại sau.
## - BOULDER (Búa): tảng đá chắn hang. Foxy3D đang cầm búa (phím 4) chém trúng thì vỡ.
## - LEAF_PILE (Quạt): đống lá khô che miệng hang – Foxy3D cầm quạt quạt trúng thì bay hết.
## - EYE_SWITCH (Súng): mắt công tắc bên kia vực – Súng bắn trúng (`on_shot`) thì phát `cleared`.
## `is_on` = đã phá (dùng làm nguồn cho RootGate / RootStep, ví dụ mắt công tắc hạ cầu).
## Đánh bằng vũ khí khác: rung, tóe tia và HUD gợi ý vũ khí cần dùng.
## Gốc node ở tâm mặt đất.

signal cleared

enum Kind { BOULDER, LEAF_PILE, EYE_SWITCH }

@export var kind: Kind = Kind.BOULDER
## Kích thước khối chắn (m)
@export var size := Vector3(3.0, 2.6, 2.0)

var _done := false
var is_on := false
var _visual: Node3D
var _shape: CollisionShape3D
var _hint_cd := 0.0

const NEEDS := {Kind.BOULDER: "Búa", Kind.LEAF_PILE: "Quạt", Kind.EYE_SWITCH: "Súng"}


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	add_to_group("tail_hittable")
	add_to_group("weapon_obstacle")


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.free()
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	_shape.shape = b
	_shape.position.y = size.y / 2.0
	add_child(_shape)
	_visual = Node3D.new()
	add_child(_visual)
	match kind:
		Kind.BOULDER:
			var rock := StandardMaterial3D.new()
			rock.albedo_color = Color(0.5, 0.5, 0.52)
			var crack := StandardMaterial3D.new()
			crack.albedo_color = Color(0.3, 0.3, 0.33)
			_part(_sphere(0.5, 7), rock, Vector3(0, size.y * 0.45, 0), Vector3(size.x, size.y * 0.95, size.z))
			_part(_sphere(0.5, 6), rock, Vector3(size.x * 0.35, size.y * 0.25, size.z * 0.15), Vector3(size.x * 0.45, size.y * 0.5, size.z * 0.6))
			_part(_box(Vector3(0.06, size.y * 0.5, 0.05)), crack, Vector3(-0.2, size.y * 0.5, size.z * 0.48), Vector3.ONE, Vector3(0, 0, 0.3))
			_part(_box(Vector3(0.05, size.y * 0.35, 0.05)), crack, Vector3(0.1, size.y * 0.6, size.z * 0.47), Vector3.ONE, Vector3(0, 0, -0.5))
		Kind.LEAF_PILE:
			var colors := [Color(0.75, 0.45, 0.18), Color(0.85, 0.6, 0.22), Color(0.6, 0.35, 0.15)]
			var rng := RandomNumberGenerator.new()
			rng.seed = 77
			for i in 18:
				var m := StandardMaterial3D.new()
				m.albedo_color = colors[i % 3]
				var p := Vector3(rng.randf_range(-0.5, 0.5) * size.x, 0, rng.randf_range(-0.5, 0.5) * size.z)
				p.y = (1.0 - Vector2(p.x / size.x, p.z / size.z).length() * 1.4) * size.y * 0.8
				_part(_box(Vector3(0.6, 0.06, 0.4)), m, p, Vector3.ONE, Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)))
			var mound := StandardMaterial3D.new()
			mound.albedo_color = Color(0.55, 0.36, 0.17)
			_part(_sphere(0.5, 8), mound, Vector3(0, 0, 0), Vector3(size.x, size.y * 1.6, size.z))
		Kind.EYE_SWITCH:
			var stone := StandardMaterial3D.new()
			stone.albedo_color = Color(0.45, 0.42, 0.4)
			var eye := StandardMaterial3D.new()
			eye.albedo_color = Color(0.75, 0.3, 1.0)
			eye.emission_enabled = true
			eye.emission = Color(0.75, 0.3, 1.0)
			eye.emission_energy_multiplier = 1.5
			var pupil := StandardMaterial3D.new()
			pupil.albedo_color = Color(0.05, 0.02, 0.08)
			_part(_box(Vector3(0.8, size.y * 0.75, 0.8)), stone, Vector3(0, size.y * 0.375, 0))
			_part(_sphere(0.5, 10), eye, Vector3(0, size.y * 0.88, 0), Vector3.ONE * 0.75)
			_part(_sphere(0.5, 8), pupil, Vector3(0, size.y * 0.88, 0.3), Vector3(0.3, 0.4, 0.2))


func _part(mesh: Mesh, mat: Material, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	_visual.add_child(mi)


static func _sphere(r: float, segs: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = maxi(segs / 2, 3)
	return s


static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func on_tail_hit(from: Vector3, _from_echo: bool) -> void:
	if _done:
		return
	var player := _find_player()
	if kind == Kind.BOULDER and player and player.get("current_weapon") == &"Hammer":
		_break()
		return
	if kind == Kind.LEAF_PILE and player and player.get("current_weapon") == &"Fan":
		_break()
		return
	var t := create_tween()
	t.tween_property(_visual, "position:x", 0.06, 0.04)
	t.tween_property(_visual, "position:x", -0.06, 0.04)
	t.tween_property(_visual, "position:x", 0.0, 0.04)
	if _hint_cd <= 0.0:
		_hint_cd = 3.0
		get_tree().call_group("hud", "flash_message", "Cần %s để mở lối này – quay lại sau!" % NEEDS[kind], 2.0)


## Súng bắn trúng (đạn gọi hàm này) – chỉ mắt công tắc
func on_shot(_from: Vector3) -> void:
	if kind == Kind.EYE_SWITCH:
		clear_obstacle()


## Gọi khi đúng vũ khí tác động (súng bắn mắt công tắc, quạt thổi đống lá…)
func clear_obstacle() -> void:
	if not _done:
		_break()


func _break() -> void:
	_done = true
	is_on = true
	_shape.set_deferred("disabled", true)
	remove_from_group("tail_hittable")
	var t := create_tween()
	t.tween_property(_visual, "scale", Vector3(1.3, 0.05, 1.3), 0.3).set_trans(Tween.TRANS_BACK)
	t.tween_callback(func() -> void: _visual.visible = false)
	cleared.emit()


func _find_player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] if ps.size() > 0 else null
