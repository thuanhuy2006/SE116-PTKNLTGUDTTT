class_name MountainForgeGate
extends StaticBody3D

## Cổng Đại Lò Rèn: cổng khổng lồ vào màn boss, đóng kín (không đi vòng được) tới khi
## xong Ấn 3. `set_sockets_lit` thắp 3 hốc ấn; `reveal` mở 2 cánh cửa vào trong và bật
## `Goal`. API an toàn khi cây đang pause (đạo diễn cắt cảnh đặt `process_mode = ALWAYS`):
## tween tạo trên chính node này, gọi lặp không chạy lại hoạt ảnh.

const SOCKET_OFF_COLOR := Color(0.35, 0.2, 0.6)
const SOCKET_ON_COLOR := Color(0.3, 0.95, 1.0)
const SOCKET_OFF_ENERGY := 0.3
const SOCKET_ON_ENERGY := 3.0
const LAVA_BOOST := 3.0
const DOOR_ANGLE := deg_to_rad(100.0)
const DOOR_TIME := 1.6
const HINT_COOLDOWN_MSEC := 3000

@export_file("*.tscn") var next_scene := "res://levels/forest/forest_boss.tscn"
@export var locked_hint := "Cổng Đại Lò Rèn còn phong ấn – thắp đủ 3 Ấn Ký!"

## true khi cổng đã mở (đặt ngay lúc `reveal` bắt đầu).
var is_open := false

var _lit_count := 0
var _socket_mats: Array[StandardMaterial3D] = []
var _lava_mat: StandardMaterial3D
var _lava_base := 0.0
var _tween: Tween
var _last_hint_msec := -HINT_COOLDOWN_MSEC


func _ready() -> void:
	for i in 3:
		_socket_mats.append(_own_material("Model/GateSocket_%d" % (i + 1), SOCKET_OFF_COLOR, SOCKET_OFF_ENERGY))
	_lava_mat = _own_material("Model/LavaGlow", Color(1.0, 0.38, 0.05), 3.0, true)
	if _lava_mat != null:
		_lava_base = _lava_mat.emission_energy_multiplier
	var goal := get_node_or_null("Goal") as LevelGoal
	if goal != null:
		goal.next_scene = next_scene
		# Foxy nằm ở physics layer 1 (mặc định CharacterBody3D) → quét thêm layer 1.
		goal.set_collision_mask_value(1, true)
	var area := get_node_or_null("LockedArea") as Area3D
	if area != null:
		area.body_entered.connect(_on_locked_entered)


## Thắp hốc ấn 1..count (xanh lơ). Chỉ tăng, gọi count nhỏ hơn không tắt hốc đã sáng.
func set_sockets_lit(count: int) -> void:
	count = clampi(count, 0, 3)
	if count <= _lit_count:
		return
	for i in range(_lit_count, count):
		var m: StandardMaterial3D = _socket_mats[i]
		if m != null:
			m.emission = SOCKET_ON_COLOR
			m.emission_energy_multiplier = SOCKET_ON_ENERGY
	_lit_count = count


## Mở cổng: thắp đủ 3 hốc, 2 cánh xoay vào trong, tắt va chạm cửa, dung nham sáng ×3, bật `Goal`.
func reveal(instant: bool) -> void:
	if is_open:
		if instant and _tween != null and _tween.is_valid():
			_finish_open()
		return
	is_open = true
	set_sockets_lit(3)
	_set_door_collision(false)
	if _lava_mat != null:
		_lava_mat.emission_energy_multiplier = _lava_base * LAVA_BOOST
	if instant or not is_inside_tree():
		_finish_open()
		return
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_door("DoorLeft"), "rotation:y", -DOOR_ANGLE, DOOR_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_door("DoorRight"), "rotation:y", DOOR_ANGLE, DOOR_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.chain().tween_callback(_finish_open)


## Đặt cửa ở góc mở cuối và bật đích.
func _finish_open() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	var l := _door("DoorLeft")
	var r := _door("DoorRight")
	if l != null:
		l.rotation.y = -DOOR_ANGLE
	if r != null:
		r.rotation.y = DOOR_ANGLE
	var goal := get_node_or_null("Goal") as LevelGoal
	if goal != null:
		goal.activate()


func _door(door_name: String) -> Node3D:
	return get_node_or_null("Model/%s" % door_name) as Node3D


func _set_door_collision(on: bool) -> void:
	for n in ["DoorLeft", "DoorRight"]:
		var d := _door(n) as CollisionObject3D
		if d == null:
			continue
		d.collision_layer = 1 if on else 0
		var cs := d.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if cs != null:
			cs.set_deferred("disabled", not on)


func _on_locked_entered(body: Node3D) -> void:
	if is_open or not body.is_in_group("player"):
		return
	var now := Time.get_ticks_msec()
	if now - _last_hint_msec < HINT_COOLDOWN_MSEC:
		return
	_last_hint_msec = now
	if is_inside_tree():
		get_tree().call_group("hud", "flash_message", locked_hint, 2.6)


## Nhân bản material của mesh để đổi emission không ảnh hưởng resource dùng chung.
func _own_material(path: String, emit_color: Color, energy: float, keep_color := false) -> StandardMaterial3D:
	var mi := get_node_or_null(path) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return null
	var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
	var mat := (src.duplicate() as StandardMaterial3D) if src != null else StandardMaterial3D.new()
	mat.emission_enabled = true
	if keep_color and src != null and src.emission_enabled:
		energy = src.emission_energy_multiplier
	else:
		mat.emission = emit_color
	mat.emission_energy_multiplier = energy
	mi.material_override = mat
	return mat
