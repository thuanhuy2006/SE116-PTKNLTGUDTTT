@tool
class_name InfectedBoar
extends ForestEnemy

## Lợn rừng (GDD 5.1.3) – Vừa · Lao húc. Gồng `windup_time` (cào đất, vệt đỏ báo hướng lao) rồi lao thẳng,
## trượt dài nếu hụt. Đâm vào cây / vách → choáng `crash_stun` giây (nhận thêm sát thương) – né đúng lúc để nó đâm cây.
## Không bị đẩy lùi, không bị ngắt đòn khi đang lao.

@export var charge_speed := 13.0
@export var charge_distance := 12.0
@export var crash_stun := 2.0
## Chỉ lao khi Foxy cách ít nhất bấy nhiêu m (gần hơn thì húc ngắn)
@export var min_charge_distance := 2.5

## Dòng HUD khi đâm vách (lớp con đổi tên)
var crash_message := "Lợn rừng đâm vào cây – choáng!"

var _dir := Vector3.ZERO
var _travel := 0.0
var _hit := false
var _crashed := false
var _line: MeshInstance3D
var _tusks: Array[MeshInstance3D] = []
var _stars: Node3D


func _init() -> void:
	# 12/2026 (góp ý playtest): to hơn + dấu hiệu bị nhiễm (gân / viền tím, tinh thể trên lưng)
	visual_scale = 1.25
	infection = 1.0
	display_name = "Lợn rừng"
	model_path = "res://assets/models/enemies/forest/boar/boar.glb"
	model_scale = 1.35
	size_class = SizeClass.MEDIUM
	max_hp = 60.0
	damage = 15
	move_speed = 3.2
	turn_speed = 6.0
	attack_range = 8.0
	windup_time = 1.0
	recover_time = 1.0
	interruptible = false
	knockback_immune = true
	detect_radius = 9.0
	patrol_radius = 2.0
	# Đè được công tắc chỉ nhận vật nặng (PressureSwitch.heavy_only) khi lao qua
	add_to_group("switch_weight")


func body_radius() -> float:
	return 0.55

func body_height() -> float:
	return 1.25


## Clip Attack của lợn rừng lặp (phi nước đại) – chạy nhanh hơn khi lao
func attack_anim_time() -> float:
	return 0.36


func _build_visual() -> void:
	var hide_col := Color(0.42, 0.3, 0.26)
	add_part(sphere(0.5), hide_col, Vector3(0, 0.62, 0), Vector3(1.0, 0.85, 1.45))
	add_part(sphere(0.5), hide_col.darkened(0.1), Vector3(0, 0.65, 0.72), Vector3(0.7, 0.62, 0.62))
	add_part(sphere(0.3, 8), Color(0.75, 0.5, 0.48), Vector3(0, 0.55, 1.0), Vector3(0.7, 0.55, 0.4))
	for s in [-1, 1]:
		_tusks.append(add_part(cone(0.06, 0.32, 5), Color(0.95, 0.92, 0.85), Vector3(0.2 * s, 0.5, 0.98), Vector3.ONE, Vector3(-1.1, 0, -0.3 * s)))
		add_part(sphere(0.06, 6), Color(1, 0.15, 0.2), Vector3(0.2 * s, 0.82, 0.92), Vector3.ONE, Vector3.ZERO, null, 1.6)
		add_part(box(Vector3(0.12, 0.2, 0.06)), hide_col.darkened(0.2), Vector3(0.25 * s, 1.0, 0.6), Vector3.ONE, Vector3(0.3, 0, 0.4 * s))
		for f in [-1, 1]:
			add_part(box(Vector3(0.16, 0.4, 0.16)), hide_col.darkened(0.35), Vector3(0.3 * s, 0.2, 0.45 * f))
	# Bờm tinh thể dọc sống lưng
	for i in 4:
		add_crystal(Vector3(0, 1.0 - i * 0.03, 0.4 - i * 0.28), 0.32 - i * 0.04, Vector3(-0.5, 0, 0))


func _build_fx() -> void:
	_line = MeshInstance3D.new()
	_line.name = "ChargeLine"
	_line.mesh = box(Vector3(0.9, 0.02, 1.0))
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.albedo_color = Color(1, 0.15, 0.1, 0.5)
	_line.material_override = lm
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.visible = false
	add_child(_line)
	if model:
		return   # model có sao choáng trong clip Stun
	_stars = Node3D.new()
	_stars.position.y = 1.5
	_stars.visible = false
	add_child(_stars)
	for i in 3:
		var st := MeshInstance3D.new()
		st.mesh = sphere(0.08, 6)
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_color = Color(1, 0.95, 0.4)
		st.material_override = sm
		st.position = Vector3(cos(i * TAU / 3) * 0.45, 0, sin(i * TAU / 3) * 0.45)
		_stars.add_child(st)


func _can_start_attack() -> bool:
	return _to_player().length() >= min_charge_distance or _state_time > 1.5


func _windup_start() -> void:
	super()
	_ring.visible = false
	# 12/2026: vệt đỏ đòn húc chỉ còn ở quái lớn (shows_warn_lane) – Lợn rừng báo bằng động tác gồng + cào chân
	_line.visible = shows_warn_lane()


func _windup_update(delta: float) -> void:
	if _player and _state_time < windup_time * 0.75:
		face(_to_player())
	set_tint(Color(1, 0.15, 0.1), 0.45 + 0.4 * sin(_state_time * 30.0))
	_dir = forward()
	var k := clampf(_state_time / windup_time, 0.0, 1.0)
	var length := charge_distance * k
	_line.scale = Vector3(1, 1, length)
	_line.global_position = global_position + _dir * (length * 0.5 + 0.6) + Vector3.UP * 0.06
	_line.rotation.y = _facing
	# Cào đất
	body_pivot.rotation.x = sin(_state_time * 25.0) * 0.08
	body_pivot.position.z = -0.15 * k


func _attack_start() -> void:
	super()
	_line.visible = false
	_dir = forward()
	_travel = 0.0
	_hit = false
	_crashed = false
	body_pivot.position.z = 0.0


func _attack_update(delta: float) -> Vector3:
	var speed := charge_speed if _travel < charge_distance else move_toward(Vector2(velocity.x, velocity.z).length(), 0.0, 25.0 * delta)
	velocity.x = _dir.x * speed
	velocity.z = _dir.z * speed
	_travel += speed * delta
	if not _hit and try_hit_player(1.3):
		_hit = true
	if _travel > 0.6 and is_on_wall():
		_crash()
		return Vector3.ZERO
	if not _ground_ahead(_dir):
		velocity.x = 0.0
		velocity.z = 0.0
		end_attack()
		return Vector3.ZERO
	if _travel >= charge_distance and speed < 0.5:
		end_attack()
	return Vector3.ZERO


func _crash() -> void:
	_crashed = true
	# Vật bị lợn đâm có thể phản ứng (ví dụ cột giá treo khúc gỗ – HangingLog)
	for i in get_slide_collision_count():
		var c := get_slide_collision(i).get_collider() as Node
		while c != null and not c.has_method("on_boar_crash"):
			c = c.get_parent() if not (c is Window) else null
		if c != null:
			c.call("on_boar_crash", self)
			break
	velocity = Vector3(-_dir.x * 3.0, 3.0, -_dir.z * 3.0)
	shake_camera(0.25)
	_burst(Color(0.55, 0.45, 0.3), 10)
	Sfx.play_3d(&"armor_break", global_position, 0.0, 0.06)
	_set_state(State.STUN)
	if _stars:
		_stars.visible = true
	get_tree().call_group("hud", "flash_message", crash_message, 1.2)


func stun_duration() -> float:
	return crash_stun


func _stun_update(delta: float) -> void:
	super(delta)
	if _stars:
		_stars.rotation.y += delta * 6.0
		if _state_time >= crash_stun - 0.05:
			_stars.visible = false


## Đang choáng nhận gấp rưỡi sát thương
func damage_multiplier(_hit_dir: Vector3) -> float:
	return 1.5 if state == State.STUN else 1.0


func _set_state(s: State) -> void:
	if state == State.WINDUP and s != State.WINDUP:
		_line.visible = false
	if s != State.STUN and _stars:
		_stars.visible = false
	super(s)


func _animate(delta: float, speed: float) -> void:
	if state == State.ATTACK:
		var t := Time.get_ticks_msec() / 1000.0
		body_pivot.position.y = absf(sin(t * 18.0)) * 0.12
		body_pivot.rotation.x = 0.12
		return
	if state != State.WINDUP:
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, 0.0, minf(delta * 8.0, 1.0))
	super(delta, speed)
