extends Foxy3DState

## Đòn hất tung / thổi gió / đập búa (Knockup) sau khi giữ chuột trái đủ thời gian rồi thả ra:
## 1. Kiếm (`Knockup`): bật hitbox gây sát thương và hất tung quái lên trời.
## 2. Quạt (`Knockup_fan`): thổi ra một làn gió trắng mờ (`FanWindWave`) cuốn mọi thứ trên đường đi ra xa,
##    càng bay xa càng lan rộng và tan dần.
## 3. Búa (`Knockup_hammer`): đập xuống theo 3 mốc tụ lực từ Hold:
##    - Mốc 1 (1s - Aura Xanh): phạm vi tròn rộng (`hammer_tier1_radius`), đẩy lùi nhẹ (`hammer_tier1_push_force`), rung màn hình nhẹ.
##    - Mốc 2 (3s - Aura Vàng): phạm vi to hơn (`hammer_tier2_radius`), đẩy lùi xa hơn (`hammer_tier2_push_force`),
##      gây choáng (`hammer_tier2_stun_duration`), rung màn hình vừa.
##    - Mốc 3 (5s - Aura Đỏ): phạm vi lớn nhất (`hammer_tier3_radius`), đẩy lùi rất xa (`hammer_tier3_push_force`),
##      đánh ngã (`knockdown = true`) và choáng lâu hơn 1 giây so với Aura Vàng, rung màn hình mạnh nhất.

@export_group("Tốc độ Animation Knockup")
## Tốc độ phát clip Knockup khi cầm kiếm (clip gốc dài 0.5 s)
@export var animation_speed: float = 1.25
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
@export var gun_kameha_length: float = 18.0
## Bán kính luồng đạn Kameha xuyên thấu (m)
@export var gun_kameha_radius: float = 1.15

@export_group("Knockup Búa 3 Mốc (Hammer 3-Tier Slam)")
## Tỉ lệ clip `Knockup_hammer` khi búa đập mạnh xuống đất
@export_range(0.5, 0.98, 0.02) var hammer_slam_ratio: float = 0.86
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
@export var hit_start_ratio: float = 0.10
@export var hit_end_ratio: float = 0.82
@export_group("")

## Mốc tụ lực của Búa được truyền sang từ state Hold (1 = Xanh, 2 = Vàng, 3 = Đỏ)
var hammer_charge_tier: int = 1
var last_hammer_slam_radius: float = 0.0
var last_hammer_slam_push: float = 0.0
var last_hammer_slam_stun: float = 0.0
var last_hammer_slam_knockdown: bool = false

var _elapsed: float = 0.0
var _duration: float = 0.4
var _clip_len: float = 0.5
var _speed: float = 1.25
var _struck: bool = false
var _spin_wind_spawned: bool = false
var _wind_spawned: bool = false
var _kameha_spawned: bool = false
var fan_spin_wind_triggered: bool = false
var last_wind_wave: Node3D = null
var last_kameha_beam: Node3D = null


func _enter() -> void:
	_elapsed = 0.0
	_struck = false
	_spin_wind_spawned = false
	_wind_spawned = false
	_kameha_spawned = false
	fan_spin_wind_triggered = false
	last_wind_wave = null
	last_kameha_beam = null
	foxy.set_sword_active(false)
	var dir := foxy.get_move_direction()
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		foxy.aim_at_nearest_enemy()
		_speed = gun_animation_speed
	elif foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		if dir != Vector3.ZERO:
			foxy.face_direction(dir, true)
		_speed = hammer_animation_speed
	elif foxy.current_weapon == Foxy3D.WEAPON_FAN:
		if dir != Vector3.ZERO:
			foxy.face_direction(dir, true)
		_speed = fan_animation_speed
	else:
		if dir != Vector3.ZERO:
			foxy.face_direction(dir, true)
		_speed = animation_speed
	_clip_len = foxy.animator.get_length(&"knockup", 0.5)
	_duration = _clip_len / maxf(_speed, 0.05)
	foxy.animator.play(&"knockup", 0.04, _speed, true)


func _exit() -> void:
	foxy.set_sword_active(false)


func _update(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / maxf(_duration, 0.01), 0.0, 1.0)

	if obj.knockback_timer <= 0.0:
		var k := clampf(1.0 - _elapsed / maxf(lunge_time, 0.01), 0.0, 1.0)
		var v := foxy.forward() * lunge_speed * k
		if foxy.current_weapon == Foxy3D.WEAPON_GUN:
			# Knockup_gun giật lùi nhẹ khi khai hỏa tia Kameha
			v = -foxy.forward() * (lunge_speed * 0.35) * k
		obj.velocity.x = v.x
		obj.velocity.z = v.z

	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		if not _kameha_spawned and t >= gun_kameha_fire_ratio:
			_kameha_spawned = true
			_struck = true
			foxy.aim_at_nearest_enemy()
			foxy.trigger_screen_shake(default_knockup_shake_intensity * 1.6, default_knockup_shake_duration * 1.4, screen_shake_frequency)
			last_kameha_beam = foxy.spawn_gun_kameha_beam(foxy.forward(), gun_kameha_length, gun_kameha_radius)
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

	if _elapsed >= _duration:
		change_state(next_grounded_state())


func _execute_hammer_tier_slam() -> void:
	var tier := clampi(hammer_charge_tier, 1, 3)
	var radius := hammer_tier1_radius
	var push := hammer_tier1_push_force
	var stun := 0.0
	var knockdown := false
	var shake_amp := hammer_tier1_shake_intensity
	var shake_dur := hammer_tier1_shake_duration
	var col := Color(0.20, 0.95, 0.42)

	if tier == 2:
		radius = hammer_tier2_radius
		push = hammer_tier2_push_force
		stun = hammer_tier2_stun_duration
		knockdown = false
		shake_amp = hammer_tier2_shake_intensity
		shake_dur = hammer_tier2_shake_duration
		col = Color(1.0, 0.85, 0.16)
	elif tier >= 3:
		radius = hammer_tier3_radius
		push = hammer_tier3_push_force
		stun = hammer_tier2_stun_duration + hammer_tier3_extra_stun
		knockdown = true
		shake_amp = hammer_tier3_shake_intensity
		shake_dur = hammer_tier3_shake_duration
		col = Color(1.0, 0.20, 0.18)

	last_hammer_slam_radius = radius
	last_hammer_slam_push = push
	last_hammer_slam_stun = stun
	last_hammer_slam_knockdown = knockdown

	foxy.trigger_screen_shake(shake_amp, shake_dur, screen_shake_frequency)
	foxy.hammer_knockup_slam(radius, push, stun, knockdown, col)
