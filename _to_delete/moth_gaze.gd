class_name MothGaze
extends Node3D

## Pha sương: bướm thật vẫn rình ngoài kia – BỐN MẮT CÁNH KHỔNG LỒ mở ra trong sương, nhìn theo Foxy, rồi vỗ ra một làn sóng phấn lớn
## quét ngang sân, xé sương dọc đường đi (`MothDustWave.big`). Mắt mở `open_time` giây; `lock` giây cuối thôi xoay theo Foxy.
## Né: chạy / lướt ngang khỏi luồng, hoặc lướt xuyên đầu sóng. MothArena đặt chỗ và nhịp.

const WAVE := preload("res://entities/bosses/forest/moth_dust_wave.gd")
const SHADE := preload("res://entities/bosses/forest/moth_shade.gd")

var arena: Node
var open_time := 1.5
var lock := 0.35
var damage := 10
var steal := 1

var _t := 0.0
var _fired := false
var _dir := Vector3.BACK
var _mat: StandardMaterial3D
var _eyes: Node3D
var _lids: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group("moth_dust")   # MothArena._clear_dust dọn cùng
	add_to_group("moth_gaze")
	_mat = SHADE.eye_material()
	_mat.render_priority = 21
	_eyes = Node3D.new()
	_eyes.position.y = 2.2
	add_child(_eyes)
	# [x, y, rộng, cao, nghiêng] – cặp trên to, cặp dưới nhỏ như hoa văn cánh bướm
	for q: Array in [[2.5, 0.9, 4.4, 2.9, -0.3], [1.5, -1.35, 2.3, 1.5, 0.35]]:
		for k: float in [-1.0, 1.0]:
			var qm := QuadMesh.new()
			qm.size = Vector2(q[2], q[3])
			var mi := MeshInstance3D.new()
			mi.mesh = qm
			mi.material_override = _mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(q[0] * k, q[1], 0)
			mi.rotation.z = q[4] * k
			mi.set_meta("k", k)
			for g in ["no_highlight", "no_hit_flash", "xray_ignore"]:
				mi.add_to_group(g)
			_eyes.add_child(mi)
			_lids.append(mi)
	_lid(0.0)
	Sfx.play_3d(&"boss_roar", global_position, -3.0, 0.03, 0.62)
	Sfx.play_3d(&"gun_kameha_charge", global_position, 0.0, 0.03, 0.8)


func _lid(v: float) -> void:
	for mi in _lids:
		mi.scale = Vector3(float(mi.get_meta("k")) * (0.85 + 0.15 * v), maxf(v, 0.02), 1.0)


func _physics_process(delta: float) -> void:
	_t += delta
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and _t < open_time - lock:
		_dir = p.global_position - global_position
		_dir.y = 0.0
		_dir = _dir.normalized() if _dir.length() > 0.1 else Vector3.BACK
	if not _fired:
		var k := clampf(_t / 0.4, 0.0, 1.0)
		var squint := 0.25 * clampf((_t - open_time + lock) / lock, 0.0, 1.0)   # nheo lại ngay trước khi vỗ
		_lid(k * (2.0 - k) - squint)
		_mat.albedo_color = Color(1, 1, 1, 0.95 * k)
		if _t >= open_time:
			_fire()
	else:
		var k2 := clampf((_t - open_time) / 0.55, 0.0, 1.0)
		_lid(1.0 - k2)
		_mat.albedo_color = Color(1, 1, 1, 0.95 * (1.0 - k2))
		if k2 >= 1.0:
			queue_free()


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		_eyes.global_basis = cam.global_basis.orthonormalized()


func _fire() -> void:
	_fired = true
	Sfx.play_3d(&"fan_wind_wave", global_position, 5.0, 0.03, 0.6)
	Sfx.play_3d(&"fan_tornado", global_position, 1.0, 0.03, 0.75)
	var cam := get_viewport().get_camera_3d()
	if cam and arena and arena.get("boss"):
		(arena.get("boss") as Node).call("shake_camera", 0.28)
	var w := WAVE.new() as MothDustWave
	w.name = "GreatWave"
	w.arena = arena
	w.big = true
	w.damage = damage
	w.steal = steal
	arena.add_child(w)
	w.global_position = global_position
	w.global_rotation = Vector3(0, atan2(_dir.x, _dir.z), 0)
