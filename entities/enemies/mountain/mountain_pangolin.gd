@tool
class_name MountainPangolin
extends InfectedBoar

## Tê tê (map Núi) – Vừa · Có giáp, Lao húc. Cuộn tròn lấy đà (vệt đỏ báo hướng) rồi lăn thẳng tới.
## Đang cuộn (lúc lấy đà + lúc lăn) vảy chỉ cho qua `curled_mult` sát thương; hết cuộn thì nhận đủ.
## Hai cách phá: né để nó đâm vách → lật ngửa `crash_stun` giây, nhận ×1,5 · hoặc đập BÚA lúc đang cuộn → đủ sát thương
## và lật ngửa ngay. Dùng lại cú lao của Lợn rừng (`InfectedBoar`).

@export_range(0.0, 1.0) var curled_mult := 0.3

var _clang_cd := 0.0


func _init() -> void:
	visual_scale = 1.0
	infection = 0.0
	display_name = "Tê tê"
	crash_message = "Tê tê đâm vách – choáng!"
	model_path = "res://assets/models/enemies/mountain/pangolin/pangolin.glb"
	model_scale = 1.0
	size_class = SizeClass.MEDIUM
	max_hp = 80.0
	damage = 15
	move_speed = 2.8
	turn_speed = 6.0
	attack_range = 7.5
	windup_time = 0.9
	recover_time = 1.0
	detect_radius = 9.0
	patrol_radius = 2.0
	interruptible = false
	knockback_immune = true
	charge_speed = 12.0
	charge_distance = 10.0
	crash_stun = 2.2
	min_charge_distance = 2.2


func body_radius() -> float:
	return 0.5

func body_height() -> float:
	return 1.2


## Một vòng lăn (clip Attack lặp)
func attack_anim_time() -> float:
	return 0.4


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.5, 0.45, 0.38), Vector3(0, 0.65, 0), Vector3(1.0, 1.0, 1.4))
	add_part(cone(0.2, 1.0, 6), Color(0.42, 0.38, 0.32), Vector3(0, 0.4, -0.9), Vector3.ONE, Vector3(-PI / 2, 0, 0))


func is_curled() -> bool:
	return state == State.WINDUP or state == State.ATTACK


func _physics_process(delta: float) -> void:
	_clang_cd = maxf(_clang_cd - delta, 0.0)
	super(delta)


## Lăn trúng Foxy thì dừng lại bình thường – chỉ đâm vách / cột mới choáng
func _hits_wall() -> bool:
	if not is_on_wall():
		return false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if absf(c.get_normal().y) < 0.7 and c.get_collider() != _player:
			return true
	return false


func _attack_update(delta: float) -> Vector3:
	var v := super(delta)
	if state == State.ATTACK and _hit and is_on_wall():
		velocity.x = 0.0
		velocity.z = 0.0
		end_attack()
	return v


func _hit_by_hammer() -> bool:
	return _player != null and _player.get("current_weapon") == &"Hammer"


func damage_multiplier(hit_dir: Vector3) -> float:
	if is_curled() and not _hit_by_hammer():
		if _clang_cd <= 0.0:
			_clang_cd = 3.0
			get_tree().call_group("hud", "flash_message", "Vảy tê tê chặn đòn – né cho nó đâm vách hoặc đập Búa!", 1.6)
		return curled_mult
	return super(hit_dir)


func _on_hit_reaction(heavy: bool) -> void:
	super(heavy)
	if heavy and is_curled() and _hit_by_hammer():
		velocity = Vector3.ZERO
		_release_token()
		shake_camera(0.2)
		Sfx.play_3d(&"armor_break", global_position, 0.0, 0.06)
		_set_state(State.STUN)
