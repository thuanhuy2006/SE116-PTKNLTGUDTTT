class_name DesertSwordSeal
extends StaticBody3D

## Trụ Dây Bùa Kiếm Cổ Đại (Desert Sword Seal Pillar):
## - Cơ quan giải đố chỉ bị chém đứt bởi vũ khí Kiếm (&"Sword") của Foxy3D.
## - Khi bị chém bằng Kiếm, dải băng bùa SealWraps bung đứt và tan biến,
##   viên ngọc SealCoreCrystal trên đỉnh bừng sáng và is_on = true.
## - Đánh bằng Búa / Quạt / Súng sẽ làm trụ rung nhẹ và báo HUD cần dùng Kiếm.

var is_on: bool = false
var _wraps: Node3D
var _core: MeshInstance3D
var _base: Node3D
var _core_mat: StandardMaterial3D
var _hint_cd: float = 0.0


func _ready() -> void:
	if not is_in_group(&"tail_hittable"):
		add_to_group(&"tail_hittable")
	if not is_in_group(&"weapon_switch"):
		add_to_group(&"weapon_switch")
	if not is_in_group(&"no_gun_auto_aim"):
		add_to_group(&"no_gun_auto_aim")

	collision_layer = 1 | 4
	collision_mask = 1

	_base = get_node_or_null("SealPillarBase") as Node3D
	_wraps = get_node_or_null("SealWraps") as Node3D
	_core = get_node_or_null("SealCoreCrystal") as MeshInstance3D
	if _core != null and _core.mesh != null and _core.mesh.get_surface_count() > 0:
		var m := _core.get_surface_override_material(0)
		if m == null:
			m = _core.mesh.surface_get_material(0)
		if m is StandardMaterial3D:
			_core_mat = (m as StandardMaterial3D).duplicate() as StandardMaterial3D
			_core.set_surface_override_material(0, _core_mat)
			_core_mat.emission_enabled = true
			_core_mat.emission_energy_multiplier = 4.2 if is_on else 1.2


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd = maxf(0.0, _hint_cd - delta)
	if is_on and _core != null:
		_core.rotation.y += delta * 2.2


func can_highlight() -> bool:
	return not is_on


func on_shot(_impact_pos: Variant = null) -> void:
	if not is_on:
		_wrong_weapon()


func on_tail_hit(_from: Variant = null, _from_echo: bool = false) -> void:
	if is_on:
		return
	var p := _find_player()
	if p != null and String(p.get("current_weapon")).to_lower() == "sword":
		activate()
	else:
		_wrong_weapon()


func activate() -> void:
	if is_on:
		return
	is_on = true
	if _core_mat != null:
		_core_mat.emission_energy_multiplier = 4.5
	if _wraps != null and _wraps.visible:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_wraps, "scale", Vector3(1.55, 0.12, 1.55), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(func() -> void:
			if _wraps != null:
				_wraps.visible = false
		)


func _wrong_weapon() -> void:
	if _wraps != null and _wraps.visible:
		var tw := create_tween()
		tw.tween_property(_wraps, "rotation:y", 0.08, 0.04)
		tw.tween_property(_wraps, "rotation:y", -0.08, 0.04)
		tw.tween_property(_wraps, "rotation:y", 0.0, 0.04)
	if _hint_cd <= 0.0:
		_hint_cd = 2.2
		if is_inside_tree():
			get_tree().call_group("hud", "flash_message", "Dải bùa cổ quá dẻo dai — cần Kiếm sắc để chém đứt!", 2.0)


func _find_player() -> Node3D:
	if not is_inside_tree():
		return null
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if ps.size() > 0 else null


## Huy hiệu InteractHighlight: icon vũ khí cần dùng (12/2026)
func interact_weapon() -> StringName:
	return &"Sword"
