@tool
class_name MountainSpikeRoller
extends ForestEnemy

## Nhím Đá Cuộn (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · Lăn húc. Con tê tê vảy đá lởm chởm gai. Đòn:
## cuộn tròn (vệt đỏ dài `roll_length`) rồi LĂN thẳng như tảng đá; lăn vào vách / cây → choáng `crash_stun` giây.
## KHẮC KIẾM + QUẠT + SÚNG (map Núi → cần Búa): lúc đang cuộn / đang lăn chỉ nhận `curled_mult` sát thương, cận chiến
## vào còn bị gai đâm (`spike_damage`). Lúc chưa cuộn mà ăn đòn không phải Búa → cuộn lại NGAY rồi lăn vào Foxy.
## Búa đập trúng lúc đang cuộn → vỡ lớp vảy, choáng `crack_stun` giây, nhận `cracked_mult`.

@export var roll_speed := 12.0
@export var roll_length := 9.0
@export var crash_stun := 2.0
@export_group("Khắc chế")
@export var curled_mult := 0.1
@export var spike_damage := 5
@export var crack_stun := 2.5
@export var cracked_mult := 1.5

const STONE := Color(0.62, 0.58, 0.52)

var _travel := 0.0
var _hit := false
var _dir := Vector3.ZERO
var _cracked := false
var _crashed := false


func _init() -> void:
	display_name = "Nhím Đá Cuộn"
	model_path = "res://assets/models/enemies/mountain/spike_roller/spike_roller.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 80.0
	damage = 15
	move_speed = 2.6
	turn_speed = 6.0
	attack_range = 7.0
	windup_time = 0.9
	recover_time = 1.3
	detect_radius = 11.0
	leash_radius = 16.0
	patrol_radius = 2.5
	interruptible = false
	knockback_immune = true


func body_radius() -> float:
	return 0.55

func body_height() -> float:
	return 0.9


func attack_anim_time() -> float:
	return roll_length / roll_speed


func attack_controls_velocity() -> bool:
	return true


func _build_visual() -> void:
	add_part(sphere(0.5), STONE, Vector3(0, 0.5, 0), Vector3(1.0, 0.9, 1.3))
	for i in 6:
		var a := TAU * i / 6.0
		add_part(cone(0.1, 0.45, 4), STONE.darkened(0.3), Vector3(cos(a) * 0.45, 0.6 + sin(a) * 0.35, 0), Vector3.ONE, Vector3(0, 0, a - PI / 2))


## Đang cuộn tròn (gồng lăn hoặc đang lăn)
func is_curled() -> bool:
	return not _cracked and (state == State.WINDUP or state == State.ATTACK)


func _windup_start() -> void:
	super()
	_ring.visible = false


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	show_lane(roll_length, body_radius() * 2.0 * total_scale() + 0.4, 0.3 + 0.7 * k, windup_locked())


func _attack_start() -> void:
	super()
	hide_lane()
	_dir = forward()
	_travel = 0.0
	_hit = false
	_crashed = false
	Sfx.play_3d(&"fan_swing", global_position, -4.0, 0.06)


func _attack_update(delta: float) -> Vector3:
	velocity.x = _dir.x * roll_speed
	velocity.z = _dir.z * roll_speed
	_travel += roll_speed * delta
	if not _hit and try_hit_player(1.2):
		_hit = true
		shake_camera(0.15)
	if _travel > 0.8 and is_on_wall():
		_crash()
		return Vector3.ZERO
	if not _ground_ahead(_dir) or _travel >= roll_length:
		velocity.x *= 0.2
		velocity.z *= 0.2
		end_attack()
	return Vector3.ZERO


func _crash() -> void:
	_crashed = true
	velocity = Vector3(-_dir.x * 3.0, 3.0, -_dir.z * 3.0)
	shake_camera(0.25)
	_burst(STONE, 12)
	Sfx.play_3d(&"armor_break", global_position, 0.0, 0.06)
	_release_token()
	_set_state(State.STUN)


func _set_state(s: State) -> void:
	super(s)
	if s != State.WINDUP:
		hide_lane()
	if s != State.STUN:
		_cracked = false
		_crashed = false


# ---------- Khắc chế: vỏ cuộn gai / Búa đập vỡ ----------

func damage_multiplier(_hit_dir: Vector3) -> float:
	if _cracked or (_crashed and state == State.STUN):
		return cracked_mult
	if not is_curled():
		return 1.0
	if player_weapon() == W_HAMMER:
		return 1.0
	_burst(STONE.lightened(0.2), 6)
	if melee_weapon():
		thorns(spike_damage, 2.2, STONE)
	return curled_mult


func take_hit(amount: float, hit_dir: Vector3) -> void:
	var w := player_weapon()
	var curled := is_curled()
	super(amount, hit_dir)
	if state == State.DEAD or not active:
		return
	if w == W_HAMMER and curled:
		crack()
	elif w != W_HAMMER and w != &"" and state in [State.IDLE, State.PATROL, State.CHASE, State.RECOVER]:
		# bị chọc → cuộn lại ngay, lăn thẳng vào Foxy (bỏ qua hồi đòn – không cần lượt tấn công)
		_player = _find_player()
		if _player:
			face(_to_player())
			_take_token()
			_set_state(State.WINDUP)
			_windup_start()


func crack() -> void:
	_release_token()
	velocity = Vector3.ZERO
	_set_state(State.STUN)
	_cracked = true
	_burst(STONE, 18)
	shake_camera(0.2)
	Sfx.play_3d(&"armor_break", global_position, 0.0, 0.05)


func stun_duration() -> float:
	if _cracked:
		return crack_stun
	return crash_stun
