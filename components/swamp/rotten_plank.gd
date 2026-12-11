class_name RottenPlank
extends StaticBody3D

## Tấm ván mục (hố chạy lũ đảo ③ – gờ mục, cầu sụp): Foxy đứng lên → rung `delay` s rồi sụp, rơi xuống nước, mất va
## chạm (không được dừng lại). `touched` / `is_on` = đã bị giẫm (nguồn cho đợt nước trào của `FloodRun`).
## `reset()` dựng lại (Foxy hồi sinh – `FloodRun` gọi cho group `flood_plank`). Gốc node ở MẶT ván, giữa ván.

signal stepped

@export var size := Vector3(3.4, 0.5, 4.0)
@export var delay := 0.6
## Ván cầu (mỏng, có dây lan can 2 bên theo trục x) thay cho gờ gỗ mục
@export var bridge := false

var touched := false
var is_on: bool:
	get:
		return touched
var collapsed: bool:
	get:
		return _falling
var _t := -1.0
var _falling := false
var _fall_v := 0.0
var _vis: Node3D
var _cs: CollisionShape3D
var _home := Vector3.ZERO
var _mats: Array = []
var _fade := 1.0


func _ready() -> void:
	add_to_group("flood_plank")
	collision_layer = 1
	collision_mask = 0
	_home = position
	_cs = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	_cs.shape = bs
	_cs.position.y = -size.y * 0.5
	add_child(_cs)
	_vis = Node3D.new()
	add_child(_vis)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(position.x * 31.0 + position.z * 17.0))
	# ván gỗ mục (gói ván – components/swamp/swamp_plank_kit.gd); mỗi ván một bản vật liệu (mờ khi chắn camera)
	var kit := SwampPlankKit.material()
	var rot: StandardMaterial3D = (kit.duplicate() as StandardMaterial3D) if kit else StandardMaterial3D.new()
	if bridge:
		rot.albedo_color = Color(1.05, 1.0, 0.92)
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color(0.3, 0.37, 0.19)
	_mats = [rot, moss]
	# cầu: tấm ván dài theo trục x (đọc ra hướng đi); gờ: tấm dài theo trục z
	var ok := SwampPlankKit.deck(_vis, size, bridge, rng, true, rot)
	if not ok:
		var n := maxi(int(round((size.x if not bridge else size.z) / 0.62)), 2)
		for i in n:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			if bridge:
				bm.size = Vector3(size.x - 0.05, 0.16, size.z / n - 0.06)
				mi.position = Vector3(0, -0.08, -size.z * 0.5 + (i + 0.5) * size.z / n)
			else:
				bm.size = Vector3(size.x / n - 0.07, 0.2, size.z - 0.1)
				mi.position = Vector3(-size.x * 0.5 + (i + 0.5) * size.x / n, -0.1 - (0.04 if i % 2 else 0.0), 0)
			mi.mesh = bm
			mi.material_override = rot
			_vis.add_child(mi)
	# mảng rêu loang trên mặt ván (báo hiệu mục)
	for k in 2:
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = rng.randf_range(0.18, 0.32)
		cm.bottom_radius = cm.top_radius
		cm.height = 0.03
		m.mesh = cm
		m.material_override = moss
		m.position = Vector3(rng.randf_range(-0.35, 0.35) * size.x, 0.02, rng.randf_range(-0.35, 0.35) * size.z)
		_vis.add_child(m)
	if not bridge:
		# cọc chống chéo xuống vách
		for sx in [-1.0, 1.0]:
			SwampPlankKit.post(_vis, Vector3(sx * size.x * 0.3, -0.25, 0), 1.7, 0.1, rng, Vector3(0, 0, sx * 0.45), rot)
	else:
		# cọc đầu cầu 2 bên (buộc dây)
		for sz in [-1.0, 1.0]:
			SwampPlankKit.post(_vis, Vector3(0, 0.35, sz * (size.z * 0.5 + 0.05)), 1.4, 0.08, rng, Vector3.ZERO, rot)


func _process(delta: float) -> void:
	# Foxy ở dưới ván (đáy hố) và ván nằm giữa Foxy với camera → mờ đi, không che
	var want := 1.0
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if p and cam and p.global_position.y < global_position.y - 1.5:
		var a := Vector2(p.global_position.x, p.global_position.z)
		var b := Vector2(cam.global_position.x, cam.global_position.z)
		var c := Vector2(global_position.x, global_position.z)
		var ab := b - a
		var t := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		if (a + ab * t).distance_to(c) < maxf(size.x, size.z) * 0.5 + 1.2:
			want = 0.25
	if not is_equal_approx(want, _fade):
		_fade = move_toward(_fade, want, delta * 3.0)
		for m in _mats:
			var sm := m as StandardMaterial3D
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if _fade < 0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
			sm.albedo_color.a = _fade


func _physics_process(delta: float) -> void:
	if _falling:
		_fall_v += 18.0 * delta
		_vis.position.y -= _fall_v * delta
		_vis.rotation.z += delta * 1.3
		if _vis.position.y < -14.0:
			_vis.visible = false
			set_physics_process(false)
		return
	if _t < 0.0:
		if _has_rider():
			touched = true
			_t = delay
			stepped.emit()
			Sfx.play_3d(&"plank_creak_break", global_position, -0.5, 0.06)
		return
	_t -= delta
	_vis.position.x = sin(Time.get_ticks_msec() * 0.08) * 0.05
	if _t <= 0.0:
		_falling = true
		_fall_v = 0.0
		_cs.set_deferred("disabled", true)
		_vis.position.x = 0.0


func _has_rider() -> bool:
	var p := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if p == null or not p.visible or not p.is_on_floor():
		return false
	# đứng trên mặt ván: chân trong khung ván (cục bộ), ngang mặt ván (va chạm trượt không phải lúc nào cũng báo)
	var lp := to_local(p.global_position)
	return absf(lp.x) <= size.x * 0.5 + 0.2 and absf(lp.z) <= size.z * 0.5 + 0.2 and absf(lp.y) < 0.3


func reset() -> void:
	_t = -1.0
	_falling = false
	_vis.position = Vector3.ZERO
	_vis.rotation = Vector3.ZERO
	_vis.visible = true
	_cs.set_deferred("disabled", false)
	set_physics_process(true)


## Dựng lại cả trạng thái giẫm (chạy lại từ đầu)
func reset_all() -> void:
	touched = false
	reset()
