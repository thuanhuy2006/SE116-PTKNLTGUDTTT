extends Foxy3DState

## Lướt nhanh về phía trước (chuột phải / action "dash", clip "Dash", "Dash_fan", "Dash_hammer").
## - Kiếm & Búa: trong lúc đang Dash nếu nhấn chuột trái ("attack") → nối sang `Attack_Dash` (`Attack_Dash` cho Kiếm, `Hammer_dash` cho Búa).
## - Quạt (`Fan`): chỉ thực hiện `Dash_fan` (không nối sang `Attack_Dash`), nhưng liên tục tạo gió tròn
##   hất văng mọi thứ xung quanh ra xa dọc theo suốt đường dash (kiểu spam).

## Thời lượng thực hiện cú lướt mặc định khi cầm Kiếm (giây)
@export var dash_duration: float = 0.28
## Thời lượng thực hiện cú lướt khi cầm Quạt (clip Dash_fan)
@export var fan_dash_duration: float = 0.42
## Thời lượng thực hiện cú lướt khi cầm Búa (clip Dash_hammer)
@export var hammer_dash_duration: float = 0.28
## Lướt trên không ngắn hơn lướt trên đất (mọi vũ khí): 0,2 s (~3,5 m). Trong lúc lướt trên không vẫn rơi nhẹ
## (`air_dash_gravity_scale` 75% trọng lực, không lơ lửng) để nhảy + lướt không vượt được khe ≥ 10 m
## (quy ước làm màn: khe ≤ 8 m vượt được bằng nhảy + lướt, khe ≥ 10 m cần cầu / câu đố).
@export var air_dash_duration: float = 0.2
## Tỉ lệ trọng lực trong lúc lướt trên không (0 = lơ lửng như lướt đất)
@export_range(0.0, 1.0, 0.05) var air_dash_gravity_scale: float = 0.75
## Tốc độ ngang còn lại khi hết lướt (m/s) – xấp xỉ tốc độ chạy, để lướt không để lại quán tính trượt dài
## (trên đất: không trượt thêm ~3 m; trên không: không bay tiếp với 20 m/s → nhảy + lướt không vượt được khe ≥ 10 m)
@export var exit_speed: float = 6.5
## Khoảng cuối cú lướt (giây) giảm dần từ dash_speed về exit_speed (mượt, không khựng)
@export var ease_out_time: float = 0.07
## Tỉ lệ thời gian đầu để animation lướt chạy tới frame cuối (0.3 đầu đi hết clip, phần còn lại giữ pose cuối)
@export_range(0.02, 1.0, 0.02) var anim_reach_end_ratio: float = 0.3

@export_group("Gió Tròn Trên Đường Dash Của Quạt (Dash_fan Wind Spam)")
## Chu kỳ spam vòng gió tròn hất quái trên đường dash khi cầm Quạt (giây)
@export var fan_dash_wind_interval: float = 0.07
## Bán kính vòng gió tròn hất văng quái quanh Foxy khi `Dash_fan` (m)
@export var fan_dash_wind_radius: float = 2.8
## Lực hất văng mọi thứ ra xa khỏi đường dash của Quạt (m/s)
@export var fan_dash_wind_push_force: float = 14.5
@export_group("")

var fan_dash_burst_count: int = 0
var last_dash_vfx: Node3D = null
var dash_vfx_count: int = 0
var _elapsed: float = 0.0
var _active_duration: float = 0.28
var _dash_dir: Vector3 = Vector3.BACK
var _queued_attack: bool = false
var _next_fan_wind_time: float = 0.0
var _in_air := false


func _enter() -> void:
	_elapsed = 0.0
	_queued_attack = false
	_next_fan_wind_time = 0.0
	fan_dash_burst_count = 0
	foxy.consume_dash()
	Sfx.play(&"dash", -1.5, 0.06)
	foxy.set_sprinting(foxy.stamina > 0.0)
	var dir := foxy.get_move_direction()
	if dir != Vector3.ZERO:
		foxy.face_direction(dir, true)
		_dash_dir = dir.normalized()
	else:
		_dash_dir = foxy.forward().normalized()
	var in_air := not obj.is_on_floor()
	_in_air = in_air
	obj.ignore_gravity = true
	obj.velocity.y = 0.0
	if foxy.current_weapon == Foxy3D.WEAPON_FAN:
		_active_duration = fan_dash_duration
	elif foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		_active_duration = hammer_dash_duration
	else:
		_active_duration = dash_duration
	if in_air:
		_active_duration = minf(_active_duration, air_dash_duration)
	if foxy.current_weapon == Foxy3D.WEAPON_FAN:
		var clip_len := foxy.animator.get_length(&"dash", 1.0)
		var speed := clip_len / maxf(_active_duration, 0.05)
		foxy.animator.play(&"dash", 0.05, speed, true)
	else:
		foxy.animator.play_quick_hold(&"dash", _active_duration * anim_reach_end_ratio, -1.0, true)

	last_dash_vfx = foxy.spawn_dash_vfx(_dash_dir, _active_duration, in_air)
	if last_dash_vfx != null:
		dash_vfx_count += 1

	_fan_wind = foxy.current_weapon == Foxy3D.WEAPON_FAN and foxy.skill_ok("dash", Foxy3D.WEAPON_FAN, false)
	if foxy.current_weapon == Foxy3D.WEAPON_FAN:
		foxy.set_weapon_trail_active(true, true)
	if _fan_wind:
		foxy.spawn_fan_circle_wind_burst(fan_dash_wind_radius, fan_dash_wind_push_force, false)
		fan_dash_burst_count += 1
		_next_fan_wind_time = fan_dash_wind_interval


var _fan_wind := false   # đã mở ô Lướt gió → cú lướt cầm Quạt bung vòng gió


func _exit() -> void:
	obj.ignore_gravity = false
	_queued_attack = false
	foxy.set_weapon_trail_active(false)
	if is_instance_valid(last_dash_vfx) and last_dash_vfx.has_method("stop_emitting"):
		last_dash_vfx.call("stop_emitting")


func _update(delta: float) -> void:
	_elapsed += delta
	# Khi cầm Quạt (Fan): chuột phải chỉ thực hiện Dash_fan, nhấn chuột trái không chuyển sang Attack_Dash,
	# đồng thời liên tục tạo gió tròn hất mọi thứ ra trên đường dash (kiểu spam)
	if foxy.current_weapon == Foxy3D.WEAPON_FAN:
		# Lướt gió (ô "dash" của cây Quạt) chưa mở thì chỉ lướt thường, không bung gió
		while _fan_wind and _elapsed >= _next_fan_wind_time:
			foxy.spawn_fan_circle_wind_burst(fan_dash_wind_radius, fan_dash_wind_push_force, false)
			fan_dash_burst_count += 1
			_next_fan_wind_time += maxf(fan_dash_wind_interval, 0.02)
	else:
		if is_action_pressed("attack") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_queued_attack = true

		# Chém lướt là kỹ năng mở khóa sau; chưa mở thì giữ lệnh chém tới khi hết lướt (ra đòn chém thường)
		if _queued_attack and foxy.dash_attack_unlocked and foxy.skill_ok("dash", foxy.current_weapon, false) and fsm.states.has("attack_dash"):
			change_state(fsm.states.attack_dash)
			return

	if obj.knockback_timer <= 0.0:
		var spd := _speed_at(_elapsed)
		obj.velocity.x = _dash_dir.x * spd
		obj.velocity.z = _dash_dir.z * spd
		if _in_air and air_dash_gravity_scale > 0.0:
			obj.velocity.y -= obj.gravity * air_dash_gravity_scale * delta
		else:
			obj.velocity.y = 0.0

	if _in_air and obj.is_on_floor() and _elapsed > 0.05:
		_active_duration = minf(_active_duration, _elapsed)   # chạm đất giữa cú lướt trên không → dừng lướt
	if _elapsed >= _active_duration:
		if obj.knockback_timer <= 0.0:
			var h := Vector3(obj.velocity.x, 0.0, obj.velocity.z).limit_length(exit_speed)
			obj.velocity.x = h.x
			obj.velocity.z = h.z
		if _queued_attack and obj.is_on_floor() and fsm.states.has("attack") and foxy.current_weapon != Foxy3D.WEAPON_FAN:
			change_state(fsm.states.attack)
			return
		change_state(next_grounded_state())


## Tốc độ lướt theo thời gian: giữ dash_speed, khoảng cuối (ease_out_time) giảm mượt về exit_speed
func _speed_at(t: float) -> float:
	var ease_t := minf(ease_out_time, _active_duration * 0.5)
	var start := _active_duration - ease_t
	if t <= start or ease_t <= 0.0:
		return foxy.dash_speed
	var k := clampf((t - start) / ease_t, 0.0, 1.0)
	return lerpf(foxy.dash_speed, exit_speed, k * k * (3.0 - 2.0 * k))
