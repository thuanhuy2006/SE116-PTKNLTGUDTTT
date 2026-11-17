class_name SunMoonTotem
extends StaticBody3D

## Trụ Nhật Nguyệt (Sun/Moon Totem) đặt tại các khu vực giải đố Ngày – Đêm trong màn Sa Mạc.
## Người chơi quất đuôi (J - group "tail_hittable") hoặc bấm phím tương tác (E / U) khi đứng gần
## để kích hoạt trụ và chuyển đổi Ngày <-> Đêm.

signal activated(to_night: bool)

@export var interact_radius: float = 3.0

var _orb: Node3D
var _ring: Node3D
var _light: OmniLight3D
var _orb_mat: StandardMaterial3D
var _cooldown: float = 0.0


func _ready() -> void:
	add_to_group("tail_hittable")
	add_to_group("sun_moon_totem")
	if not is_in_group(&"no_gun_auto_aim"):
		add_to_group(&"no_gun_auto_aim")
	_orb = get_node_or_null("Visual/SunMoonOrb") as Node3D
	_ring = get_node_or_null("Visual/HaloRing") as Node3D
	_light = get_node_or_null("OmniLight3D") as OmniLight3D
	if _orb is MeshInstance3D:
		_orb_mat = StandardMaterial3D.new()
		(_orb as MeshInstance3D).material_override = _orb_mat

	var dn: Node = get_node_or_null("/root/DayNight")
	if dn != null:
		if dn.has_signal("time_changed"):
			dn.connect("time_changed", Callable(self, "_on_time_changed"))
		_update_visual(bool(dn.get("is_night")))
	else:
		_update_visual(false)


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _ring != null:
		_ring.rotate_y(delta * 1.4)
	if _orb != null:
		_orb.position.y = 2.75 + sin(Time.get_ticks_msec() * 0.003) * 0.08


func _unhandled_input(event: InputEvent) -> void:
	if _cooldown > 0.0:
		return
	var triggered := false
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		triggered = true
	elif InputMap.has_action("time_switch") and event.is_action_pressed("time_switch"):
		triggered = true
	if triggered and _is_player_near():
		_trigger_totem()


func on_tail_hit(_attacker_pos: Vector3, _from_echo: bool) -> void:
	if _cooldown > 0.0:
		return
	_trigger_totem()


func _trigger_totem() -> void:
	_cooldown = 1.2
	var dn: Node = get_node_or_null("/root/DayNight")
	var is_night: bool = false
	if dn != null:
		if dn.has_method("toggle"):
			dn.call("toggle")
		is_night = bool(dn.get("is_night"))
	activated.emit(is_night)
	if _orb != null:
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_orb.scale = Vector3(1.45, 1.45, 1.45)
		tw.tween_property(_orb, "scale", Vector3.ONE, 0.45)


func _is_player_near() -> bool:
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		if global_position.distance_to(p.global_position) <= interact_radius:
			return true
	return false


func _on_time_changed(is_night: bool) -> void:
	_update_visual(is_night)


func _update_visual(is_night: bool) -> void:
	var col := Color(0.32, 0.78, 1.0) if is_night else Color(1.0, 0.82, 0.22)
	if _orb_mat != null:
		_orb_mat.albedo_color = col
		_orb_mat.emission_enabled = true
		_orb_mat.emission = col
		_orb_mat.emission_energy_multiplier = 1.8
	if _light != null:
		_light.light_color = col
		_light.light_energy = 1.85
