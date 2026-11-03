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
## Lướt trên không ngắn hơn lướt trên đất (mọi vũ khí): 0,12 s × dash_speed 20 ≈ 2,4 m.
## Lướt trên đất giữ dài để né trong combat; lướt trên không ngắn để không nhảy + lướt vượt được khe ≥ 10 m
## (quy ước làm màn: khe ≤ 8 m vượt được bằng nhảy + lướt, khe ≥ 10 m cần cầu / câu đố).
@export var air_dash_duration: float = 0.12

@export_group("Gió Tròn Trên Đường Dash Của Quạt (Dash_fan Wind Spam)")
## Chu kỳ spam vòng gió tròn hất quái trên đường dash khi cầm Quạt (giây)
@export var fan_dash_wind_interval: float = 0.07
## Bán kính vòng gió tròn hất văng quái quanh Foxy khi `Dash_fan` (m)
@export var fan_dash_wind_radius: float = 2.8
## Lực hất văng mọi thứ ra xa khỏi đường dash của Quạt (m/s)
@export var fan_dash_wind_push_force: float = 14.5
@export_group("")

var fan_dash_burst_count: int = 0
var _elapsed: float = 0.0
var _active_duration: float = 0.28
var _dash_dir: Vector3 = Vector3.BACK
var _queued_attack: bool = false
var _next_fan_wind_time: float = 0.0


func _enter() -> void:
	_elapsed = 0.0
	_queued_attack = false
	_next_fan_wind_time = 0.0
	fan_dash_burst_count = 0
	foxy.consume_dash()
	var dir := foxy.get_move_direction()
	if dir != Vector3.ZERO:
		foxy.face_direction(dir, true)
		_dash_dir = dir.normalized()
	else:
		_dash_dir = foxy.forward().normalized()
	var in_air := not obj.is_on_floor()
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
	var clip_len := foxy.animator.get_length(&"dash", 1.0)
	var speed := clip_len / maxf(_active_duration, 0.05)
	foxy.animator.play(&"dash", 0.05, speed, true)

	if foxy.current_weapon == Foxy3D.WEAPON_FAN:
		foxy.spawn_fan_circle_wind_burst(fan_dash_wind_radius, fan_dash_wind_push_force, false)
		fan_dash_burst_count += 1
		_next_fan_wind_time = fan_dash_wind_interval


func _exit() -> void:
	obj.ignore_gravity = false
	_queued_attack = false


func _update(delta: float) -> void:
	_elapsed += delta
	# Khi cầm Quạt (Fan): chuột phải chỉ thực hiện Dash_fan, nhấn chuột trái không chuyển sang Attack_Dash,
	# đồng thời liên tục tạo gió tròn hất mọi thứ ra trên đường dash (kiểu spam)
	if foxy.current_weapon == Foxy3D.WEAPON_FAN:
		while _elapsed >= _next_fan_wind_time:
			foxy.spawn_fan_circle_wind_burst(fan_dash_wind_radius, fan_dash_wind_push_force, false)
			fan_dash_burst_count += 1
			_next_fan_wind_time += maxf(fan_dash_wind_interval, 0.02)
	else:
		if is_action_pressed("attack") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_queued_attack = true

		if _queued_attack and fsm.states.has("attack_dash"):
			change_state(fsm.states.attack_dash)
			return

	if obj.knockback_timer <= 0.0:
		obj.velocity.x = _dash_dir.x * foxy.dash_speed
		obj.velocity.z = _dash_dir.z * foxy.dash_speed
		obj.velocity.y = 0.0

	if _elapsed >= _active_duration:
		change_state(next_grounded_state())
