class_name MountainResonanceStake
extends StaticBody3D

## Cọc Cộng Hưởng Búa (Resonance Anvil Stake) — kích hoạt bởi đòn Búa thường
## hoặc Búa tụ lực (Hold AOE). Có thể bị vật che (`cover_source`) chặn tới khi gỡ.
## Khi có `latch_partners`, toàn bộ cụm cọc phải sáng cùng lúc trong thời gian `reset_time`
## để khóa vĩnh viễn (`is_latched = true`) và mở cổng/rương.

signal activated
signal deactivated
## Phát đúng 1 lần khi cọc khóa vĩnh viễn.
signal latched

@export var required_weapon: StringName = &"Hammer"
@export var reset_time: float = 6.0
@export var latch_partners: Array[NodePath] = []
## Node vật che có `is_on` (true = đã gỡ) và `blocked_hint`.
@export var cover_source: NodePath
@export var hint_text: String = "Cọc Cộng Hưởng – đập Búa vào từng cọc (sáng 6 giây) hoặc giữ chuột tụ lực đập trúng cả 3!"

var is_on: bool = false
var is_latched: bool = false

var _timer: float = 0.0
var _hint_cd: float = 0.0
var _shaft: Node3D
var _rune_mesh: MeshInstance3D
var _rune_mat: StandardMaterial3D
var _glow_light: OmniLight3D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("tail_hittable")
	add_to_group("resonance_stake")

	_shaft = get_node_or_null("StakeShaft") as Node3D
	_rune_mesh = get_node_or_null("RuneRing") as MeshInstance3D
	_glow_light = get_node_or_null("OmniLight3D") as OmniLight3D

	if _rune_mesh != null:
		_rune_mat = StandardMaterial3D.new()
		_rune_mat.albedo_color = Color(1.0, 0.68, 0.20)
		_rune_mat.roughness = 0.28
		_rune_mat.emission_enabled = true
		_rune_mat.emission = Color(1.0, 0.52, 0.10)
		_rune_mat.emission_energy_multiplier = 0.65
		_rune_mesh.material_override = _rune_mat

	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("is_cleared") and bool(sm.call("is_cleared", self)):
		_apply_latched_visuals(true)


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta
	if is_on and not is_latched and reset_time > 0.0:
		_timer -= delta
		if _timer <= 0.0:
			_deactivate()


func can_highlight() -> bool:
	return not is_latched and not is_covered()


func is_covered() -> bool:
	if cover_source.is_empty():
		return false
	var c := get_node_or_null(cover_source)
	return c != null and not bool(c.get("is_on"))


func on_hammer_wave_hit(_from: Vector3, source_kind: StringName) -> void:
	if is_latched or source_kind == &"hammer_skill_e":
		return
	if is_covered():
		# Búa tụ lực đập trúng cọc còn bị che: nhắc như đòn thường
		_show_cover_hint()
		return
	_activate()


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	if is_latched:
		return
	if is_covered():
		_show_cover_hint()
		return
	var p := _find_player()
	if p == null or p.get("current_weapon") != required_weapon:
		_shake_wrong()
		return
	_activate()


func _activate() -> void:
	if is_latched:
		return
	var was_on := is_on
	is_on = true
	_timer = reset_time

	if reset_time <= 0.0:
		latch_permanent()
		if not was_on:
			activated.emit()
		return

	_set_plunge_and_glow(-0.24, Color(0.28, 0.92, 1.0), Color(0.24, 0.88, 1.0), 2.6, 1.5, false)
	if not was_on:
		activated.emit()
	_check_group_latch()


func _check_group_latch() -> void:
	if latch_partners.is_empty():
		return
	var valid_partners: Array[Node] = []
	for np in latch_partners:
		var partner := get_node_or_null(np)
		if partner == null or not is_instance_valid(partner):
			return
		if not bool(partner.get("is_on")):
			return
		valid_partners.append(partner)

	latch_permanent()
	for partner in valid_partners:
		if partner.has_method("latch_permanent"):
			partner.call("latch_permanent")
	if is_inside_tree() and get_tree() != null:
		get_tree().call_group("hud", "flash_message", "Cọc Cộng Hưởng đã đồng bộ!", 2.2)


func latch_permanent() -> void:
	if is_latched:
		return
	is_on = true
	is_latched = true
	_timer = 0.0
	remove_from_group("tail_hittable")
	_apply_latched_visuals(false)
	latched.emit()
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("mark_cleared"):
		sm.call("mark_cleared", self)
	activated.emit()


func _apply_latched_visuals(instant: bool) -> void:
	is_on = true
	is_latched = true
	_set_plunge_and_glow(-0.24, Color(0.42, 0.96, 1.0), Color(0.35, 0.94, 1.0), 3.4, 2.2, instant)


func _deactivate() -> void:
	is_on = false
	_timer = 0.0
	_set_plunge_and_glow(0.0, Color(1.0, 0.68, 0.20), Color(1.0, 0.52, 0.10), 0.65, 0.3, false)
	deactivated.emit()


func _set_plunge_and_glow(target_y: float, alb: Color, emi: Color, emi_e: float, light_e: float, instant: bool) -> void:
	if _rune_mat != null:
		_rune_mat.albedo_color = alb
		_rune_mat.emission = emi
		_rune_mat.emission_energy_multiplier = emi_e
	if _glow_light != null:
		_glow_light.light_color = emi
		_glow_light.light_energy = light_e
	for n: Node3D in [_shaft, _rune_mesh]:
		if n == null:
			continue
		if instant or not is_inside_tree():
			n.position.y = target_y
		else:
			var tw := create_tween()
			tw.tween_property(n, "position:y", target_y, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _show_cover_hint() -> void:
	if _hint_cd > 0.0:
		return
	_hint_cd = 2.2
	var c := get_node_or_null(cover_source)
	# vật che không khai báo `blocked_hint` → get trả null: không hiện "<null>"
	var hint: Variant = c.get("blocked_hint") if c != null else null
	var txt := String(hint) if hint is String or hint is StringName else ""
	if txt != "" and is_inside_tree() and get_tree() != null:
		get_tree().call_group("hud", "flash_message", txt, 2.2)


func _shake_wrong() -> void:
	if _shaft != null:
		var tw := create_tween()
		tw.tween_property(_shaft, "position:x", 0.06, 0.04)
		tw.tween_property(_shaft, "position:x", -0.06, 0.04)
		tw.tween_property(_shaft, "position:x", 0.0, 0.04)
	if _hint_cd <= 0.0:
		_hint_cd = 2.2
		if is_inside_tree() and get_tree() != null:
			get_tree().call_group("hud", "flash_message", hint_text, 2.2)


func _find_player() -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if not ps.is_empty() else null
