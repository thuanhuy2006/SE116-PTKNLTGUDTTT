extends Foxy3DState

## Đòn chém lướt / đập lướt (khi đang Dash mà nhấn chuột trái / "attack"):
## - Kiếm (`Attack_Dash`): lướt tới phía trước và bật vùng sát thương kiếm.
## - Búa (`Hammer_dash`): lướt tới và khi búa đập xuống đất thì gây sát thương hình tròn
##   tại vị trí búa đập xuống kèm rung màn hình nhẹ, đẩy lùi và làm chậm 1 giây.
## - Quạt (`Fan`): không có Attack_Dash (chỉ có Dash_fan).
## - Súng (`Gun_dash`): trượt theo đà lướt (lái được hướng) và xoay tròn spam đạn tốc độ cao ra 360°
##   theo hướng thân đang quay (kiểu Billy - Zenless Zone Zero).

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

@export_group("Gun_dash (Xoay Tròn Bắn Đạn Kiểu Billy - ZZZ)")
## Tốc độ phát clip `Gun_dash` (clip gốc dài 2.5 s → ~1.04 s)
@export var gun_dash_animation_speed: float = 2.4
## Tốc độ trượt lúc bắt đầu xoay (m/s) – giữ đà lướt trong khi quay
@export var gun_dash_slide_speed: float = 11.0
## Tốc độ trượt còn lại ở cuối đòn (m/s)
@export var gun_dash_slide_end_speed: float = 4.5
## Khả năng lái hướng trượt theo phím di chuyển khi đang xoay (rad/s)
@export var gun_dash_steer_rate: float = 4.0
## Chu kỳ spam đạn khi xoay (giây)
@export var gun_dash_bullet_interval: float = 0.04
## Tốc độ đạn khi xoay (m/s)
@export var gun_dash_bullet_speed: float = 40.0
## Hệ số sát thương mỗi viên đạn khi xoay
@export var gun_dash_damage_mult: float = 0.5
## Khoảng tỉ lệ clip bắt đầu / kết thúc spam đạn
@export_range(0.0, 1.0, 0.01) var gun_dash_fire_start: float = 0.10
@export_range(0.0, 1.0, 0.01) var gun_dash_fire_end: float = 0.96
## Tốc độ quay dự phòng (rad/s, âm = chiều kim đồng hồ như clip) khi không đọc được xương Body
@export var gun_dash_fallback_spin_speed: float = -20.0
@export_group("")

var gun_dash_bullet_count: int = 0
var gun_dash_bullet_dirs: Array[Vector3] = []
var _next_gun_shot: float = 0.0
var _fallback_angle: float = 0.0
var _slide_dir: Vector3 = Vector3.BACK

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
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		_speed = gun_dash_animation_speed
		gun_dash_bullet_count = 0
		gun_dash_bullet_dirs.clear()
		_next_gun_shot = 0.0
		_fallback_angle = atan2(_lunge_dir.x, _lunge_dir.z)
		_slide_dir = _lunge_dir
	_clip_len = foxy.animator.get_length(&"attack_dash", 0.75)
	_duration = _clip_len / maxf(_speed, 0.05)
	foxy.animator.play(&"attack_dash", 0.05, _speed, true)
	_lunge = lunge_speed * (air_lunge_scale if not obj.is_on_floor() else 1.0)
	if obj.knockback_timer <= 0.0:
<<<<<<< HEAD
		obj.velocity.x = _lunge_dir.x * _lunge
		obj.velocity.z = _lunge_dir.z * _lunge
=======
		var spd := gun_dash_slide_speed if foxy.current_weapon == Foxy3D.WEAPON_GUN else lunge_speed
		obj.velocity.x = _lunge_dir.x * spd
		obj.velocity.z = _lunge_dir.z * spd
>>>>>>> aa9106bcc55318b9b8b1d72618a3ee948c910529


func _exit() -> void:
	foxy.set_sword_active(false)


func _update(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / maxf(_duration, 0.01), 0.0, 1.0)

	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		_update_gun_dash(delta, t)
		if _elapsed >= _duration:
			change_state(next_grounded_state())
		return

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


## Gun_dash: vừa trượt theo đà lướt (lái được hướng) vừa xoay tròn spam đạn tốc độ cao ra 360° như Billy (ZZZ)
func _update_gun_dash(delta: float, t: float) -> void:
	foxy.set_sword_active(false)

	# Giữ đà lướt trong khi xoay, có thể lái hướng trượt bằng phím di chuyển
	if obj.knockback_timer <= 0.0:
		var input_dir := foxy.get_move_direction()
		if input_dir != Vector3.ZERO:
			var cur_a := atan2(_slide_dir.x, _slide_dir.z)
			var tgt_a := atan2(input_dir.x, input_dir.z)
			var new_a := rotate_toward(cur_a, tgt_a, gun_dash_steer_rate * delta)
			_slide_dir = Vector3(sin(new_a), 0.0, cos(new_a))
		var spd := lerpf(gun_dash_slide_speed, gun_dash_slide_end_speed, t * t)
		obj.velocity.x = _slide_dir.x * spd
		obj.velocity.z = _slide_dir.z * spd

	# Spam đạn theo hướng thân đang xoay
	_fallback_angle += gun_dash_fallback_spin_speed * delta
	if t < gun_dash_fire_start or t > gun_dash_fire_end:
		return
	while _elapsed >= _next_gun_shot:
		_next_gun_shot = maxf(_next_gun_shot, _elapsed - delta) + maxf(gun_dash_bullet_interval, 0.015)
		var shot_dir := _get_spin_facing()
		gun_dash_bullet_dirs.append(shot_dir)
		gun_dash_bullet_count += 1
		foxy.spawn_gun_bullet(shot_dir, gun_dash_bullet_speed, gun_dash_damage_mult, 0.45)


## Hướng thân Foxy hiện tại (đọc từ xương `Body` của animation xoay); không có thì dùng góc quay dự phòng
func _get_spin_facing() -> Vector3:
	var sk := foxy.get_node_or_null("VisualRoot/Model/Armature/Skeleton3D") as Skeleton3D
	if sk != null:
		var idx := sk.find_bone("Body")
		if idx != -1:
			var b := (sk.global_transform * sk.get_bone_global_pose(idx)).basis
			# Model nhìn về +Z cục bộ → trục Z của xương Body là hướng mặt
			var f := b.z
			f.y = 0.0
			if f.length_squared() > 0.0001:
				return f.normalized()
	return Vector3(sin(_fallback_angle), 0.0, cos(_fallback_angle))
