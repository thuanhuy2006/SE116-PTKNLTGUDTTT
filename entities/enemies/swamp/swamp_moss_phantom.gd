@tool
class_name SwampMossPhantom
extends DesertSandLizard

## Bóng Rêu (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · Tầm xa, hóa sương. Bóng ma rêu rủ không chân, hai tay
## dài lòng thòng, trôi giữ khoảng cách `keep_distance`. Đòn: vòng đỏ ở chỗ Foxy (đón theo đến lúc khóa) rồi RỄ RÊU
## trồi lên trói chân – mất máu + chậm nặng (`snare_slow` trong `snare_time` giây).
## KHẮC KIẾM + QUẠT (map Đầm lầy → cần Súng): Foxy áp sát trong `phase_radius` → nó HÓA SƯƠNG `phase_time` giây
## (đòn xuyên qua, gió Quạt cũng không lay) rồi trôi vụt ra xa – chạy đuổi bằng cận chiến gần như vô vọng. Súng bắn
## từ xa thì không kích hoạt hóa sương, nhận đủ sát thương.

@export var snare_radius := 1.7
@export var snare_slow := 0.3
@export var snare_time := 1.4
@export_group("Khắc chế")
@export var phase_radius := 3.8
@export var phase_time := 1.3
@export var phase_speed := 9.0
@export var phase_cooldown := 3.0

const MOSS := Color(0.45, 0.68, 0.38)

var _phase := 0.0
var _phase_cd := 0.0
var _phase_dir := Vector3.ZERO
var _snare_ring: MeshInstance3D
var _snared := false


func _init() -> void:
	display_name = "Bóng Rêu"
	model_path = "res://assets/models/enemies/swamp/moss_phantom/moss_phantom.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 45.0
	damage = 10
	move_speed = 3.2
	turn_speed = 7.0
	attack_range = 9.0
	windup_time = 0.9
	recover_time = 1.4
	detect_radius = 11.0
	leash_radius = 15.0
	patrol_radius = 2.5
	knockback_strength = 4.0
	keep_distance = 7.0
	retreat_range = 0.0      # không nhảy lùi kiểu thằn lằn – dùng hóa sương


func body_radius() -> float:
	return 0.45

func body_height() -> float:
	return 1.6


func attack_anim_time() -> float:
	return 0.5


func _build_visual() -> void:
	add_part(sphere(0.5), MOSS.darkened(0.3), Vector3(0, 1.2, 0), Vector3(0.8, 1.1, 0.7))
	add_part(cone(0.4, 1.0, 7), MOSS.darkened(0.45), Vector3(0, 0.5, 0), Vector3.ONE, Vector3(PI, 0, 0))
	add_part(sphere(0.5), Color(0.8, 1.0, 0.5), Vector3(0, 1.45, 0.3), Vector3.ONE * 0.18, Vector3.ZERO, null, 1.5)


func _build_fx() -> void:
	_snare_ring = make_ground_ring(snare_radius)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		super(delta)
		return
	_phase_cd = maxf(_phase_cd - delta, 0.0)
	if _phase > 0.0 and active and state != State.DEAD:
		_phase -= delta
		var k := clampf(_phase / phase_time, 0.0, 1.0)
		var v := _phase_dir * phase_speed * (0.35 + 0.65 * k)
		if not _ground_ahead(_phase_dir):
			v = Vector3.ZERO
		velocity.x = v.x
		velocity.z = v.z
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		_update_facing(delta)
		if _phase <= 0.0:
			_set_phased(false)
		return
	# Foxy áp sát → hóa sương bỏ chạy (cả lúc đang gồng – hủy đòn)
	if active and state in [State.CHASE, State.WINDUP, State.RECOVER] and _phase_cd <= 0.0:
		_player = _find_player()
		if _player:
			var to := _to_player()
			if to.length() < phase_radius + maxf(total_scale() - 1.0, 0.0) * body_radius() and absf(_player.global_position.y - global_position.y) < 2.0:
				phase_out(-to)
				return
	super(delta)


## Hóa sương: miễn sát thương, vụt ra xa theo `dir`
func phase_out(dir: Vector3) -> void:
	dir.y = 0.0
	_phase_dir = dir.normalized() if dir.length() > 0.01 else -forward()
	# chọn hướng có đất phía trước (thử lệch dần sang hai bên)
	for a in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
		var d := _phase_dir.rotated(Vector3.UP, a)
		if _ground_ahead(d):
			_phase_dir = d
			break
	_phase = phase_time
	_phase_cd = phase_cooldown + phase_time
	_release_token()
	hide_lane()
	_ring.visible = false
	if _snare_ring:
		_snare_ring.visible = false
	if state == State.WINDUP or state == State.ATTACK:
		_set_state(State.RECOVER)
	face(_phase_dir)
	_set_phased(true)
	ENEMY_SFX.act(self, ENEMY_SFX.GHOST, 1.0, -3.0)
	_burst(MOSS.lightened(0.3), 12)


func is_phased() -> bool:
	return _phase > 0.0


func _set_phased(on: bool) -> void:
	if _hurt_area:
		_hurt_area.collision_layer = 0 if on else 16
	collision_layer = 0 if on else 4
	set_tint(Color(0.75, 1.0, 0.8), 0.9 if on else 0.0)
	if visual:
		create_tween().tween_property(visual, "scale", Vector3.ONE * total_scale() * (0.85 if on else 1.0), 0.15)


func take_hit(amount: float, hit_dir: Vector3) -> void:
	if _phase > 0.0:
		_burst(MOSS.lightened(0.4), 4)
		return
	super(amount, hit_dir)


func apply_wind_impulse(vel: Vector3 = Vector3.ZERO) -> void:
	if _phase <= 0.0 and _phase_cd <= 0.0 and active and state != State.DEAD:
		phase_out(vel if vel.length() > 0.1 else -_to_player())


func _set_state(s: State) -> void:
	super(s)
	if s != State.WINDUP and s != State.ATTACK and _snare_ring:
		_snare_ring.visible = false


# ---------- Đòn: rễ rêu trói chân ----------

func _windup_start() -> void:
	super()
	_ring.visible = false


## Không gọi super: bỏ vệt bắn thẳng của thằn lằn – thay bằng vòng rễ ở chỗ Foxy
func _windup_update(_delta: float) -> void:
	_ring.visible = false
	hide_lane()
	set_tint(Color(1, 0.15, 0.1), 0.35 + 0.3 * sin(_state_time * 30.0))
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	if windup_locked():
		_target_facing = _facing
	elif _player:
		_aim = _player.global_position
		face(_to_player())
	if _snare_ring:
		_snare_ring.visible = true
		_snare_ring.global_position = _aim + Vector3.UP * 0.06
		var r := scaled_snare() * (0.3 + 0.7 * k)
		_snare_ring.scale = Vector3(r, 0.05, r)


func scaled_snare() -> float:
	return snare_radius


## Không gọi super (thằn lằn phát tiếng phun)
func _attack_start() -> void:
	_ring.visible = false
	_snared = false
	set_tint(Color.WHITE, 0.0)
	if _snare_ring:
		_snare_ring.visible = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _snared and _state_time >= 0.1:
		_snared = true
		_spawn_snare(_aim)
	if _state_time >= 0.5:
		end_attack()
	return Vector3.ZERO


func _spawn_snare(at: Vector3) -> void:
	Sfx.play_3d(&"armor_break", at, -4.0, 0.1)
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	var holder := Node3D.new()
	holder.name = "MossSnare"
	parent.add_child(holder)
	holder.global_position = at
	var m := StandardMaterial3D.new()
	m.albedo_color = MOSS.darkened(0.25)
	m.roughness = 1.0
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.16
	cm.height = 1.3
	cm.radial_segments = 5
	var tw := holder.create_tween().set_parallel()
	for i in 7:
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = m
		var a := TAU * i / 7.0
		var r := snare_radius * 0.75
		mi.position = Vector3(cos(a) * r, -0.7, sin(a) * r)
		mi.rotation = Vector3(-sin(a) * 0.45, 0, cos(a) * 0.45)
		holder.add_child(mi)
		tw.tween_property(mi, "position:y", 0.45, 0.14).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(0.7)
	tw.chain().tween_property(holder, "position:y", holder.position.y - 1.4, 0.4)
	tw.chain().tween_callback(holder.queue_free)
	if _player == null:
		return
	var d := _player.global_position - at
	if absf(d.y) < 1.8 and Vector2(d.x, d.z).length() <= snare_radius:
		hurt_player(damage)
		if _player.has_method("apply_player_slow"):
			_player.call("apply_player_slow", snare_slow, snare_time)
