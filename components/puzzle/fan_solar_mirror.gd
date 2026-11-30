class_name FanSolarMirror
extends SolarMirror

## Tượng gương mặt trời chỉ xoay bằng QUẠT (mỗi cú thổi xoay 45°). Đánh bằng vũ khí khác: rung nhẹ + 1 dòng gợi ý.
## Gương phát (`is_emitter`) có cột nắng chiếu từ trời xuống mặt gương – cho thấy gương này "hứng nắng".

@export var wrong_weapon_hint := "Tượng gương nặng quá – dùng Quạt thổi để xoay gương!"
@export var sky_shaft := true

var _turn_cd := 0.0
var _hint_cd := 0.0


func _ready() -> void:
	super._ready()
	add_to_group(&"wind_pushable")
	add_to_group(&"no_gun_auto_aim")
	if is_emitter and sky_shaft:
		_add_sky_shaft()


func _add_sky_shaft() -> void:
	var shaft := MeshInstance3D.new()
	shaft.name = "SkyShaft"
	var cm := CylinderMesh.new()
	cm.top_radius = 1.1
	cm.bottom_radius = 0.45
	cm.height = 14.0
	cm.radial_segments = 16
	cm.cap_top = false
	cm.cap_bottom = false
	shaft.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1.0, 0.9, 0.45, 0.16)
	shaft.material_override = m
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.position = Vector3(0.0, beam_height + 7.0, 0.0)
	add_child(shaft)


func _process(delta: float) -> void:
	_turn_cd = maxf(_turn_cd - delta, 0.0)
	_hint_cd = maxf(_hint_cd - delta, 0.0)


func apply_wind_impulse(_vel: Vector3 = Vector3.ZERO) -> void:
	_turn()


func on_tail_hit(_attacker_pos: Vector3, _from_echo: bool) -> void:
	if _player_has_fan():
		_turn()
	else:
		_wrong_weapon()


func _turn() -> void:
	if _turn_cd > 0.0:
		return
	_turn_cd = 0.35
	beam_angle_deg = fposmod(beam_angle_deg + step_angle_deg, 360.0)
	_apply_mirror_rotation(false)


func _player_has_fan() -> bool:
	if not is_inside_tree():
		return false
	var p := get_tree().get_first_node_in_group(&"player")
	if p == null:
		return false
	var cw = p.get("current_weapon")
	return cw != null and String(cw).to_lower() == "fan"


func _wrong_weapon() -> void:
	var vis := get_node_or_null("Visual") as Node3D
	if vis:
		var tw := create_tween()
		tw.tween_property(vis, "position:x", 0.06, 0.04)
		tw.tween_property(vis, "position:x", -0.06, 0.04)
		tw.tween_property(vis, "position:x", 0.0, 0.04)
	if _hint_cd <= 0.0:
		_hint_cd = 2.0
		get_tree().call_group("hud", "flash_message", wrong_weapon_hint, 2.0)
