@tool
class_name MountainPangolin
extends ForestEnemy

## Tê tê (map Núi, 12/2026 – chưa có trong GDD) – Vừa · HỘ VỆ (Role.GUARD). Vảy giáp phía trước (`front_armor`).
## - Đòn chính CUỘN TRÒN LĂN: gồng (vệt đỏ đúng hướng + độ dài), cuộn thành quả cầu lăn thẳng `roll_speed` m/s, đập
##   vách thì DỘI NGƯỢC (tối đa `max_bounces` lần), trúng Foxy thì mất máu. Lăn xong choáng váng `dizzy_time` s
##   (nhận ×`dizzy_mult`) – lúc phản đòn.
## - Lăn đâm vào TƯỜNG ĐÁ của Búa (group "dragon_rock") → không dội được, choáng `wall_stun` s.
## - Bị đánh nặng lúc không tấn công → CUỘN PHÒNG THỦ `curl_time` s: đứng im, mọi hướng chỉ nhận `curl_mult` sát thương.
##   BÚA đập trúng lúc đang cuộn → BUNG RA NGỬA BỤNG, choáng `flip_time` s, nhận ×2.

@export var front_armor := 0.3
@export var armor_half_angle := 65.0
@export var roll_speed := 11.0
@export var roll_time := 1.6
@export var max_bounces := 2
@export var dizzy_time := 1.2
@export var dizzy_mult := 1.5
@export var wall_stun := 2.0
@export var curl_time := 2.2
@export var curl_cd := 4.0
@export_range(0.0, 1.0) var curl_mult := 0.3
@export var flip_time := 3.0

var _bounces := 0
var _rolling := false
var _roll_dir := Vector3.ZERO
var _rolled_hit := false
var _dizzy_t := 0.0
var _curl_t := 0.0
var _curl_cd_t := 0.0
var _flipped := false
var _clang_cd := 0.0


func _init() -> void:
	display_name = "Tê tê"
	model_path = "res://assets/models/enemies/mountain/pangolin/pangolin.glb"
	size_class = SizeClass.MEDIUM
	role = Role.GUARD
	max_hp = 170.0
	damage = 14
	move_speed = 2.6
	turn_speed = 3.0
	attack_range = 7.0
	windup_time = 0.9
	recover_time = 0.6
	detect_radius = 9.0
	interruptible = false
	knockback_strength = 2.5


func body_radius() -> float:
	return 0.55

func body_height() -> float:
	return 0.8


func attack_anim_time() -> float:
	return roll_time


func _build_visual() -> void:
	var scale_c := Color(0.55, 0.42, 0.3)
	add_part(sphere(0.5), scale_c, Vector3(0, 0.45, 0), Vector3(0.9, 0.7, 1.3))
	add_part(sphere(0.5), scale_c.lightened(0.2), Vector3(0, 0.4, 0.75), Vector3(0.4, 0.35, 0.45))
	add_part(cone(0.18, 0.9, 6), scale_c.darkened(0.2), Vector3(0, 0.35, -0.85), Vector3.ONE, Vector3(-1.3, 0, 0))


func _physics_process(delta: float) -> void:
	_clang_cd = maxf(_clang_cd - delta, 0.0)
	_curl_cd_t = maxf(_curl_cd_t - delta, 0.0)
	if _dizzy_t > 0.0:
		_dizzy_t -= delta
	if _curl_t > 0.0 and state != State.STUN:
		_curl_t -= delta
		if _curl_t <= 0.0:
			_set_ball(false)
	if _flipped and state != State.STUN:
		_flipped = false
		create_tween().tween_property(body_pivot, "rotation:z", 0.0, 0.25)
	super(delta)


## Hình quả cầu (không có clip lăn): thu thân lại, xoay
func _set_ball(on: bool) -> void:
	if body_pivot == null:
		return
	var tw := create_tween()
	tw.tween_property(body_pivot, "scale", Vector3(0.95, 0.85, 0.85) if on else Vector3.ONE, 0.12)
	if not on:
		body_pivot.rotation.x = 0.0


func _do_chase(delta: float) -> Vector3:
	if _curl_t > 0.0:
		return Vector3.ZERO   # cuộn phòng thủ: đứng im
	return super(delta)


func _windup_start() -> void:
	super()
	_ring.visible = false
	_set_ball(true)


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	show_lane(roll_speed * roll_time * 0.75, 1.2, k, windup_locked())
	if body_pivot:
		body_pivot.rotation.x += delta * 12.0 * k


func _attack_start() -> void:
	super()
	hide_lane()
	_rolling = true
	_bounces = 0
	_rolled_hit = false
	_roll_dir = forward()


func _attack_update(delta: float) -> Vector3:
	if body_pivot:
		body_pivot.rotation.x += delta * 18.0
	velocity.x = _roll_dir.x * roll_speed
	velocity.z = _roll_dir.z * roll_speed
	if not _rolled_hit and try_hit_player(1.1):
		_rolled_hit = true
	# đập vách: tường đá Búa → choáng; vách thường → dội ngược
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if n.y > 0.55:
			continue
		var col := c.get_collider() as Node
		if col != null and col.is_in_group("player"):
			continue
		if col != null and col.is_in_group("dragon_rock"):
			_end_roll()
			float_text("ĐÂM TƯỜNG!", Color(1.0, 0.6, 0.3), global_position + Vector3.UP * 1.6)
			shake_camera(0.18)
			Sfx.play_3d(&"hammer_slam", global_position, 0.0, 0.05, 0.9)
			reveal_stun(wall_stun)
			return Vector3.ZERO
		if _bounces < max_bounces:
			_bounces += 1
			var h := Vector3(n.x, 0.0, n.z).normalized()
			_roll_dir = (_roll_dir - 2.0 * _roll_dir.dot(h) * h).normalized()
			face(_roll_dir)
			_facing = _target_facing
			_burst(Color(0.6, 0.5, 0.4), 8)
			shake_camera(0.08)
			Sfx.play_3d(&"hit_armor", global_position, 0.0, 0.08, 0.8)
			_rolled_hit = false
			break
		_state_time = roll_time
	if _state_time >= roll_time:
		_end_roll()
		_dizzy_t = dizzy_time
		float_text("CHÓNG MẶT", Color(1.0, 0.9, 0.5), global_position + Vector3.UP * 1.5)
		end_attack()
		_set_state(State.STUN)
		_stun_len = dizzy_time
	return Vector3.ZERO


func _end_roll() -> void:
	_rolling = false
	velocity.x = 0.0
	velocity.z = 0.0
	_set_ball(false)


func _set_state(s: State) -> void:
	if s != State.ATTACK and _rolling:
		_end_roll()
	if s != State.WINDUP and s != State.ATTACK and _curl_t <= 0.0 and body_pivot:
		body_pivot.scale = Vector3.ONE
	super(s)


func anim_for_state(speed: float) -> StringName:
	if _rolling or _curl_t > 0.0:
		return &"Idle"
	return super(speed)


func damage_multiplier(hit_dir: Vector3) -> float:
	if _flipped:
		return 2.0
	if _dizzy_t > 0.0:
		return dizzy_mult
	if _curl_t > 0.0:
		return curl_mult
	if _player and _player.get("current_weapon") == &"Hammer":
		return 1.0
	var d := -hit_dir
	d.y = 0.0
	if d.length_squared() < 0.0001:
		return 1.0
	if rad_to_deg(forward().angle_to(d.normalized())) <= armor_half_angle:
		if _clang_cd <= 0.0:
			_clang_cd = 2.5
			get_tree().call_group("hud", "flash_message", "Vảy tê tê chặn đòn – vòng ra sau lưng!", 1.4)
		return front_armor
	return 1.0


func has_directional_armor() -> bool:
	return not _flipped and _curl_t <= 0.0


func take_hit(amount: float, hit_dir: Vector3) -> void:
	var was_curled := _curl_t > 0.0
	var hammer := _hit_weapon() == &"Hammer"
	if was_curled and hammer and state != State.DEAD:
		# Búa đập quả cầu → bung ra ngửa bụng
		_curl_t = 0.0
		_set_ball(false)
		_flipped = true
		if body_pivot:
			body_pivot.rotation.z = PI
		float_text("LẬT NGỬA!", Color(1.0, 0.75, 0.3), global_position + Vector3.UP * 1.5)
		super(amount, hit_dir)
		reveal_stun(flip_time)
		return
	super(amount, hit_dir)
	# bị đánh nặng lúc rảnh tay → cuộn phòng thủ
	if state != State.DEAD and not was_curled and not _flipped and _curl_cd_t <= 0.0 and _dizzy_t <= 0.0 \
			and state in [State.CHASE, State.IDLE, State.PATROL, State.RECOVER] and amount >= 10.0:
		_curl_t = curl_time
		_curl_cd_t = curl_time + curl_cd
		_set_ball(true)
		float_text("CUỘN TRÒN", Color(0.8, 0.75, 0.65), global_position + Vector3.UP * 1.4)


func status_enraged() -> bool:
	return false
