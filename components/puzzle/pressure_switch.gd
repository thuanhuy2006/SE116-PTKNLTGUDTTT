class_name PressureSwitch
extends Area3D

## Công tắc đá. Bị đè bởi Foxy, Echo hoặc vật trong group "switch_weight".
## - HOLD:  bật khi có vật đè, tắt khi không còn gì.
## - PULSE: mỗi lần có vật mới bước lên, bật trong `pulse_time` giây.
##   (Echo tĩnh đứng yên trên công tắc chỉ kích hoạt 1 lần, lúc vừa xuất hiện.)

signal toggled(on: bool)

enum Mode { HOLD, PULSE }

@export var mode: Mode = Mode.HOLD
@export var pulse_time := 2.0
## Mesh mặt công tắc (đổi màu khi bật)
@export var plate: MeshInstance3D
## Chỉ vật nặng (group "switch_weight": đá đẩy, Lợn rừng…) mới đè được – Foxy đứng lên không có tác dụng
@export var heavy_only := false
## Vật cản che phủ công tắc (vd BlowableSandPile): khi tồn tại và chưa `is_blown`, công tắc không thể bật
@export var blocker_path: NodePath = NodePath("")

var is_on := false
var _bodies: Array[Node3D] = []
var _pulse_left := 0.0
var _mat: StandardMaterial3D
var _plate_y := 0.0
## Nút lún xuống bấy nhiêu mét khi được đè (model tele_platform: nút cao 0,22 m)
@export var press_depth := 0.08


func _ready() -> void:
	collision_mask = 0xFFFF
	monitoring = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if plate:
		_mat = StandardMaterial3D.new()
		var base_mat := plate.get_active_material(0) as StandardMaterial3D
		if base_mat and base_mat.albedo_texture:
			_mat.albedo_texture = base_mat.albedo_texture
		plate.material_override = _mat
		_plate_y = plate.position.y
	_update_visual()


func _physics_process(delta: float) -> void:
	_bodies = _bodies.filter(func(b): return is_instance_valid(b) and _counts(b))
	var on := false
	if _is_blocked():
		on = false
		_pulse_left = 0.0
	elif mode == Mode.HOLD:
		on = not _bodies.is_empty()
	else:
		_pulse_left = maxf(_pulse_left - delta, 0.0)
		on = _pulse_left > 0.0
	if on != is_on:
		is_on = on
		_update_visual()
		Sfx.play_3d(&"ui_click", global_position, 0.5, 0.04, 0.85 if is_on else 0.70)
		toggled.emit(is_on)


func _is_blocked() -> bool:
	if blocker_path.is_empty():
		return false
	var blocker := get_node_or_null(blocker_path)
	return blocker != null and blocker.get("is_blown") != true


func _counts(b: Node) -> bool:
	if heavy_only:
		return b.is_in_group("switch_weight")
	return b.is_in_group("player") or b.is_in_group("echo") or b.is_in_group("switch_weight")


func _on_body_entered(b: Node3D) -> void:
	if not _counts(b):
		return
	if not _bodies.has(b):
		_bodies.append(b)
	if mode == Mode.PULSE:
		_pulse_left = pulse_time


func _on_body_exited(b: Node3D) -> void:
	_bodies.erase(b)


func _update_visual() -> void:
	if plate:
		plate.position.y = _plate_y - (press_depth if is_on else 0.0)
	if _mat:
		if _mat.albedo_texture:
			_mat.albedo_color = Color(0.55, 1.0, 0.65) if is_on else Color.WHITE
		else:
			_mat.albedo_color = Color(0.45, 1.0, 0.55) if is_on else Color(0.55, 0.5, 0.42)
		_mat.emission_enabled = is_on
		_mat.emission = Color(0.3, 0.9, 0.4)
