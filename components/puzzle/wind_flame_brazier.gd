class_name WindFlameBrazier
extends StaticBody3D

## Đài Lửa Dẫn Gió (`WindFlameBrazier`):
## - Thuộc nhóm `tail_hittable`, `wind_pushable`, `no_gun_auto_aim`.
## - Chỉ kích hoạt / truyền lửa khi bị đánh bằng Quạt (`Fan`, `fan_wind_wave`, `fan_tornado`).
## - Khi chưa cháy (`is_on == false`): kiểm tra `prerequisite_brazier` (nếu có) đã cháy thì thắp sáng (`ignite()`).
## - Khi đã cháy (`is_on == true`): thổi Quạt vào sẽ truyền lửa sang `linked_target`.

signal lit(brazier: WindFlameBrazier)

@export var start_lit: bool = false
@export var prerequisite_brazier: NodePath
@export var linked_target: NodePath
## false: không lưu trạng thái cháy (đài thuộc thử thách có nhiều bước – controller tự khôi phục khi đã thắng)
@export var persist: bool = true
## Khác rỗng: đang cháy nhưng tạm KHÔNG truyền lửa được (vd còn quái của đợt hiện tại) – thổi vào chỉ hiện dòng này
var relay_lock_message := ""

var is_on: bool = false
var _flame: Node3D
var _light: OmniLight3D
var _hint_cd: float = 0.0
var _wind_cd: float = 0.0
var _relay_lockout: float = 0.0
var _shake_tween: Tween


func _ready() -> void:
	add_to_group(&"tail_hittable")
	add_to_group(&"wind_pushable")
	add_to_group(&"no_gun_auto_aim")
	_flame = get_node_or_null("Visual/FlameCore") as Node3D
	_light = get_node_or_null("OmniLight3D") as OmniLight3D
	is_on = start_lit or (persist and SaveManager.is_cleared(self))
	_update_visual(true)


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd = maxf(_hint_cd - delta, 0.0)
	if _wind_cd > 0.0:
		_wind_cd = maxf(_wind_cd - delta, 0.0)
	if _relay_lockout > 0.0:
		_relay_lockout = maxf(_relay_lockout - delta, 0.0)


func apply_wind_impulse(_vel: Vector3 = Vector3.ZERO) -> void:
	_handle_fan_hit()


func on_tail_hit(source: Variant = null, _from_echo: bool = false) -> void:
	if _is_fan_attack(source):
		_handle_fan_hit()
	else:
		_wrong_weapon()


func _handle_fan_hit() -> void:
	if _wind_cd > 0.0:
		return
	_wind_cd = 0.12

	if not is_on:
		if _prerequisite_satisfied():
			ignite()
		elif _hint_cd <= 0.0 and is_inside_tree():
			_hint_cd = 2.0
			_shake()
			get_tree().call_group("hud", "flash_message", "Hãy thổi gió nối từ đài lửa đang cháy trước!", 2.0)
	elif relay_lock_message != "":
		if _hint_cd <= 0.0 and is_inside_tree():
			_hint_cd = 2.0
			_shake()
			get_tree().call_group("hud", "flash_message", relay_lock_message, 2.0)
	elif _relay_lockout <= 0.0 and not linked_target.is_empty():
		var target := get_node_or_null(linked_target)
		if target != null and target.has_method("ignite") and not bool(target.get("is_on")):
			_spawn_wind_streak(target)
			target.call("ignite")


func ignite() -> void:
	if is_on:
		return
	is_on = true
	if persist:
		SaveManager.mark_cleared(self)
	_relay_lockout = 0.25
	_update_visual(false)
	Sfx.play_3d(&"checkpoint", global_position, 0.0, 0.05, 1.15)
	lit.emit(self)


func _prerequisite_satisfied() -> bool:
	if prerequisite_brazier.is_empty():
		return true
	var prereq := get_node_or_null(prerequisite_brazier)
	return prereq != null and bool(prereq.get("is_on")) == true and str(prereq.get("relay_lock_message")) in ["", "<null>"]


func _is_fan_attack(source: Variant) -> bool:
	if source is Node:
		var src := source as Node
		if src.is_in_group(&"fan_wind_wave") or src.is_in_group(&"fan_tornado"):
			return true
		var cw = src.get("current_weapon")
		if cw != null and String(cw).to_lower() == "fan":
			return true
	var p := _find_player()
	if p != null:
		var pcw = p.get("current_weapon")
		if pcw != null and String(pcw).to_lower() == "fan":
			return true
	return false


func _wrong_weapon() -> void:
	Sfx.play_3d(&"hit_armor", global_position, -1.5, 0.05, 0.85)
	_shake()
	if _hint_cd <= 0.0 and is_inside_tree():
		_hint_cd = 2.0
		get_tree().call_group("hud", "flash_message", "Cần Quạt Gió để thổi truyền ngọn lửa!", 2.0)


func _shake() -> void:
	var vis := get_node_or_null("Visual") as Node3D
	if vis == null:
		return
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_shake_tween.tween_property(vis, "position:x", 0.06, 0.04)
	_shake_tween.tween_property(vis, "position:x", -0.06, 0.04)
	_shake_tween.tween_property(vis, "position:x", 0.0, 0.04)


func _update_visual(instant: bool) -> void:
	if _flame == null:
		_flame = get_node_or_null("Visual/FlameCore") as Node3D
	if _light == null:
		_light = get_node_or_null("OmniLight3D") as OmniLight3D

	if _flame != null:
		_flame.visible = is_on
		if is_on and not instant:
			_flame.scale = Vector3(0.25, 0.25, 0.25)
			var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(_flame, "scale", Vector3.ONE, 0.28)
	if _light != null:
		_light.light_energy = 2.2 if is_on else 0.0


func _spawn_wind_streak(target: Node) -> void:
	if not is_inside_tree() or not (target is Node3D):
		return
	var t3 := target as Node3D
	var host := get_parent() if get_parent() != null else self
	var orb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.24
	sph.height = 0.48
	orb.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.72, 0.22)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.55, 0.12)
	mat.emission_energy_multiplier = 3.0
	orb.material_override = mat
	host.add_child(orb)
	orb.global_position = global_position + Vector3(0.0, 1.85, 0.0)
	var tw := orb.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(orb, "global_position", t3.global_position + Vector3(0.0, 1.85, 0.0), 0.22)
	tw.tween_callback(orb.queue_free)


func _find_player() -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var ps := get_tree().get_nodes_in_group(&"player")
	return ps[0] as Node3D if not ps.is_empty() else null
