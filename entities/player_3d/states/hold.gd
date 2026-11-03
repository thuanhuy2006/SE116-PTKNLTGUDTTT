extends Foxy3DState

## Nhấn giữ chuột trái ("attack"): tụ lực (clip "Hold" / "Hold_fan" / "Hold_hammer").
## - Giữ chưa đủ 1 giây mà thả phím → trở về Idle.
## - Giữ đạt 1 giây trở lên → giữ ở frame cuối của clip Hold và rung nhẹ nhân vật như đang tụ lực;
##   khi thả phím sẽ chuyển sang state Knockup (`Knockup` / `Knockup_fan` / `Knockup_hammer`).
## - Riêng khi cầm Búa (`Hammer`), có 3 mốc tụ lực đổi màu Aura:
##   + Đạt 1 giây (`tier 1`): Aura Xanh (`hammer_tier1_aura_color`)
##   + Đạt 3 giây (`tier 2`): Aura Vàng (`hammer_tier2_aura_color`)
##   + Đạt 5 giây (`tier 3`): Aura Đỏ (`hammer_tier3_aura_color`)

## Thời gian giữ tối thiểu (giây) để kích hoạt đòn Knockup (Mốc 1)
@export var charge_duration: float = 1.0
## Biên độ rung nhẹ (m) khi đã tụ lực đủ 1 giây và tiếp tục giữ
@export var shake_amplitude: float = 0.008
## Tần số rung (rad/s) khi đang tụ lực ở frame cuối
@export var shake_frequency: float = 42.0

@export_group("Mốc Tụ Lực Búa (Hammer Charge Tiers)")
## Thời gian giữ (giây) để đạt Mốc 1 - Aura Xanh
@export var hammer_tier1_time: float = 1.0
## Thời gian giữ (giây) để đạt Mốc 2 - Aura Vàng
@export var hammer_tier2_time: float = 3.0
## Thời gian giữ (giây) để đạt Mốc 3 - Aura Đỏ
@export var hammer_tier3_time: float = 5.0
@export var hammer_tier1_aura_color: Color = Color(0.20, 0.95, 0.42)
@export var hammer_tier2_aura_color: Color = Color(1.0, 0.85, 0.16)
@export var hammer_tier3_aura_color: Color = Color(1.0, 0.20, 0.18)
@export_group("")

## Thời gian đã giữ được truyền sang từ Attack / Idle (để tính tổng thời gian từ lúc bắt đầu nhấn)
var initial_hold_time: float = 0.0
var hold_time: float = 0.0
var is_charged: bool = false
## Mốc tụ lực hiện tại (0 = chưa đủ 1s, 1 = 1s Xanh, 2 = 3s Vàng, 3 = 5s Đỏ)
var charge_tier: int = 0
var current_aura_color: Color = Color.TRANSPARENT
var aura_node: Node3D = null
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


func _enter() -> void:
	hold_time = initial_hold_time
	initial_hold_time = 0.0
	is_charged = hold_time >= charge_duration
	charge_tier = _compute_charge_tier(hold_time)
	current_aura_color = Color.TRANSPARENT
	last_shake_offset = Vector3.ZERO
	foxy.set_sword_active(false)
	foxy.set_gun_barrel_glow(false)
	_cleanup_aura()
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		foxy.aim_at_nearest_enemy()

	_model = foxy.get_node_or_null("VisualRoot/Model") as Node3D
	if _model != null:
		_base_model_pos = Vector3.ZERO
		_model.position = _base_model_pos

	_clip_len = foxy.animator.get_length(&"hold", 0.5)
	foxy.animator.play(&"hold", 0.06, 0.0, true)
	if hold_time > 0.0 and foxy.animator.anim_player != null:
		var ratio := clampf(hold_time / maxf(charge_duration, 0.05), 0.0, 0.998)
		foxy.animator.anim_player.seek(_clip_len * ratio, true)


func _exit() -> void:
	if _model != null:
		_model.position = _base_model_pos
	foxy.set_gun_barrel_glow(false)
	_cleanup_aura()
	last_shake_offset = Vector3.ZERO
	initial_hold_time = 0.0


func _compute_charge_tier(t: float) -> int:
	if foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		if t >= hammer_tier3_time:
			return 3
		elif t >= hammer_tier2_time:
			return 2
		elif t >= hammer_tier1_time:
			return 1
		return 0
	return 1 if t >= charge_duration else 0


func _update(delta: float) -> void:
	hold_time += delta
	foxy.apply_horizontal_velocity(Vector3.ZERO, delta)

	var dir := foxy.get_move_direction()
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		foxy.aim_at_nearest_enemy()
	elif dir != Vector3.ZERO:
		foxy.face_direction(dir)

	var ap := foxy.animator.anim_player
	var clip_name := foxy.animator.get_clip_name(&"hold")
	var req_time := hammer_tier1_time if foxy.current_weapon == Foxy3D.WEAPON_HAMMER else charge_duration

	# Khi đạt 1s mà giữ thêm: giữ cố định ở frame cuối của Hold và rung nhẹ như đang tụ lực
	if hold_time >= req_time:
		is_charged = true
		charge_tier = _compute_charge_tier(hold_time)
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
			_update_hammer_charge_aura()
		elif foxy.current_weapon == Foxy3D.WEAPON_GUN:
			# Giữ lâu hơn 1s khi cầm Súng → đầu nòng súng phát sáng nhẹ
			var barrel_pulse := 0.85 + 0.25 * (0.5 + 0.5 * sin(hold_time * 12.0))
			foxy.set_gun_barrel_glow(true, barrel_pulse)
	elif ap != null and not clip_name.is_empty():
		charge_tier = 0
		if foxy.current_weapon == Foxy3D.WEAPON_GUN:
			foxy.set_gun_barrel_glow(false)
		var ratio := clampf(hold_time / maxf(req_time, 0.05), 0.0, 0.998)
		if ap.current_animation != clip_name:
			ap.play(clip_name, 0.0, 0.0)
		ap.seek(_clip_len * ratio, true)

	# Khi thả phím chuột trái / "attack":
	if not foxy.is_attack_held():
		if _model != null:
			_model.position = _base_model_pos
		if hold_time >= req_time and fsm.states.has("knockup"):
			var knockup_st: FSMState = fsm.states.knockup
			knockup_st.set("hammer_charge_tier", maxi(1, charge_tier))
			change_state(knockup_st)
		else:
			change_state(fsm.states.idle)


func _update_hammer_charge_aura() -> void:
	if aura_node == null or not is_instance_valid(aura_node):
		_setup_hammer_aura()

	var col := hammer_tier1_aura_color
	var tier_scale := 1.0
	if charge_tier == 2:
		col = hammer_tier2_aura_color
		tier_scale = 1.15
	elif charge_tier >= 3:
		col = hammer_tier3_aura_color
		tier_scale = 1.32
	current_aura_color = col

	var pulse := 0.5 + 0.5 * sin(hold_time * 10.0)
	var energy := lerpf(0.85, 2.65, pulse) * tier_scale

	if _aura_shell_mat != null:
		_aura_shell_mat.albedo_color = Color(col.r, col.g, col.b, lerpf(0.22, 0.46, pulse))
		_aura_shell_mat.emission = col
		_aura_shell_mat.emission_energy_multiplier = energy
	if _aura_overlay_mat != null:
		_aura_overlay_mat.albedo_color = Color(col.r, col.g, col.b, lerpf(0.14, 0.34, pulse))
		_aura_overlay_mat.emission = col
		_aura_overlay_mat.emission_energy_multiplier = energy
	if _aura_light != null:
		_aura_light.light_color = col
		_aura_light.light_energy = energy * 1.25
	if _aura_inner_mesh != null:
		var s := lerpf(0.95, 1.12, pulse) * tier_scale
		_aura_inner_mesh.scale = Vector3(s, lerpf(0.98, 1.08, pulse), s)
	if _aura_ring_mesh != null:
		var sr := lerpf(0.95, 1.24, pulse) * tier_scale
		_aura_ring_mesh.scale = Vector3(sr, 1.0, sr)


func _setup_hammer_aura() -> void:
	_cleanup_aura()
	aura_node = Node3D.new()
	aura_node.name = "HammerChargeAura"
	var attach_parent: Node3D = foxy.visual_root if foxy.visual_root != null else foxy
	attach_parent.add_child(aura_node)

	_aura_shell_mat = StandardMaterial3D.new()
	_aura_shell_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_shell_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_aura_shell_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_aura_shell_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_shell_mat.emission_enabled = true

	var cap := CapsuleMesh.new()
	cap.radius = 0.62
	cap.height = 1.9
	_aura_inner_mesh = MeshInstance3D.new()
	_aura_inner_mesh.name = "AuraShell"
	_aura_inner_mesh.mesh = cap
	_aura_inner_mesh.material_override = _aura_shell_mat
	_aura_inner_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_inner_mesh.position = Vector3(0.0, 0.95, 0.0)
	aura_node.add_child(_aura_inner_mesh)

	var ring_cyl := CylinderMesh.new()
	ring_cyl.top_radius = 1.15
	ring_cyl.bottom_radius = 1.25
	ring_cyl.height = 0.08
	ring_cyl.radial_segments = 24
	_aura_ring_mesh = MeshInstance3D.new()
	_aura_ring_mesh.name = "AuraRing"
	_aura_ring_mesh.mesh = ring_cyl
	_aura_ring_mesh.material_override = _aura_shell_mat
	_aura_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_ring_mesh.position = Vector3(0.0, 0.05, 0.0)
	aura_node.add_child(_aura_ring_mesh)

	_aura_light = OmniLight3D.new()
	_aura_light.name = "AuraLight"
	_aura_light.omni_range = 4.8
	_aura_light.position = Vector3(0.0, 1.05, 0.0)
	aura_node.add_child(_aura_light)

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


func _cleanup_aura() -> void:
	for mi in _foxy_meshes:
		if mi != null and is_instance_valid(mi) and mi.material_overlay == _aura_overlay_mat:
			mi.material_overlay = null
	_foxy_meshes.clear()
	if aura_node != null and is_instance_valid(aura_node):
		aura_node.queue_free()
	aura_node = null
