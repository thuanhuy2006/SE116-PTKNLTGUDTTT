@tool
class_name DesertMirrorMite
extends ForestEnemy

## Bọ Khiên Gương (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · Khiên phía trước.
## Con cua cát cầm tấm GƯƠNG tròn to hơn người, luôn xoay gương về phía Foxy (`turn_speed` cao). Đòn thường: báo
## đòn (vệt đỏ) rồi lao tới đập gương.
## KHẮC KIẾM (map Sa mạc → cần Quạt): đánh vào mặt gương (±`front_arc_deg`) chỉ gây `front_mult` sát thương, chém
## Kiếm sát gương còn bị lóa / phản chấn mất máu. Vòng ra sau lưng thì đủ sát thương – nhưng nó xoay rất nhanh.
## Gió Quạt (đòn quạt / sóng gió / lốc) thổi BẬT gương: nằm ngửa lộ bụng `exposed_time` giây, nhận `exposed_mult`.
## Búa đập gương vẫn đủ sát thương (map sau).

@export var bash_speed := 11.0
@export var bash_time := 0.3
@export_group("Khắc chế")
@export var front_arc_deg := 75.0
@export var front_mult := 0.1
@export var glare_damage := 4
@export var exposed_time := 3.2
@export var exposed_mult := 1.6

const GOLD := Color(1.0, 0.82, 0.35)

var _bit := false
var _exposed := false
var _tilt_tw: Tween


func _init() -> void:
	display_name = "Bọ Khiên Gương"
	model_path = "res://assets/models/enemies/desert/mirror_mite/mirror_mite.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 60.0
	damage = 10
	move_speed = 3.0
	turn_speed = 9.0
	attack_range = 4.0
	windup_time = 0.75
	recover_time = 1.2
	detect_radius = 9.0
	leash_radius = 14.0
	patrol_radius = 2.5
	knockback_strength = 3.0


func body_radius() -> float:
	return 0.5

func body_height() -> float:
	return 0.9


func attack_anim_time() -> float:
	return 0.4


func attack_controls_velocity() -> bool:
	return true


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.55, 0.35, 0.24), Vector3(0, 0.35, 0.05), Vector3(1.0, 0.5, 0.9))
	add_part(box(Vector3(0.84, 0.84, 0.06)), Color(0.85, 0.93, 0.97), Vector3(0, 0.45, 0.5))


func bash_reach() -> float:
	return bash_speed * bash_time + 1.0


func _physics_process(delta: float) -> void:
	# Luôn xoay gương về phía Foxy (cả lúc đứng hồi đòn) – trừ lúc gương bị thổi bật / đang lao
	if not Engine.is_editor_hint() and active and not _exposed and state in [State.CHASE, State.RECOVER] and _player:
		var to := _to_player()
		if to.length() > 0.1:
			face(to)
	super(delta)


func _windup_start() -> void:
	super()
	_ring.visible = false


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	if not windup_locked() and _player:
		face(_to_player())
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	show_lane(bash_reach(), body_radius() * 2.0 + 0.6, 0.3 + 0.7 * k, windup_locked())


func _attack_start() -> void:
	super()
	_bit = false
	var dir := forward()
	velocity.x = dir.x * bash_speed
	velocity.z = dir.z * bash_speed


func _attack_update(_delta: float) -> Vector3:
	if not _bit and try_hit_player(1.15):
		_bit = true
		shake_camera(0.12)
	if _state_time >= bash_time:
		velocity.x *= 0.2
		velocity.z *= 0.2
		end_attack()
	return Vector3.ZERO


func _set_state(s: State) -> void:
	super(s)
	if _exposed and s != State.STUN:
		_set_exposed(false)


# ---------- Khắc chế: gương phía trước / gió thổi bật gương ----------

## Foxy đang ở phía trước mặt gương
func foxy_in_front() -> bool:
	var p := _find_player() if is_inside_tree() else null
	if p == null:
		return true
	var to := p.global_position - global_position
	to.y = 0.0
	if to.length() < 0.05:
		return true
	return forward().dot(to.normalized()) >= cos(deg_to_rad(front_arc_deg))


func damage_multiplier(_hit_dir: Vector3) -> float:
	if _exposed:
		return exposed_mult
	var w := player_weapon()
	if w == W_HAMMER or not foxy_in_front():
		return 1.0
	_burst(GOLD, 6)
	if w == W_SWORD:
		thorns(glare_damage, 2.6, GOLD)       # lưỡi kiếm dội lại, ánh gương lóa
	return front_mult


func take_hit(amount: float, hit_dir: Vector3) -> void:
	var fan := player_weapon() == W_FAN
	super(amount, hit_dir)
	if fan:
		expose()


func apply_wind_impulse(_vel: Vector3 = Vector3.ZERO) -> void:
	expose()


func is_exposed() -> bool:
	return _exposed


## Gió thổi bật gương: ngã ngửa lộ bụng
func expose() -> void:
	if _exposed or is_steady() or state == State.DEAD or not active:
		return
	_release_token()
	velocity = Vector3.ZERO
	_set_state(State.STUN)
	_set_exposed(true)
	_burst(GOLD, 12)
	Sfx.play_3d(&"armor_break", global_position, -3.0, 0.1)


func stun_duration() -> float:
	return exposed_time if _exposed else super()


func _set_exposed(on: bool) -> void:
	_exposed = on
	var n: Node3D = model if model else body_pivot
	if n == null:
		return
	if _tilt_tw:
		_tilt_tw.kill()
	_tilt_tw = create_tween()
	_tilt_tw.tween_property(n, "rotation:x", -0.85 if on else 0.0, 0.22).set_trans(Tween.TRANS_BACK)
