class_name MountainAshHeap
extends StaticBody3D

## Đống tro núi lửa vùi cọc Búa của Ấn 2. Chỉ Quạt thổi bay được.
## Cọc đọc màn này qua `cover_source` (cần `is_on` và `blocked_hint`).
## Cùng khung với `MountainHollowVines`.

## Phát đúng 1 lần khi vật che được gỡ.
signal cleared

@export var required_weapon: StringName = &"Fan"
@export var blocked_hint: String = "Cọc bị tro núi lửa vùi kín – dùng Quạt thổi bay!"
@export var wrong_hint: String = "Tro mịn quá – phải dùng Quạt thổi!"

## true = đã gỡ che.
var is_on: bool = false

const COLLAPSE_TIME := 0.8
const COLLAPSE_SCALE := Vector3(1.25, 0.08, 1.25)
const ASH_COUNT := 160
const ASH_SPEED := 6.0

var _hint_cd: float = 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("tail_hittable")
	add_to_group("wind_pushable")
	add_to_group("no_gun_auto_aim")
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("is_cleared") and bool(sm.call("is_cleared", self)):
		set_cleared(true)


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta


func can_highlight() -> bool:
	return not is_on


## Gió Quạt thổi tới: tro bay đi theo hướng gió (không có `vel` thì bay ra xa Foxy).
func apply_wind_impulse(vel: Vector3 = Vector3.ZERO) -> void:
	if is_on:
		return
	var dir := Vector3(vel.x, 0.0, vel.z)
	if dir.length() < 0.01:
		var p := _find_player()
		if p != null:
			dir = global_position - p.global_position
			dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.BACK
	set_cleared(false, dir.normalized())


## Chỉ Quạt mới phá (1 nhát); vũ khí khác thì rung + nhắc HUD.
func on_tail_hit(_from: Variant = null, _from_echo: bool = false) -> void:
	if is_on:
		return
	var p := _find_player()
	if p == null or p.get("current_weapon") != required_weapon:
		_shake()
		_show_wrong_hint()
		return
	apply_wind_impulse()


## Gỡ che. `instant` = bỏ hiệu ứng (nạp lại từ save).
func set_cleared(instant: bool, wind_dir: Vector3 = Vector3.BACK) -> void:
	if is_on:
		return
	is_on = true
	var col := get_node_or_null("Col") as CollisionShape3D
	if col != null:
		col.disabled = true
	var mound := get_node_or_null("Model/Mound") as Node3D
	var fade_parts: Array[Node3D] = []
	for part_name in ["Charcoal", "Embers"]:
		var n := get_node_or_null("Model/%s" % part_name) as Node3D
		if n != null:
			fade_parts.append(n)
	if instant or not is_inside_tree():
		if mound != null:
			mound.scale = COLLAPSE_SCALE
		for n in fade_parts:
			n.visible = false
	else:
		var tw := create_tween().set_parallel(true)
		if mound != null:
			tw.tween_property(mound, "scale", COLLAPSE_SCALE, COLLAPSE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		for n in fade_parts:
			tw.tween_property(n, "scale", Vector3(1.0, 0.01, 1.0), COLLAPSE_TIME * 0.6)
			tw.tween_callback(n.set_visible.bind(false)).set_delay(COLLAPSE_TIME * 0.6)
		_burst_ash(wind_dir)
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("mark_cleared"):
		sm.call("mark_cleared", self)
	cleared.emit()


func _shake() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model == null or not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(model, "position:x", 0.05, 0.04)
	tw.tween_property(model, "position:x", -0.05, 0.04)
	tw.tween_property(model, "position:x", 0.0, 0.04)


## Hạt tro xám bay theo hướng gió; tự giải phóng khi phát xong.
func _burst_ash(dir: Vector3) -> void:
	if not is_inside_tree():
		return
	var fx := CPUParticles3D.new()
	fx.one_shot = true
	fx.amount = ASH_COUNT
	fx.lifetime = 1.4
	fx.explosiveness = 0.85
	fx.direction = dir + Vector3(0, 0.25, 0)
	fx.spread = 35.0
	fx.initial_velocity_min = ASH_SPEED * 0.6
	fx.initial_velocity_max = ASH_SPEED
	fx.gravity = Vector3(0, -2.0, 0)
	fx.scale_amount_min = 0.6
	fx.scale_amount_max = 1.4
	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 0.18)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.5, 0.52)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	fx.mesh = quad
	fx.finished.connect(fx.queue_free)
	add_child(fx)
	fx.position = Vector3(0, 1.0, 0)
	fx.emitting = true


func _show_wrong_hint() -> void:
	if _hint_cd > 0.0:
		return
	_hint_cd = 2.2
	if is_inside_tree() and get_tree() != null:
		get_tree().call_group("hud", "flash_message", wrong_hint, 2.2)


func _find_player() -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if not ps.is_empty() else null
