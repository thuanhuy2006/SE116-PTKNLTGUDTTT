extends Foxy3DState

const HAMMER_KI_AURA_SCRIPT := preload("res://entities/player_3d/hammer_ki_aura.gd")
const SWORD_HOLD_CROSS_VFX_SCRIPT := preload("res://entities/player_3d/sword_hold_cross_vfx.gd")
const FAN_HOLD_WIND_VFX_SCRIPT := preload("res://entities/player_3d/fan_hold_wind_vfx.gd")

## Nhấn giữ chuột trái ("attack"): tụ lực (clip "Hold" / "Hold_fan" / "Hold_hammer").
## - Giữ chưa đủ 1 giây mà thả phím → trở về Idle.
## - Giữ đạt 1 giây trở lên → giữ ở frame cuối của clip Hold và rung nhẹ nhân vật như đang tụ lực;
##   khi thả phím sẽ chuyển sang state Knockup (`Knockup` / `Knockup_fan` / `Knockup_hammer`).
## - Riêng khi cầm Búa (`Hammer`), có 3 mốc tụ lực đổi màu Aura & VFX:
##   + Đạt 0.5 giây (`tier 1`): Aura Xanh (`hammer_tier1_aura_color`)
##   + Đạt 1.2 giây (`tier 2`): Aura Vàng (`hammer_tier2_aura_color`)
##   + Đạt 2.4 giây (`tier 3`): Aura Đỏ (`hammer_tier3_aura_color`)

## Thời gian giữ tối thiểu (giây) để kích hoạt đòn Knockup (Kiếm / Quạt / Súng)
@export var charge_duration: float = 1.0
## Hệ số tốc độ tụ lực khi giữ chuột / giữ E: 1.5 = đạt mốc ra đòn (và các mốc tier Búa) nhanh hơn x1.5
@export var charge_speed_mult: float = 1.5
## Biên độ rung nhẹ (m) khi đã tụ lực đủ mốc kích hoạt và tiếp tục giữ
@export var shake_amplitude: float = 0.008
## Tần số rung (rad/s) khi đang tụ lực ở frame cuối
@export var shake_frequency: float = 42.0

@export_group("Mốc Tụ Lực Búa (Hammer Charge Tiers)")
## Thời gian giữ (giây) để đạt Mốc 1 - Aura Xanh
@export var hammer_tier1_time: float = 0.5
## Thời gian giữ (giây) để đạt Mốc 2 - Aura Vàng
@export var hammer_tier2_time: float = 1.2
## Thời gian giữ (giây) để đạt Mốc 3 - Aura Đỏ
@export var hammer_tier3_time: float = 2.4
@export var hammer_tier1_aura_color: Color = Color(0.20, 0.95, 0.42)
@export var hammer_tier2_aura_color: Color = Color(1.0, 0.85, 0.16)
@export var hammer_tier3_aura_color: Color = Color(1.0, 0.20, 0.18)
@export_group("")

## Thời gian đã giữ được truyền sang từ Attack / Idle (để tính tổng thời gian từ lúc bắt đầu nhấn)
var initial_hold_time: float = 0.0
var hold_time: float = 0.0
var is_charged: bool = false
## Mốc tụ lực hiện tại (0 = chưa đủ mốc đầu, 1 = 0.5s Xanh, 2 = 1.2s Vàng, 3 = 2.4s Đỏ)
var charge_tier: int = 0
var current_aura_color: Color = Color.TRANSPARENT
var aura_node: Node3D = null
var sword_cross_node: Node3D = null
var fan_hold_vfx_node: Node3D = null
var last_shake_offset: Vector3 = Vector3.ZERO

var _clip_len: float = 0.5
var _model: Node3D = null
var _base_model_pos: Vector3 = Vector3.ZERO

var _aura_shell_mat: StandardMaterial3D = null
var _aura_overlay_mat: StandardMaterial3D = null
var _aura_light: OmniLight3D = null
var _aura_inner_mesh: MeshInstance3D = null
var _aura_ring_mesh: MeshInstance3D = null
var _foxy_meshes: Array[MeshInstance3D] = []
var _handing_off_to_knockup: bool = false
var _sfx_tier_played: int = 0
var _gun_charge_sfx: bool = false


func _enter() -> void:
	hold_time = initial_hold_time * charge_speed_mult
	initial_hold_time = 0.0
	_handing_off_to_knockup = false
	_sfx_tier_played = 0
	_gun_charge_sfx = false
	var req_time := hammer_tier1_time if foxy.current_weapon == Foxy3D.WEAPON_HAMMER else charge_duration
	is_charged = hold_time >= req_time
	charge_tier = _compute_charge_tier(hold_time)
	current_aura_color = Color.TRANSPARENT
	last_shake_offset = Vector3.ZERO
	# Hold đứng yên một chỗ, không giữ đà lướt hay lao về phía địch
	foxy.set_sprinting(false)
	if obj.knockback_timer <= 0.0:
		obj.velocity.x = 0.0
		obj.velocity.z = 0.0
	foxy.set_sword_active(false)
	foxy.set_gun_barrel_glow(false)
	_cleanup_aura()
	var init_mouse_dir := foxy.get_mouse_aim_direction()
	if init_mouse_dir != Vector3.ZERO:
		foxy.face_direction(init_mouse_dir, true)
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		var init_ratio := clampf(hold_time / maxf(req_time, 0.05), 0.0, 1.0)
		foxy.set_gun_barrel_glow(true, maxf(init_ratio, 0.15))
		foxy.set_gun_kameha_lighting(true, init_ratio, false)
		Sfx.start_loop(&"gun_kameha_charge", -3.0)
		_gun_charge_sfx = true
	else:
		foxy.set_gun_kameha_lighting(false)

	_model = foxy.get_node_or_null("VisualRoot/Model") as Node3D
	if _model != null:
		_base_model_pos = Vector3.ZERO
		_model.position = _base_model_pos

	_clip_len = foxy.animator.get_length(&"hold", 0.5)
	foxy.animator.play(&"hold", 0.06, 0.0, true)
	if hold_time > 0.0 and foxy.animator.anim_player != null:
		var ratio := clampf(hold_time / maxf(req_time, 0.05), 0.0, 0.998)
		foxy.animator.anim_player.seek(_clip_len * ratio, true)


func _exit() -> void:
	if _model != null:
		_model.position = _base_model_pos
	foxy.set_gun_barrel_glow(false)
	if not _handing_off_to_knockup:
		foxy.set_gun_kameha_lighting(false)
	if _gun_charge_sfx:
		Sfx.stop_loop(&"gun_kameha_charge")
		_gun_charge_sfx = false
	_cleanup_aura()
	last_shake_offset = Vector3.ZERO
	initial_hold_time = 0.0
	_handing_off_to_knockup = false


func _compute_charge_tier(t: float) -> int:
	if foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		if t >= hammer_tier3_time and foxy.hammer_max_charge_tier >= 3:
			return 3
		elif t >= hammer_tier2_time:
			return 2
		elif t >= hammer_tier1_time:
			return 1
		return 0
	return 1 if t >= charge_duration else 0


func _update(delta: float) -> void:
	hold_time += delta * charge_speed_mult
	if obj.knockback_timer <= 0.0:
		obj.velocity.x = 0.0
		obj.velocity.z = 0.0
	else:
		foxy.apply_horizontal_velocity(Vector3.ZERO, delta)

	var dir := foxy.get_move_direction()
	var mouse_dir := foxy.get_mouse_aim_direction()
	if mouse_dir != Vector3.ZERO:
		foxy.face_direction(mouse_dir)
	elif dir != Vector3.ZERO:
		foxy.face_direction(dir)

	var ap := foxy.animator.anim_player
	var clip_name := foxy.animator.get_clip_name(&"hold")
	var req_time := hammer_tier1_time if foxy.current_weapon == Foxy3D.WEAPON_HAMMER else charge_duration

	# Khi đạt 1s mà giữ thêm: giữ cố định ở frame cuối của Hold và rung nhẹ như đang tụ lực
	if hold_time >= req_time:
		is_charged = true
		charge_tier = _compute_charge_tier(hold_time)
		if charge_tier > _sfx_tier_played:
			_sfx_tier_played = charge_tier
			if foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
				Sfx.play(&"hammer_charge_tier", -1.0, 0.03, 0.94 + float(charge_tier - 1) * 0.14)
			elif foxy.current_weapon == Foxy3D.WEAPON_SWORD:
				Sfx.play(&"sword_charge_ready", -1.0, 0.03)
			elif foxy.current_weapon == Foxy3D.WEAPON_FAN:
				Sfx.play(&"fan_swing", -2.0, 0.04, 1.12)
		if ap != null and not clip_name.is_empty():
			var last_frame_t := maxf(_clip_len - 0.001, 0.0)
			if ap.current_animation != clip_name:
				ap.play(clip_name, 0.0, 0.0)
			ap.seek(last_frame_t, true)
		if _model != null:
			last_shake_offset = Vector3(
				sin(hold_time * shake_frequency) * shake_amplitude,
				cos(hold_time * shake_frequency * 1.3) * (shake_amplitude * 0.25),
				cos(hold_time * shake_frequency * 0.85) * shake_amplitude
			)
			_model.position = _base_model_pos + last_shake_offset
		if foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
			_update_hammer_charge_aura(delta)
		elif foxy.current_weapon == Foxy3D.WEAPON_SWORD:
			_update_sword_cross_glint(delta, 1.0, true)
		elif foxy.current_weapon == Foxy3D.WEAPON_FAN:
			_update_fan_hold_wind(delta, 1.0, true)
		elif foxy.current_weapon == Foxy3D.WEAPON_GUN:
			# Giữ >= 1s khi cầm Súng → quả cầu tụ lực Kameha sáng rực + ánh sáng tương phản xanh rọi phía trước
			var barrel_pulse := 0.90 + 0.10 * (0.5 + 0.5 * sin(hold_time * 12.0))
			foxy.set_gun_barrel_glow(true, barrel_pulse, delta)
			foxy.set_gun_kameha_lighting(true, 1.0, false)
	elif ap != null and not clip_name.is_empty():
		charge_tier = 0
		if foxy.current_weapon == Foxy3D.WEAPON_SWORD:
			var charge_ratio := clampf(hold_time / maxf(req_time, 0.05), 0.0, 1.0)
			_update_sword_cross_glint(delta, charge_ratio, false)
		elif foxy.current_weapon == Foxy3D.WEAPON_FAN:
			var charge_ratio := clampf(hold_time / maxf(req_time, 0.05), 0.0, 1.0)
			_update_fan_hold_wind(delta, charge_ratio, false)
		elif foxy.current_weapon == Foxy3D.WEAPON_GUN:
			var charge_ratio := clampf(hold_time / maxf(req_time, 0.05), 0.0, 1.0)
			foxy.set_gun_barrel_glow(true, maxf(charge_ratio, 0.12), delta)
			foxy.set_gun_kameha_lighting(true, charge_ratio, false)
		var ratio := clampf(hold_time / maxf(req_time, 0.05), 0.0, 0.998)
		if ap.current_animation != clip_name:
			ap.play(clip_name, 0.0, 0.0)
		ap.seek(_clip_len * ratio, true)

	# Khi thả phím tụ (Súng: nhả E; các vũ khí khác: nhả chuột trái):
	var still_holding := foxy.is_gun_hold_held() if foxy.current_weapon == Foxy3D.WEAPON_GUN else foxy.is_attack_held()
	if not still_holding:
		if _model != null:
			_model.position = _base_model_pos
		if hold_time >= req_time and fsm.states.has("knockup"):
			foxy.spend_passive(foxy.get_passive_hold_cost())
			_handing_off_to_knockup = (foxy.current_weapon == Foxy3D.WEAPON_GUN)
			var knockup_st: FSMState = fsm.states.knockup
			knockup_st.set("hammer_charge_tier", maxi(1, charge_tier))
			change_state(knockup_st)
		else:
			change_state(fsm.states.idle)


func _update_hammer_charge_aura(delta: float = 0.016) -> void:
	if aura_node == null or not is_instance_valid(aura_node):
		_setup_hammer_aura()

	var col := hammer_tier1_aura_color
	var tier_scale := 1.0
	if charge_tier == 2:
		col = hammer_tier2_aura_color
		tier_scale = 1.13
	elif charge_tier >= 3:
		col = hammer_tier3_aura_color
		tier_scale = 1.26
	current_aura_color = col

	if aura_node.has_method("update_aura"):
		aura_node.call("update_aura", delta, charge_tier, col)

	var pulse := 0.5 + 0.5 * sin(hold_time * (8.5 + float(charge_tier) * 1.5))
	var overlay_energy := lerpf(0.65, 1.45, pulse) * tier_scale
	if _aura_overlay_mat != null:
		_aura_overlay_mat.albedo_color = Color(col.r, col.g, col.b, lerpf(0.08, 0.20, pulse))
		_aura_overlay_mat.emission = col
		_aura_overlay_mat.emission_energy_multiplier = overlay_energy


func _setup_hammer_aura() -> void:
	_cleanup_aura()
	aura_node = HAMMER_KI_AURA_SCRIPT.new()
	aura_node.name = "HammerChargeAura"
	var attach_parent: Node3D = foxy.visual_root if foxy.visual_root != null else foxy
	attach_parent.add_child(aura_node)

	_aura_overlay_mat = StandardMaterial3D.new()
	_aura_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_overlay_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_aura_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_overlay_mat.emission_enabled = true

	_foxy_meshes.clear()
	var model_root := foxy.get_node_or_null("VisualRoot/Model")
	if model_root != null:
		for child in model_root.find_children("*", "MeshInstance3D", true, false):
			var mi := child as MeshInstance3D
			if mi != null:
				mi.material_overlay = _aura_overlay_mat
				_foxy_meshes.append(mi)


func _update_sword_cross_glint(delta: float, charge_ratio: float, charged: bool) -> void:
	if sword_cross_node == null or not is_instance_valid(sword_cross_node):
		sword_cross_node = SWORD_HOLD_CROSS_VFX_SCRIPT.new()
		sword_cross_node.name = "SwordHoldCrossVFX"
		var attach_parent: Node3D = foxy.visual_root if foxy.visual_root != null else foxy
		attach_parent.add_child(sword_cross_node)
	sword_cross_node.global_position = foxy.get_sword_tip_world_position()
	if sword_cross_node.has_method("update_glint"):
		sword_cross_node.call("update_glint", delta, charge_ratio, charged)


func _update_fan_hold_wind(delta: float, charge_ratio: float, charged: bool) -> void:
	if fan_hold_vfx_node == null or not is_instance_valid(fan_hold_vfx_node):
		fan_hold_vfx_node = FAN_HOLD_WIND_VFX_SCRIPT.new()
		fan_hold_vfx_node.name = "FanHoldWindVFX"
		var attach_parent: Node3D = foxy.visual_root if foxy.visual_root != null else foxy
		attach_parent.add_child(fan_hold_vfx_node)
	if fan_hold_vfx_node.has_method("update_wind"):
		fan_hold_vfx_node.call("update_wind", delta, charge_ratio, charged)


func _cleanup_aura() -> void:
	for mi in _foxy_meshes:
		if mi != null and is_instance_valid(mi) and mi.material_overlay == _aura_overlay_mat:
			mi.material_overlay = null
	_foxy_meshes.clear()
	if aura_node != null and is_instance_valid(aura_node):
		aura_node.queue_free()
	aura_node = null
	if sword_cross_node != null and is_instance_valid(sword_cross_node):
		sword_cross_node.queue_free()
	sword_cross_node = null
	if fan_hold_vfx_node != null and is_instance_valid(fan_hold_vfx_node):
		fan_hold_vfx_node.queue_free()
	fan_hold_vfx_node = null
	sword_cross_node = null
