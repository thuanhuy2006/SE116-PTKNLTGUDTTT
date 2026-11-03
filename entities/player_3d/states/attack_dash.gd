extends Foxy3DState

## Đòn chém lướt / đập lướt (khi đang Dash mà nhấn chuột trái / "attack"):
## - Kiếm (`Attack_Dash`): lướt tới phía trước và bật vùng sát thương kiếm.
## - Búa (`Hammer_dash`): lướt tới và khi búa đập xuống đất thì gây sát thương hình tròn
##   tại vị trí búa đập xuống kèm rung màn hình nhẹ, đẩy lùi và làm chậm 1 giây.
## - Quạt (`Fan`): không có Attack_Dash (chỉ có Dash_fan).

## Tốc độ phát clip Attack_Dash (clip gốc dài 0.75 s)
@export var animation_speed: float = 1.8
## Tốc độ phát clip Hammer_dash khi cầm búa (clip gốc dài 1.0 s)
@export var hammer_animation_speed: float = 1.8
## Tốc độ lướt tới đầu đòn Attack_Dash (m/s)
@export var lunge_speed: float = 10.5
## Thời gian giảm tốc cú lướt tới (giây)
@export var lunge_time: float = 0.28
## Đang ở trên không thì cú lướt tới chỉ còn tỉ lệ này (đi cùng lướt trên không ngắn của Dash)
@export var air_lunge_scale: float = 0.4
## Mốc tỉ lệ clip bật / tắt hitbox khi cầm Kiếm
@export var hit_start_ratio: float = 0.12
@export var hit_end_ratio: float = 0.82

@export_group("Hammer_dash (Đập Búa Khi Lướt)")
## Tỉ lệ clip `Hammer_dash` khi búa đập xuống đất
@export_range(0.5, 0.95, 0.02) var hammer_slam_ratio: float = 0.82
## Khoảng cách vị trí búa đập xuống phía trước mặt Foxy (m)
@export var hammer_dash_forward_offset: float = 1.25
## Bán kính hình tròn gây sát thương tại vị trí búa đập xuống (m)
@export var hammer_dash_radius: float = 2.6
## Lực đẩy lùi khi búa đập xuống trong `Hammer_dash` (m/s)
@export var hammer_dash_push_force: float = 10.5
## Biên độ rung màn hình nhẹ khi `Hammer_dash` đập xuống
@export var hammer_dash_shake_intensity: float = 0.14
## Thời gian rung màn hình nhẹ khi `Hammer_dash` đập xuống (giây)
@export var hammer_dash_shake_duration: float = 0.20
@export_group("")

var _elapsed: float = 0.0
var _duration: float = 0.42
var _clip_len: float = 0.75
var _speed: float = 1.8
var _struck: bool = false
var _lunge_dir: Vector3 = Vector3.BACK
var _lunge: float = 10.5


func _enter() -> void:
	_elapsed = 0.0
	_struck = false
	foxy.set_sword_active(false)
	foxy.clear_hammer_swing_hits()
	var dir := foxy.get_move_direction()
	if dir != Vector3.ZERO:
		foxy.face_direction(dir, true)
		_lunge_dir = dir.normalized()
	else:
		_lunge_dir = foxy.forward().normalized()
	_speed = hammer_animation_speed if foxy.current_weapon == Foxy3D.WEAPON_HAMMER else animation_speed
	_clip_len = foxy.animator.get_length(&"attack_dash", 0.75)
	_duration = _clip_len / maxf(_speed, 0.05)
	foxy.animator.play(&"attack_dash", 0.05, _speed, true)
	_lunge = lunge_speed * (air_lunge_scale if not obj.is_on_floor() else 1.0)
	if obj.knockback_timer <= 0.0:
		obj.velocity.x = _lunge_dir.x * _lunge
		obj.velocity.z = _lunge_dir.z * _lunge


func _exit() -> void:
	foxy.set_sword_active(false)


func _update(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / maxf(_duration, 0.01), 0.0, 1.0)

	if obj.knockback_timer <= 0.0:
		var k := clampf(1.0 - _elapsed / maxf(lunge_time, 0.01), 0.0, 1.0)
		var v := _lunge_dir * _lunge * k
		obj.velocity.x = v.x
		obj.velocity.z = v.z

	if foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		foxy.set_sword_active(false)
		if not _struck and t >= hammer_slam_ratio:
			_struck = true
			foxy.strike_objects()
			foxy.trigger_screen_shake(hammer_dash_shake_intensity, hammer_dash_shake_duration, 45.0)
			foxy.hammer_circle_strike(hammer_dash_forward_offset, hammer_dash_radius, hammer_dash_push_force, true)
	else:
		var active := t >= hit_start_ratio and t <= hit_end_ratio
		foxy.set_sword_active(active)
		if active and not _struck:
			_struck = true
			foxy.strike_objects()

	if _elapsed >= _duration:
		change_state(next_grounded_state())
