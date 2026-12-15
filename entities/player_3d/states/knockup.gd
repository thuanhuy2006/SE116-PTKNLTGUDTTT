extends Foxy3DState

## Đòn hất tung / thổi gió / đập búa (Knockup) sau khi giữ chuột trái đủ thời gian rồi thả ra:
## 1. Kiếm (`Knockup`): bật hitbox gây sát thương và hất tung quái lên trời.
## 2. Quạt (`Knockup_fan`): thổi ra một làn gió trắng mờ (`FanWindWave`) cuốn mọi thứ trên đường đi ra xa,
##    càng bay xa càng lan rộng và tan dần.
## 3. Búa (`Knockup_hammer`): đập xuống theo 3 mốc tụ lực từ Hold:
##    - Mốc 1 (0.5s - Aura Xanh): phạm vi tròn rộng (`hammer_tier1_radius`), đẩy lùi nhẹ (`hammer_tier1_push_force`), rung màn hình nhẹ.
##    - Mốc 2 (1.0s - Aura Vàng): phạm vi to hơn (`hammer_tier2_radius`), đẩy lùi xa hơn (`hammer_tier2_push_force`),
##      gây choáng (`hammer_tier2_stun_duration`), rung màn hình vừa.
##    - Mốc 3 (1.5s - Aura Đỏ): phạm vi lớn nhất (`hammer_tier3_radius`), đẩy lùi rất xa (`hammer_tier3_push_force`),
##      đánh ngã (`knockdown = true`) và choáng lâu hơn 1 giây so với Aura Vàng, rung màn hình mạnh nhất.

@export_group("Tốc độ Animation Knockup")
## Tốc độ phát clip Knockup khi cầm kiếm (clip gốc dài 0.5 s)
@export var animation_speed: float = 2.35
## Tốc độ phát clip Knockup_fan khi cầm quạt (clip gốc dài 1.125 s)
@export var fan_animation_speed: float = 2.5
## Tốc độ phát clip Knockup_hammer khi cầm búa (clip gốc dài 2.5 s)
@export var hammer_animation_speed: float = 2.2
## Tốc độ phát clip Knockup_gun khi cầm súng (clip gốc dài 1.5 s)
@export var gun_animation_speed: float = 2.0

@export_group("Knockup Súng - Kameha Xuyên Thấu (Gun Kameha Beam)")
## Mốc tỉ lệ clip `Knockup_gun` khi súng giật lên bắn luồng đạn Kameha xuyên thấu (F02-F03 ≈ 0.08)
@export_range(0.02, 0.6, 0.01) var gun_kameha_fire_ratio: float = 0.08
## Chiều dài luồng đạn Kameha xuyên thấu (m)
@export var gun_kameha_length: float = 13.0
## Bán kính luồng đạn Kameha xuyên thấu (m)
@export var gun_kameha_radius: float = 0.9
## Kameha (Hold Súng) trúng tối đa chừng này quái (gần nhất trước) – 0 = xuyên hết
@export var gun_kameha_max_targets: int = 4

@export_group("Knockup Búa 3 Mốc (Hammer 3-Tier Slam)")
## Tỉ lệ clip `Knockup_hammer` khi búa đập mạnh xuống đất
@export_range(0.5, 0.98, 0.02) var hammer_slam_ratio: float = 0.86
## Tầm tìm quái gần nhất để nhảy parabol tới khi buông Hold Búa (m)
@export var hammer_leap_range: float = 13.0
## Tỉ lệ clip bắt đầu cất người nhảy lên quỹ đạo parabol
@export_range(0.0, 0.4, 0.02) var hammer_leap_start_ratio: float = 0.06
## Độ cao đỉnh vòng cung parabol cơ bản (m) và phần cộng thêm theo cự ly nhảy
@export var hammer_leap_base_height: float = 1.65
@export var hammer_leap_height_per_meter: float = 0.22
## [Mốc 1 - 1s Aura Xanh] Bán kính phạm vi tròn rộng (m)
@export var hammer_tier1_radius: float = 4.2
## [Mốc 1 - 1s Aura Xanh] Lực đẩy lùi nhẹ (m/s)
@export var hammer_tier1_push_force: float = 9.5
## [Mốc 2 - 3s Aura Vàng] Bán kính phạm vi gây dmg to hơn (m)
@export var hammer_tier2_radius: float = 5.6
## [Mốc 2 - 3s Aura Vàng] Lực đẩy lùi xa hơn (m/s)
@export var hammer_tier2_push_force: float = 13.5
## [Mốc 2 - 3s Aura Vàng] Thời gian gây choáng (giây)
@export var hammer_tier2_stun_duration: float = 1.5
## [Mốc 3 - 5s Aura Đỏ] Bán kính phạm vi gây dmg lớn nhất (m)
@export var hammer_tier3_radius: float = 7.5
## [Mốc 3 - 5s Aura Đỏ] Lực đẩy lùi rất xa (m/s)
@export var hammer_tier3_push_force: float = 22.0
## [Mốc 3 - 5s Aura Đỏ] Thời gian choáng cộng thêm so với Aura Vàng (mặc định +1.0 giây)
@export var hammer_tier3_extra_stun: float = 1.0

@export_group("Rung Màn Hình (Screen Shake - Knockup)")
## Tần số lắc màn hình (rad/s)
@export var screen_shake_frequency: float = 45.0
## [Búa Mốc 1 - Aura Xanh] Biên độ lắc màn hình
@export var hammer_tier1_shake_intensity: float = 0.14
## [Búa Mốc 1 - Aura Xanh] Thời gian lắc màn hình (giây)
@export var hammer_tier1_shake_duration: float = 0.22
## [Búa Mốc 2 - Aura Vàng] Biên độ lắc màn hình
@export var hammer_tier2_shake_intensity: float = 0.28
## [Búa Mốc 2 - Aura Vàng] Thời gian lắc màn hình (giây)
@export var hammer_tier2_shake_duration: float = 0.36
## [Búa Mốc 3 - Aura Đỏ] Biên độ lắc màn hình (mạnh nhất)
@export var hammer_tier3_shake_intensity: float = 0.48
## [Búa Mốc 3 - Aura Đỏ] Thời gian lắc màn hình (giây)
@export var hammer_tier3_shake_duration: float = 0.52
## Biên độ lắc màn hình mặc định cho Knockup Kiếm / Quạt
@export var default_knockup_shake_intensity: float = 0.10
@export var default_knockup_shake_duration: float = 0.16

@export_group("Knockup Kiếm & Quạt")
## Tốc độ bước tới khi tung đòn (m/s)
@export var lunge_speed: float = 4.5
@export var lunge_time: float = 0.18
## Lực hất tung quái lên không khi cầm Kiếm (m/s)
@export var knockup_force: float = 9.0
## Tốc độ cuốn quái ra xa của làn gió khi cầm Quạt (m/s)
@export var fan_pushback_force: float = 22.0
## Quãng đường bay tối đa của làn gió khi thả Hold Quạt (m)
@export var fan_wind_max_distance: float = 11.5
## Tỉ lệ clip `Knockup_fan` khi con cáo nhảy lên quay 1 vòng tạo gió tròn hất mọi thứ xung quanh ra xa
@export_range(0.15, 0.65, 0.02) var fan_spin_wind_ratio: float = 0.36
## Bán kính gió tròn quanh con cáo khi nhảy xoay 1 vòng trong `Knockup_fan` (m)
@export var fan_spin_wind_radius: float = 3.6
## Lực hất mọi thứ ra xa khỏi con cáo của gió tròn khi nhảy xoay 1 vòng (m/s)
@export var fan_spin_push_force: float = 15.0
## Tỉ lệ clip `Knockup_fan` khi con cáo quay xong 1 vòng và quạt xuống để phóng làn gió đẩy lùi về phía trước
@export_range(0.65, 0.95, 0.02) var fan_wind_spawn_ratio: float = 0.80
@export var fan_pushback_radius: float = 4.8
## Tầm tự tìm mục tiêu khi buông Hold Kiếm (ngang tầm chiêu E của Quạt)
@export var sword_detect_range: float = 18.5
## Tỉ lệ clip `Knockup` khi chém ra luồng kiếm khí Getsuga Tenshou
@export_range(0.05, 0.8, 0.02) var sword_getsuga_spawn_ratio: float = 0.28
@export var hit_start_ratio: float = 0.10
@export var hit_end_ratio: float = 0.82
@export_group("")

## Mốc tụ lực của Búa được truyền sang từ state Hold (1 = Xanh, 2 = Vàng, 3 = Đỏ)
var hammer_charge_tier: int = 1
var last_hammer_slam_radius: float = 0.0
var last_hammer_slam_push: float = 0.0
var last_hammer_slam_stun: float = 0.0
var last_hammer_slam_knockdown: bool = false
var last_hammer_crater: Node3D = null

var _elapsed: float = 0.0
var _duration: float = 0.4
var _clip_len: float = 0.5
var _speed: float = 1.25
var _struck: bool = false
var _spin_wind_spawned: bool = false
var _wind_spawned: bool = false
var _kameha_spawned: bool = false
var _getsuga_spawned: bool = false
var fan_spin_wind_triggered: bool = false
var last_wind_wave: Node3D = null
var last_kameha_beam: Node3D = null
var _hammer_leap_active: bool = false
var _leap_start: Vector3 = Vector3.ZERO
var _leap_landing: Vector3 = Vector3.ZERO
var _leap_height: float = 1.65
var last_hammer_leap_target: Node3D = null
var last_hammer_leap_peak_y: float = 0.0


func _enter() -> void:
	foxy.clear_fan_sweep_hits()
	_elapsed = 0.0
	_struck = false
	_spin_wind_spawned = false
	_wind_spawned = false
	_kameha_spawned = false
	_getsuga_spawned = false
	fan_spin_wind_triggered = false
	last_wind_wave = null
	last_kameha_beam = null
	foxy.last_getsuga_wave = null
	foxy.last_sword_knockup_target = null
	_hammer_leap_active = false
	last_hammer_leap_target = null
	last_hammer_leap_peak_y = obj.global_position.y
	foxy.set_sword_active(false)
	foxy.set_weapon_trail_override(false)
	foxy.set_weapon_trail_active(false, true)
	var dir := foxy.get_move_direction()
	var mouse_dir := foxy.get_mouse_aim_direction()
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		if mouse_dir != Vector3.ZERO:
			foxy.face_direction(mouse_dir, true)
		elif dir != Vector3.ZERO:
			foxy.face_direction(dir, true)
		foxy.set_gun_kameha_lighting(true, 1.0, true)
		_speed = gun_animation_speed
	elif foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		_speed = hammer_animation_speed
		var tier := clampi(hammer_charge_tier, 1, 3)
		var tier_col := _hammer_tier_color(tier)
		foxy.set_weapon_trail_override(true, tier_col, tier_col.lerp(Color.WHITE, 0.28), 1.0 + float(tier - 1) * 0.14)
		_setup_hammer_parabolic_leap(dir)
	elif foxy.current_weapon == Foxy3D.WEAPON_FAN:
		if mouse_dir != Vector3.ZERO:
			foxy.face_direction(mouse_dir, true)
		elif dir != Vector3.ZERO:
			foxy.face_direction(dir, true)
		_speed = fan_animation_speed
	else:
		if mouse_dir != Vector3.ZERO:
			foxy.face_direction(mouse_dir, true)
		elif dir != Vector3.ZERO:
			foxy.face_direction(dir, true)
		_speed = animation_speed
	_clip_len = foxy.animator.get_length(&"knockup", 0.5)
	_duration = _clip_len / maxf(_speed, 0.05)
	foxy.animator.play(&"knockup", 0.04, _speed, true)


func _setup_hammer_parabolic_leap(dir: Vector3) -> void:
	_leap_start = obj.global_position
	_leap_landing = _leap_start
	var max_leap_r := maxf(hammer_leap_range, foxy.hammer_knockup_leap_range)
	var mouse_res := foxy.get_mouse_aim_world_position()
	var hop_dir := Vector3.ZERO
	var hop_dist := 1.2
	if bool(mouse_res.get("valid", false)):
		var m_pos: Vector3 = mouse_res["pos"]
		var to := Vector3(m_pos.x - _leap_start.x, 0.0, m_pos.z - _leap_start.z)
		if to.length_squared() > 0.01:
			hop_dir = to.normalized()
			hop_dist = clampf(to.length(), 0.6, max_leap_r)
			foxy.face_direction(hop_dir, true)
	if hop_dir == Vector3.ZERO:
		if dir != Vector3.ZERO:
			foxy.face_direction(dir, true)
		hop_dir = foxy.forward().normalized()
		hop_dist = 1.2

	if obj.is_inside_tree() and obj.get_world_3d() != null and hop_dist > 0.05:
		var q := PhysicsRayQueryParameters3D.create(_leap_start + Vector3.UP * 0.6, _leap_start + Vector3.UP * 0.6 + hop_dir * (hop_dist + 0.4), 1)
		q.exclude = [obj.get_rid()]
		var hit := obj.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit.position
			var wall_dist := Vector2(hit_pos.x - _leap_start.x, hit_pos.z - _leap_start.z).length()
			hop_dist = clampf(wall_dist - 0.55, 0.0, hop_dist)

	_leap_landing = _leap_start + hop_dir * hop_dist
	var ground_hop := foxy.project_to_ground(_leap_landing)
	if absf(ground_hop.y - _leap_start.y) <= 3.0:
		_leap_landing.y = ground_hop.y

	var horiz_dist := Vector2(_leap_landing.x - _leap_start.x, _leap_landing.z - _leap_start.z).length()
	_leap_height = clampf(hammer_leap_base_height + horiz_dist * hammer_leap_height_per_meter, 1.5, 4.2)
	_hammer_leap_active = true
	obj.ignore_gravity = true
	if obj.knockback_timer <= 0.0:
		obj.velocity = Vector3.ZERO


func _exit() -> void:
	obj.ignore_gravity = false
	foxy.set_sword_active(false)
	foxy.set_weapon_trail_active(false)
	foxy.set_weapon_trail_override(false)
	foxy.set_gun_kameha_lighting(false)


func _update(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / maxf(_duration, 0.01), 0.0, 1.0)
	foxy.set_weapon_trail_active(foxy.current_weapon != Foxy3D.WEAPON_GUN and t >= 0.05 and t <= 0.90)

	if foxy.current_weapon == Foxy3D.WEAPON_HAMMER and _hammer_leap_active:
		last_hammer_leap_peak_y = maxf(last_hammer_leap_peak_y, obj.global_position.y)
		if not _struck and t < hammer_slam_ratio:
			obj.ignore_gravity = true
			if t < hammer_leap_start_ratio:
				if obj.knockback_timer <= 0.0:
					obj.velocity = Vector3.ZERO
			else:
				var t_next := clampf((_elapsed + delta) / maxf(_duration, 0.01), 0.0, hammer_slam_ratio)
				var u := clampf((t_next - hammer_leap_start_ratio) / maxf(hammer_slam_ratio - hammer_leap_start_ratio, 0.05), 0.0, 1.0)
				var desired_x := lerpf(_leap_start.x, _leap_landing.x, u)
				var desired_z := lerpf(_leap_start.z, _leap_landing.z, u)
				var desired_y := lerpf(_leap_start.y, _leap_landing.y, u) + 4.0 * _leap_height * u * (1.0 - u)
				if obj.knockback_timer <= 0.0:
					obj.velocity = (Vector3(desired_x, desired_y, desired_z) - obj.global_position) / maxf(delta, 0.0001)
		else:
			obj.ignore_gravity = false
			if obj.knockback_timer <= 0.0:
				obj.velocity.x = 0.0
				obj.velocity.z = 0.0
				obj.velocity.y = minf(obj.velocity.y, -2.0)
	elif obj.knockback_timer <= 0.0:
		var k := clampf(1.0 - _elapsed / maxf(lunge_time, 0.01), 0.0, 1.0)
		var v := foxy.forward() * lunge_speed * k
		if foxy.current_weapon == Foxy3D.WEAPON_GUN:
			# Knockup_gun giật lùi nhẹ khi khai hỏa tia Kameha
			v = -foxy.forward() * (lunge_speed * 0.35) * k
		obj.velocity.x = v.x
		obj.velocity.z = v.z

	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		var light_fade := clampf((1.0 - t) / 0.30, 0.0, 1.0)
		foxy.set_gun_kameha_lighting(true, light_fade, true)
		if not _kameha_spawned and t >= gun_kameha_fire_ratio:
			_kameha_spawned = true
			_struck = true
			var m_dir := foxy.get_mouse_aim_direction()
			if m_dir != Vector3.ZERO:
				foxy.face_direction(m_dir, true)
			foxy.trigger_screen_shake(default_knockup_shake_intensity * 1.6, default_knockup_shake_duration * 1.4, screen_shake_frequency)
			last_kameha_beam = foxy.spawn_gun_kameha_beam(foxy.forward(), gun_kameha_length, gun_kameha_radius)
			if last_kameha_beam != null:
				last_kameha_beam.set("max_targets", gun_kameha_max_targets)
	elif foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		if not _struck and t >= hammer_slam_ratio:
			_struck = true
			foxy.strike_objects()
			_execute_hammer_tier_slam()
	elif foxy.current_weapon == Foxy3D.WEAPON_FAN:
		# Nhịp 1: Khi con cáo nhảy lên quay 1 vòng → tạo gió tròn quanh con cáo hất mọi thứ ra xa
		if not _spin_wind_spawned and t >= fan_spin_wind_ratio:
			_spin_wind_spawned = true
			fan_spin_wind_triggered = true
			foxy.spawn_fan_circle_wind_burst(fan_spin_wind_radius, fan_spin_push_force, false)
		# Nhịp 2: Khi con cáo quay xong 1 vòng và quạt xuống → mới tạo làn gió đẩy lùi về phía trước
		if not _wind_spawned and t >= fan_wind_spawn_ratio:
			_wind_spawned = true
			_struck = true
			foxy.strike_objects()
			foxy.trigger_screen_shake(default_knockup_shake_intensity, default_knockup_shake_duration, screen_shake_frequency)
			last_wind_wave = foxy.spawn_fan_wind_wave(true, fan_wind_max_distance, fan_pushback_force)
	else:
		var active := t >= hit_start_ratio and t <= hit_end_ratio
		foxy.set_sword_active(active)
		if active and not _struck:
			_struck = true
			foxy.strike_objects()
			foxy.trigger_screen_shake(default_knockup_shake_intensity, default_knockup_shake_duration, screen_shake_frequency)
			foxy.knockup_enemies_in_front(knockup_force)
		if not _getsuga_spawned and t >= sword_getsuga_spawn_ratio:
			_getsuga_spawned = true
			var wave_dist := maxf(sword_detect_range, foxy.skill_e_detect_radius) + 1.0
			# con trỏ trên thân Rồng Đỏ (màn boss Núi) → quay về phía đó, sóng kiếm bay tới đúng điểm con trỏ
			if bool(foxy.get_mouse_body_aim()["valid"]):
				var aim_dir := foxy.get_mouse_aim_direction()
				if aim_dir != Vector3.ZERO:
					foxy.face_direction(aim_dir, true)
			foxy.spawn_sword_getsuga_wave(foxy.forward(), float(foxy.sword_damage) * foxy.sword_hold_wave_mult, wave_dist)

	if _elapsed >= _duration:
		change_state(next_grounded_state())


func _hammer_tier_color(tier: int) -> Color:
	if tier == 2:
		return Color(1.0, 0.85, 0.16)
	elif tier >= 3:
		return Color(1.0, 0.20, 0.18)
	return Color(0.20, 0.95, 0.42)


func _execute_hammer_tier_slam() -> void:
	var tier := clampi(hammer_charge_tier, 1, 3)
	var radius := hammer_tier1_radius
	var push := hammer_tier1_push_force
	var stun := 0.0
	var knockdown := false
	var shake_amp := hammer_tier1_shake_intensity
	var shake_dur := hammer_tier1_shake_duration
	var col := _hammer_tier_color(tier)

	if tier == 2:
		radius = hammer_tier2_radius
		push = hammer_tier2_push_force
		stun = hammer_tier2_stun_duration
		knockdown = false
		shake_amp = hammer_tier2_shake_intensity
		shake_dur = hammer_tier2_shake_duration
	elif tier >= 3:
		radius = hammer_tier3_radius
		push = hammer_tier3_push_force
		stun = hammer_tier2_stun_duration + hammer_tier3_extra_stun
		knockdown = true
		shake_amp = hammer_tier3_shake_intensity
		shake_dur = hammer_tier3_shake_duration

	last_hammer_slam_radius = radius
	last_hammer_slam_push = push
	last_hammer_slam_stun = stun
	last_hammer_slam_knockdown = knockdown

	foxy.trigger_screen_shake(shake_amp, shake_dur, screen_shake_frequency)
	foxy.hammer_knockup_slam(radius, push, stun, knockdown, col, tier)
	last_hammer_crater = foxy.last_hammer_crater
