class_name Foxy3DSkillE
extends Foxy3DState

const KI_AURA_SHADER: Shader = preload("res://assets/shaders/ki_aura.gdshader")
const STORM_CIRCLE_SHADER: Shader = preload("res://assets/shaders/sword_storm_circle.gdshader")

## State thi triển Skill E:
## 1. Khi cầm Kiếm (hoặc Búa):
##    - Chia làm 2 giai đoạn (`Skill_e_sword1` và `Skill_e_sword2`):
##    - Khi nhấn và giữ E: chạy `Skill_e_sword1` và giữ tại frame cuối của `Skill_e_sword1`.
##      Đồng thời bật hiệu ứng phát sáng (Aura) quanh người Foxy tăng giảm cường độ liên tục,
##      và triệu hồi Bão Kiếm (`SwordStorm`) 3 tầng xuất hiện quanh người chơi rồi tản ra quay thành vòng tròn.
##      Mỗi cây kiếm khi quay đâm qua quái 1 lần sẽ gây 1 lần sát thương.
##    - Khi nhả phím E: nối sang `Skill_e_sword2`. Khi chạy tới frame đưa kiếm lên (`sword_raise_ratio`),
##      kiếm bay xung quanh người chơi cũng bay vút lên cao rồi đâm xuống không đều (1, 3, 5, 7, 9, 2, 4, 6, 8, 10...).
##      Frame cuối của `Skill_e_sword2` tạm dừng đợi cho toàn bộ kiếm rơi xuống cắm thành vòng tròn (gây 1 lần sát thương)
##      và đồng loạt phát nổ (gây thêm 1 lần sát thương x3 sát thương cơ bản của kiếm) thì mới kết thúc `Skill_e_sword2`.
## 2. Khi cầm Quạt (Fan):
##    - Phát `Skill_e_fan`, tạo phía trước mặt 1 Lốc Xoáy (`FanTornado`) tồn tại 3 giây.

@export_group("Tốc độ Animation Skill E")
## Tốc độ phát clip `Skill_e_sword1` (khi nhấn giữ E)
@export var sword_skill_1_speed: float = 2.5
## Hệ số tốc độ giai đoạn giữ E Kiếm (đạt tư thế sẵn sàng ra đòn nhanh hơn x1.5)
@export var sword_e_hold_charge_speed_mult: float = 1.5
## Tốc độ phát clip `Skill_e_sword2` (khi nhả E)
@export var sword_skill_2_speed: float = 1.8
## Tốc độ phát clip `Skill_e_fan` (khi cầm Quạt)
@export var fan_skill_speed: float = 2.5
## Tốc độ phát clip `Skill_e_hammer` (khi cầm Búa)
@export var hammer_skill_speed: float = 2.2
@export var sword_skill_speed: float = 2.5
@export var animation_speed: float = 2.5

@export_group("Bão Kiếm (Sword Storm - Skill E Kiếm)")
## Số tầng kiếm bao quanh người chơi (2–3 tầng phủ kín)
@export var storm_layer_count: int = 3
## Số thanh kiếm trên mỗi tầng
@export var storm_swords_per_layer: int = 10
## Tốc độ quay vòng của bão kiếm (rad/s)
@export var storm_orbit_speed: float = 8.2
## Bán kính vòng tròn khi kiếm cắm xuống đất (m)
@export var storm_ring_radius: float = 2.85
## Hệ số sát thương khi vòng kiếm đồng loạt phát nổ (x3 sát thương cơ bản của kiếm)
@export var storm_explosion_multiplier: float = 2.5
## Mốc tỉ lệ clip `Skill_e_sword2` khi Foxy đưa kiếm lên trời (kiếm xung quanh bắt đầu bay lên)
@export_range(0.1, 0.95, 0.05) var sword_raise_ratio: float = 0.55
## Thời gian tối thiểu ở giai đoạn 1 trước khi cho phép nối sang giai đoạn 2 (để kiếm kịp xuất hiện khi bấm nhả nhanh)
@export var min_phase1_duration: float = 0.16
## Chu kỳ tiêu hao nội tại khi nhấn giữ E Kiếm (giây)
@export var sword_e_hold_passive_interval: float = 0.2
## Lượng nội tại tiêu hao mỗi chu kỳ giữ E Kiếm (hết nội tại sẽ tự chuyển sang nhả E nổ vòng kiếm)
@export var sword_e_hold_passive_cost: int = 1

@export_group("Aura Phát Sáng Foxy")
## Cường độ phát sáng tối thiểu của Aura
@export var aura_min_intensity: float = 0.55
## Cường độ phát sáng tối đa của Aura
@export var aura_max_intensity: float = 2.85
## Tốc độ tăng giảm nhịp phát sáng Aura (rad/s)
@export var aura_pulse_speed: float = 10.0

@export_group("Lốc Xoáy Quạt (Fan Tornado)")
## Khoảng cách mục tiêu phía trước mặt Foxy mà lốc xoáy bắn nhanh tới (m)
@export var tornado_spawn_distance: float = 5.5
## Bán kính phạm vi tròn hút quái của lốc xoáy (m)
@export var tornado_pull_radius: float = 6.5
## Thời gian tồn tại của lốc xoáy (giây)
@export var tornado_duration: float = 3.0
## Tốc độ hút quái vào tâm lốc xoáy (m/s)
@export var tornado_pull_speed: float = 11.5
## Tốc độ đẩy/cuốn quái đứng trước mặt người chơi về phía lốc xoáy (m/s)
@export var tornado_push_from_player_speed: float = 14.5
## Tốc độ lốc xoáy di chuyển chậm ra xa sau khi đã tới vị trí mục tiêu (m/s)
@export var tornado_slow_drift_speed: float = 1.25
## Mốc tỉ lệ frame gần cuối của `Skill_e_fan` (khi Foxy quạt tay ra trước) để bắn lốc xoáy ra từ người chơi
@export_range(0.0, 1.0, 0.05) var tornado_spawn_ratio: float = 0.80

@export_group("Chuỗi Nổ Búa (Hammer Skill E - 7 Explosions)")
## Số vụ nổ hình tròn tiến về phía trước (mặc định 7 cái)
@export var hammer_explosion_count: int = 7
## Khoảng cách vụ nổ hình tròn đầu tiên trước mặt Foxy (m)
@export var hammer_first_explosion_dist: float = 1.6
## Khoảng cách bước tiến giữa mỗi vụ nổ liên tiếp (m)
@export var hammer_step_distance: float = 1.45
## Thời gian cách nhau giữa mỗi vụ nổ liên tiếp (giây)
@export var hammer_step_interval: float = 0.08
## Bán kính của vụ nổ hình tròn đầu tiên (m)
@export var hammer_base_radius: float = 1.6
## Tỉ lệ độ to của vụ nổ cuối cùng so với vụ nổ đầu tiên (mặc định 1.5 lần)
@export var hammer_final_scale_ratio: float = 1.5
## Tốc độ đẩy lùi của từng vụ nổ (m/s)
@export var hammer_explosion_push_speed: float = 13.5
## Mốc tỉ lệ clip `Skill_e_hammer` khi búa đập xuống đất kích hoạt chuỗi nổ
@export_range(0.4, 0.98, 0.02) var hammer_slam_ratio: float = 0.85
## Bán kính phát hiện mục tiêu cho chiêu E của Quạt và Búa
@export var skill_e_detect_radius: float = 18.5
@export_group("")

var _is_fan_mode: bool = false
var _is_hammer_mode: bool = false
var _in_phase_2: bool = false
var _phase1_elapsed: float = 0.0
var _phase2_elapsed: float = 0.0
var _hold_passive_timer: float = 0.0
var _clip1_len: float = 1.5
var _clip1_duration: float = 0.6
var _clip2_len: float = 0.833333
var _clip2_duration: float = 0.46
var _swords_ascended: bool = false

## Trạng thái phục vụ kiểm tra: đang giữ ở frame cuối của Skill_e_sword1 / đang đợi kiếm rơi ở frame cuối của Skill_e_sword2
var is_holding_e1_last_frame: bool = false
var is_waiting_at_e2_last_frame: bool = false

## Theo dõi hiệu ứng Aura phát sáng tăng giảm cường độ
var aura_node: Node3D = null
var current_aura_intensity: float = 0.0
var aura_min_seen: float = 999.0
var aura_max_seen: float = 0.0
var _aura_time: float = 0.0
var _aura_shell_mat: ShaderMaterial = null
var _aura_outer_mat: ShaderMaterial = null
var _aura_circle_mat: ShaderMaterial = null
var _aura_overlay_mat: StandardMaterial3D = null
var _aura_light: OmniLight3D = null
var _aura_inner_mesh: MeshInstance3D = null
var _aura_outer_mesh: MeshInstance3D = null
var _aura_ring_mesh: MeshInstance3D = null
var _foxy_meshes: Array[MeshInstance3D] = []

## Tham chiếu tới Bão Kiếm (`SwordStorm`), Lốc Xoáy (`FanTornado`) hoặc Chuỗi Nổ Búa (`HammerShockwaveChain`) vừa tạo
var last_sword_storm: Node3D = null
var last_tornado: Node3D = null
var last_hammer_chain: Node3D = null
var _fan_elapsed: float = 0.0
var _fan_duration: float = 1.0
var _tornado_spawned: bool = false
var _hammer_elapsed: float = 0.0
var _hammer_duration: float = 1.0
var _hammer_chain_spawned: bool = false
var _hammer_cast_dir: Vector3 = Vector3.BACK
var _fan_target_dist: float = 0.0
var _hammer_target_dist: float = 0.0
var last_skill_target: Node3D = null


func _enter() -> void:
	foxy.set_sword_active(false)
	var dir := foxy.get_move_direction()
	if dir != Vector3.ZERO:
		foxy.face_direction(dir, true)

	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		foxy.toggle_gun_enhancement()
		change_state(next_grounded_state())
		return

	foxy.spend_passive(foxy.get_passive_e_cost())

	_is_fan_mode = (foxy.current_weapon == Foxy3D.WEAPON_FAN)
	_is_hammer_mode = (foxy.current_weapon == Foxy3D.WEAPON_HAMMER)
	is_holding_e1_last_frame = false
	is_waiting_at_e2_last_frame = false
	_in_phase_2 = false
	_phase1_elapsed = 0.0
	_phase2_elapsed = 0.0
	_hold_passive_timer = 0.0
	_swords_ascended = false
	_tornado_spawned = false
	_hammer_chain_spawned = false
	_fan_target_dist = 0.0
	_hammer_target_dist = 0.0
	last_skill_target = null
	foxy.set_weapon_trail_active(false, true)

	if _is_fan_mode or _is_hammer_mode:
		var detect_r := maxf(skill_e_detect_radius, foxy.skill_e_detect_radius)
		var detected := foxy.find_nearest_enemy_in_range(detect_r, dir)
		if detected != null and is_instance_valid(detected):
			last_skill_target = detected
			var to_e := foxy.melee_target_point(detected) - foxy.global_position
			to_e.y = 0.0
			if to_e.length_squared() > 0.0001:
				foxy.face_direction(to_e, true)
				if _is_fan_mode:
					_fan_target_dist = to_e.length()
				else:
					_hammer_target_dist = to_e.length()

	if _is_fan_mode:
		_fan_elapsed = 0.0
		foxy.animator.play(&"skill_e", 0.08, fan_skill_speed, true)
		_fan_duration = foxy.animator.get_length(&"skill_e", 1.0) / maxf(fan_skill_speed, 0.01)
		return

	if _is_hammer_mode:
		_hammer_elapsed = 0.0
		_hammer_cast_dir = foxy.forward().normalized()
		foxy.animator.play(&"skill_e", 0.08, hammer_skill_speed, true)
		_hammer_duration = foxy.animator.get_length(&"skill_e", 2.5) / maxf(hammer_skill_speed, 0.01)
		return

	# Chế độ Kiếm: Bật Aura phát sáng trên người Foxy + triệu hồi Bão Kiếm 3 tầng + phát Skill_e_sword1
	_setup_aura()
	# Tiếng "xoẹt" sắc gọn khi kiếm bắt đầu xuất hiện (không xếp chồng loop)
	Sfx.play(&"sword_slash_1", 0.5, 0.03, 1.12)
	# Thiên Phú Kiếm mốc 3 (Endless): giữ E thêm 1,5 s không tốn năng lượng
	_hold_passive_timer = -foxy._endless_param(&"sword_storm_free_hold", 0.0)
	last_sword_storm = foxy.spawn_sword_storm(
		storm_layer_count,
		storm_swords_per_layer,
		storm_orbit_speed,
		storm_ring_radius,
		storm_explosion_multiplier
	)

	_clip1_len = foxy.animator.get_length(&"skill_e_1", 1.5)
	_clip1_duration = _clip1_len / maxf(sword_skill_1_speed * sword_e_hold_charge_speed_mult, 0.05)
	_clip2_len = foxy.animator.get_length(&"skill_e_2", 0.833333)
	_clip2_duration = _clip2_len / maxf(sword_skill_2_speed, 0.05)

	foxy.animator.play(&"skill_e_1", 0.06, 0.0, true)
	if foxy.animator.anim_player != null:
		foxy.animator.anim_player.seek(0.0, true)


func _exit() -> void:
	Sfx.stop_loop(&"sword_storm_loop")
	foxy.set_sword_active(false)
	foxy.set_weapon_trail_active(false)
	_cleanup_aura()
	if last_sword_storm != null and is_instance_valid(last_sword_storm):
		if not last_sword_storm.call("is_finished"):
			last_sword_storm.queue_free()


func _update(delta: float) -> void:
	if _is_fan_mode:
		_update_fan_skill_e(delta)
		return
	if _is_hammer_mode:
		_update_hammer_skill_e(delta)
		return

	foxy.apply_horizontal_velocity(Vector3.ZERO, delta)
	_update_aura(delta)

	var ap := foxy.animator.anim_player
	if not _in_phase_2:
		_phase1_elapsed += delta
		var clip1_name := foxy.animator.get_clip_name(&"skill_e_1")
		if ap != null and not clip1_name.is_empty():
			if ap.current_animation != clip1_name:
				ap.play(clip1_name, 0.0, 0.0)
			if _phase1_elapsed >= _clip1_duration:
				# Giữ cố định tại frame cuối của Skill_e_sword1 khi người chơi vẫn đang giữ phím E
				is_holding_e1_last_frame = true
				ap.seek(maxf(_clip1_len - 0.001, 0.0), true)
			else:
				var r1 := clampf(_phase1_elapsed / maxf(_clip1_duration, 0.01), 0.0, 0.998)
				ap.seek(_clip1_len * r1, true)

		_hold_passive_timer += delta
		var p_interval := maxf(sword_e_hold_passive_interval, 0.05)
		if _hold_passive_timer >= p_interval:
			_hold_passive_timer -= p_interval
			if sword_e_hold_passive_cost > 0:
				if foxy.get_passive() >= sword_e_hold_passive_cost:
					foxy.spend_passive(sword_e_hold_passive_cost)
				else:
					_start_phase_2()
					return

		# Khi người chơi nhả phím E → nối sang animation E 2 (Skill_e_sword2)
		if not foxy.is_skill_e_held() and _phase1_elapsed >= min_phase1_duration:
			_start_phase_2()
	else:
		_phase2_elapsed += delta
		var clip2_name := foxy.animator.get_clip_name(&"skill_e_2")
		var r2 := clampf(_phase2_elapsed / maxf(_clip2_duration, 0.01), 0.0, 1.0)
		foxy.set_weapon_trail_active(r2 >= 0.05 and r2 <= 0.88)

		if ap != null and not clip2_name.is_empty():
			if ap.current_animation != clip2_name:
				ap.play(clip2_name, 0.0, 0.0)
			if r2 >= 1.0:
				# Tạm dừng tại frame cuối của Skill_e_sword2 đợi kiếm rơi xuống cắm thành vòng tròn và phát nổ
				is_waiting_at_e2_last_frame = true
				ap.seek(maxf(_clip2_len - 0.001, 0.0), true)
			else:
				ap.seek(_clip2_len * r2, true)

		# Khi chạy tới frame đưa kiếm lên → kiếm bay xung quanh cũng bay vút lên và lao xuống
		if not _swords_ascended and r2 >= sword_raise_ratio:
			_swords_ascended = true
			if last_sword_storm != null and is_instance_valid(last_sword_storm):
				last_sword_storm.call("trigger_ascend_and_plunge")

		# Chỉ kết thúc Skill_e_sword2 sau khi toàn bộ kiếm đã rơi xuống cắm thành vòng tròn, gây sát thương và phát nổ xong
		if r2 >= 1.0:
			var storm_done := (last_sword_storm == null) or (not is_instance_valid(last_sword_storm)) or bool(last_sword_storm.call("is_finished"))
			if storm_done:
				change_state(next_grounded_state())


func _start_phase_2() -> void:
	_in_phase_2 = true
	_phase2_elapsed = 0.0
	is_holding_e1_last_frame = false
	foxy.set_weapon_trail_active(false, true)
	foxy.animator.play(&"skill_e_2", 0.05, 0.0, true)
	if foxy.animator.anim_player != null:
		foxy.animator.anim_player.seek(0.0, true)


func _update_fan_skill_e(delta: float) -> void:
	_fan_elapsed += delta
	var t := _fan_elapsed / maxf(_fan_duration, 0.01)
	foxy.set_weapon_trail_active(t >= 0.10 and t <= 0.90)
	foxy.apply_horizontal_velocity(Vector3.ZERO, delta)

	if not _tornado_spawned and t >= tornado_spawn_ratio:
		_tornado_spawned = true
		var eff_spawn_dist := maxf(tornado_spawn_distance, _fan_target_dist) if _fan_target_dist > 0.0 else tornado_spawn_distance
		last_tornado = foxy.spawn_fan_tornado(
			eff_spawn_dist,
			tornado_pull_radius,
			tornado_duration,
			tornado_pull_speed,
			tornado_push_from_player_speed,
			tornado_slow_drift_speed
		)

	if _fan_elapsed >= _fan_duration:
		change_state(next_grounded_state())


func _update_hammer_skill_e(delta: float) -> void:
	_hammer_elapsed += delta
	var t := _hammer_elapsed / maxf(_hammer_duration, 0.01)
	foxy.set_weapon_trail_active(t >= 0.10 and t <= 0.90)
	foxy.apply_horizontal_velocity(Vector3.ZERO, delta)

	if not _hammer_chain_spawned and t >= hammer_slam_ratio:
		_hammer_chain_spawned = true
		foxy.trigger_screen_shake(0.28, 0.34, 45.0)
		var eff_step_dist := hammer_step_distance
		var default_reach := hammer_first_explosion_dist + hammer_step_distance * float(maxi(hammer_explosion_count - 1, 1))
		if _hammer_target_dist > default_reach:
			eff_step_dist = (_hammer_target_dist - hammer_first_explosion_dist) / float(maxi(hammer_explosion_count - 1, 1))
		last_hammer_chain = foxy.spawn_hammer_shockwave_chain(
			hammer_explosion_count,
			hammer_first_explosion_dist,
			eff_step_dist,
			hammer_step_interval,
			hammer_base_radius,
			hammer_final_scale_ratio,
			hammer_explosion_push_speed,
			_hammer_cast_dir
		)

	if _hammer_elapsed >= _hammer_duration:
		change_state(next_grounded_state())


func _setup_aura() -> void:
	_cleanup_aura()
	_aura_time = 0.0
	aura_min_seen = 999.0
	aura_max_seen = 0.0

	aura_node = Node3D.new()
	aura_node.name = "FoxyAura"
	var attach_parent: Node3D = foxy.visual_root if foxy.visual_root != null else foxy
	attach_parent.add_child(aura_node)

	_aura_shell_mat = ShaderMaterial.new()
	_aura_shell_mat.shader = KI_AURA_SHADER
	_aura_shell_mat.set_shader_parameter("ki_outer_color", Color(1.0, 0.72, 0.18, 1.0))
	_aura_shell_mat.set_shader_parameter("ki_core_color", Color(1.0, 0.96, 0.72, 1.0))
	_aura_shell_mat.set_shader_parameter("emission_boost", 1.65)
	_aura_shell_mat.set_shader_parameter("alpha_strength", 0.78)
	_aura_shell_mat.set_shader_parameter("rise_speed", 3.6)

	_aura_outer_mat = ShaderMaterial.new()
	_aura_outer_mat.shader = KI_AURA_SHADER
	_aura_outer_mat.set_shader_parameter("ki_outer_color", Color(1.0, 0.45, 0.10, 1.0))
	_aura_outer_mat.set_shader_parameter("ki_core_color", Color(1.0, 0.85, 0.38, 1.0))
	_aura_outer_mat.set_shader_parameter("emission_boost", 1.25)
	_aura_outer_mat.set_shader_parameter("alpha_strength", 0.48)
	_aura_outer_mat.set_shader_parameter("rise_speed", 2.8)
	_aura_outer_mat.set_shader_parameter("phase_offset", 1.7)

	_aura_circle_mat = ShaderMaterial.new()
	_aura_circle_mat.shader = STORM_CIRCLE_SHADER
	_aura_circle_mat.set_shader_parameter("primary_color", Color(0.10, 0.86, 0.98, 1.0))
	_aura_circle_mat.set_shader_parameter("core_color", Color(0.90, 1.0, 1.0, 1.0))
	_aura_circle_mat.set_shader_parameter("backdrop_color", Color(0.02, 0.14, 0.24, 0.68))
	_aura_circle_mat.set_shader_parameter("spin_speed", -1.6)
	_aura_circle_mat.set_shader_parameter("fade_alpha", 0.90)
	_aura_circle_mat.set_shader_parameter("intensity", 1.1)

	var inner_shell := CylinderMesh.new()
	inner_shell.top_radius = 0.62
	inner_shell.bottom_radius = 0.78
	inner_shell.height = 1.85
	inner_shell.radial_segments = 20
	inner_shell.rings = 8
	inner_shell.cap_top = false
	inner_shell.cap_bottom = false
	_aura_inner_mesh = MeshInstance3D.new()
	_aura_inner_mesh.name = "AuraInnerShell"
	_aura_inner_mesh.mesh = inner_shell
	_aura_inner_mesh.material_override = _aura_shell_mat
	_aura_inner_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_inner_mesh.position = Vector3(0.0, 0.92, 0.0)
	aura_node.add_child(_aura_inner_mesh)

	var outer_shell := CylinderMesh.new()
	outer_shell.top_radius = 0.88
	outer_shell.bottom_radius = 1.08
	outer_shell.height = 2.25
	outer_shell.radial_segments = 24
	outer_shell.rings = 8
	outer_shell.cap_top = false
	outer_shell.cap_bottom = false
	_aura_outer_mesh = MeshInstance3D.new()
	_aura_outer_mesh.name = "AuraOuterShell"
	_aura_outer_mesh.mesh = outer_shell
	_aura_outer_mesh.material_override = _aura_outer_mat
	_aura_outer_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_outer_mesh.position = Vector3(0.0, 1.05, 0.0)
	aura_node.add_child(_aura_outer_mesh)

	var circle_plane := PlaneMesh.new()
	circle_plane.size = Vector2(2.4, 2.4)
	_aura_ring_mesh = MeshInstance3D.new()
	_aura_ring_mesh.name = "AuraGroundRing"
	_aura_ring_mesh.mesh = circle_plane
	_aura_ring_mesh.material_override = _aura_circle_mat
	_aura_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_ring_mesh.position = Vector3(0.0, 0.055, 0.0)
	aura_node.add_child(_aura_ring_mesh)

	_aura_light = OmniLight3D.new()
	_aura_light.name = "AuraLight"
	_aura_light.light_color = Color(1.0, 0.72, 0.25)
	_aura_light.omni_range = 4.5
	_aura_light.light_energy = aura_min_intensity
	_aura_light.position = Vector3(0.0, 1.05, 0.0)
	aura_node.add_child(_aura_light)

	# Phủ lớp phát sáng trực tiếp lên model Foxy để cơ thể Foxy tự phát sáng tăng giảm như Aura
	_aura_overlay_mat = StandardMaterial3D.new()
	_aura_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_overlay_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_aura_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_overlay_mat.albedo_color = Color(1.0, 0.68, 0.20, 0.22)
	_aura_overlay_mat.emission_enabled = true
	_aura_overlay_mat.emission = Color(1.0, 0.62, 0.16)
	_aura_overlay_mat.emission_energy_multiplier = aura_min_intensity

	_foxy_meshes.clear()
	var model_root := foxy.get_node_or_null("VisualRoot/Model")
	if model_root != null:
		for child in model_root.find_children("*", "MeshInstance3D", true, false):
			var mi := child as MeshInstance3D
			if mi != null:
				mi.material_overlay = _aura_overlay_mat
				_foxy_meshes.append(mi)

	_update_aura(0.0)


func _update_aura(delta: float) -> void:
	_aura_time += delta
	# Nhịp tăng giảm cường độ liên tục (0.0 .. 1.0)
	var pulse := 0.5 + 0.5 * sin(_aura_time * aura_pulse_speed)
	current_aura_intensity = lerpf(aura_min_intensity, aura_max_intensity, pulse)
	aura_min_seen = minf(aura_min_seen, current_aura_intensity)
	aura_max_seen = maxf(aura_max_seen, current_aura_intensity)

	if _aura_shell_mat != null:
		_aura_shell_mat.set_shader_parameter("emission_boost", lerpf(1.15, 2.25, pulse))
		_aura_shell_mat.set_shader_parameter("alpha_strength", lerpf(0.55, 0.92, pulse))
	if _aura_outer_mat != null:
		_aura_outer_mat.set_shader_parameter("emission_boost", lerpf(0.95, 1.85, pulse))
		_aura_outer_mat.set_shader_parameter("alpha_strength", lerpf(0.32, 0.65, pulse))
	if _aura_circle_mat != null:
		_aura_circle_mat.set_shader_parameter("intensity", lerpf(0.85, 1.45, pulse))
	if _aura_overlay_mat != null:
		_aura_overlay_mat.emission_energy_multiplier = current_aura_intensity
		_aura_overlay_mat.albedo_color.a = lerpf(0.10, 0.30, pulse)
	if _aura_light != null:
		_aura_light.light_energy = current_aura_intensity * 1.35
	if _aura_inner_mesh != null:
		var s_in := lerpf(0.94, 1.10, pulse)
		_aura_inner_mesh.scale = Vector3(s_in, lerpf(0.97, 1.06, pulse), s_in)
	if _aura_outer_mesh != null:
		var s_out := lerpf(0.96, 1.18, 1.0 - pulse * 0.5)
		_aura_outer_mesh.scale = Vector3(s_out, lerpf(0.95, 1.12, pulse), s_out)
	if _aura_ring_mesh != null:
		var s_ring := lerpf(0.90, 1.22, pulse)
		_aura_ring_mesh.scale = Vector3(s_ring, 1.0, s_ring)


func _cleanup_aura() -> void:
	for mi in _foxy_meshes:
		if mi != null and is_instance_valid(mi) and mi.material_overlay == _aura_overlay_mat:
			mi.material_overlay = null
	_foxy_meshes.clear()
	if aura_node != null and is_instance_valid(aura_node):
		aura_node.queue_free()
	aura_node = null
