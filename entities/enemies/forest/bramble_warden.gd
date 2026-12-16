@tool
class_name ForestBrambleWarden
extends ForestEnemy

## Gác Gai (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · THẾ THỦ PHẢN ĐÒN. Tới gần Foxy thì gù xuống THỦ
## (gai lưng xù, phủ sáng xanh lơ, dấu "!") `windup_time` giây: đòn cận chiến đánh vào lúc này bị PHẢN – không mất máu,
## Foxy bị quật `parry_damage` + hất văng; đạn chỉ gây `guard_ranged_mult`. Hết thế thủ thì quất 2 roi xoay một vòng
## (vòng đỏ `whip_radius` hiện ở `whip_warn` giây cuối) rồi đứng thở `recover_time` giây nhận `open_mult` sát thương.
## Dạy KIÊN NHẪN: đừng chém bừa – lùi ra khỏi vòng roi, chờ quất xong rồi mới vào đánh.
## Búa (khi quay lại map) PHÁ thế thủ: đập vào lúc thủ → gãy gai, choáng `guard_break_stun` giây.

@export var whip_radius := 3.4
@export var whip_warn := 0.6
@export var parry_damage := 10
@export var parry_push := 9.0
@export var guard_ranged_mult := 0.15
@export var open_mult := 1.4
@export var guard_break_stun := 2.2

const GUARD_COLOR := Color(0.45, 0.95, 1.0)

var _parry_cd := 0.0
var _broken := false
var _done := false


func _init() -> void:
	display_name = "Gác Gai"
	model_path = "res://assets/models/enemies/forest/bramble_warden/bramble_warden.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 90.0
	damage = 15
	move_speed = 2.4
	turn_speed = 6.0
	attack_range = 3.6
	windup_time = 1.7
	recover_time = 1.2
	detect_radius = 9.0
	leash_radius = 14.0
	patrol_radius = 2.0
	knockback_immune = true
	interruptible = false


func body_radius() -> float:
	return 0.55

func body_height() -> float:
	return 1.1


func attack_anim_time() -> float:
	return 0.5


func _build_visual() -> void:
	add_part(sphere(0.6), Color(0.35, 0.25, 0.17), Vector3(0, 0.55, 0), Vector3(1.1, 1.0, 1.0))
	for i in 8:
		var a := TAU * i / 8.0
		add_part(cone(0.08, 0.4, 4), Color(0.85, 0.8, 0.65), Vector3(cos(a) * 0.4, 0.9, sin(a) * 0.4 - 0.1))


func is_guarding() -> bool:
	return state == State.WINDUP and _state_time < windup_time - whip_warn and not _broken


func anim_for_state(speed: float) -> StringName:
	if state == State.WINDUP:
		return &"Guard" if is_guarding() else &"Telegraph"
	return super(speed)


func _physics_process(delta: float) -> void:
	if _parry_cd > 0.0:
		_parry_cd -= delta
	super(delta)


func _windup_start() -> void:
	super()
	_broken = false
	_ring.visible = false


func _windup_update(delta: float) -> void:
	# không gọi super: thế thủ phủ xanh lơ, chỉ hiện vòng đỏ ở `whip_warn` giây cuối
	if _player and not windup_locked():
		face(_to_player())
	if is_guarding():
		set_tint(GUARD_COLOR, 0.35 + 0.15 * sin(_state_time * 9.0))
		_ring.visible = false
		return
	var k := clampf((_state_time - (windup_time - whip_warn)) / maxf(whip_warn, 0.01), 0.0, 1.0)
	set_tint(Color(1, 0.15, 0.1), 0.45 + 0.4 * sin(_state_time * 30.0))
	_ring.visible = true
	var r := whip_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()
	_ring.scale = Vector3(r, 0.05, r) * (0.4 + 0.6 * k)


func _attack_start() -> void:
	super()
	_done = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _done and _state_time >= 0.15:
		_done = true
		_burst(Color(0.4, 0.55, 0.2), 14)
		shake_camera(0.15)
		Sfx.play_3d(&"fan_swing", global_position, -1.0, 0.1)
		try_hit_player(whip_radius)
	if _state_time >= 0.5:
		end_attack()
	return Vector3.ZERO


func damage_multiplier(hit_dir: Vector3) -> float:
	if state == State.RECOVER:
		return open_mult
	if not is_guarding():
		return 1.0
	if player_weapon() == W_HAMMER:
		_break_guard()
		return 1.0
	if melee_weapon():
		_parry(hit_dir)
		return 0.0
	_burst(GUARD_COLOR, 4)
	return guard_ranged_mult


## Phản đòn: gai bắn tia xanh lơ, Foxy bị quật + hất văng ra xa
func _parry(_hit_dir: Vector3) -> void:
	_burst(GUARD_COLOR, 12)
	flash(GUARD_COLOR, 0.2)
	if _parry_cd > 0.0 or _player == null:
		return
	_parry_cd = 0.6
	Sfx.play_3d(&"armor_break", global_position, -2.0, 0.08)
	hurt_player(parry_damage)
	var away := _player.global_position - global_position
	away.y = 0.0
	if away.length() > 0.01 and _player is CharacterBody3D:
		var cb := _player as CharacterBody3D
		cb.velocity = away.normalized() * parry_push + Vector3.UP * 5.0
		cb.set("knockback_timer", 0.35)


func _break_guard() -> void:
	_broken = true
	_burst(Color(0.85, 0.8, 0.65), 16)
	shake_camera(0.2)
	Sfx.play_3d(&"armor_break", global_position, 0.0, 0.05)
	_release_token()
	_set_state(State.STUN)


func stun_duration() -> float:
	return guard_break_stun if _broken else 2.0
