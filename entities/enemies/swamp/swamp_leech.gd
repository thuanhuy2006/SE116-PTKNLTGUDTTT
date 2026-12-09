@tool
class_name SwampLeech
extends ForestEnemy

## Đỉa (GDD 5.1.5) – Nhỏ · Bầy. Trồi lên từ nước (vòng gợn nước báo trước `emerge_warn` s rồi nhảy lên bờ / bè),
## bò sát theo Foxy, báo đòn như Thỏ rừng (dấu "!" + vệt đỏ đúng quãng lao, 0,15 s cuối khóa hướng) rồi lao bám:
## trúng thì mất `damage` máu, bị chậm `slow_mult` trong `slow_time` s và (12/2026) ĐỈA BÁM LÊN NGƯỜI hút máu dần
## tới khi Foxy lướt / nhảy rũ ra (xem mục "Bám người"). Máu 2 nhát kiếm.
## Phục kích (12/2026): lúc đang trồi (vòng gợn nước → nhảy / bò lên) mà Búa đập đất / sóng chấn trúng → đỉa bị đánh văng
## xuống nước, chết luôn (tính là hạ – trận bè vẫn đếm).

@export var lunge_speed := 7.0
@export var lunge_time := 0.3
@export_range(0.1, 1.0) var slow_mult := 0.6
@export var slow_time := 1.5
## Vòng gợn nước báo chỗ đỉa sắp trồi lên (s)
@export var emerge_warn := 0.9
## Trồi lên: bật khỏi nước một đoạn ngắn `emerge_hop` m (0,45 s) rồi BÒ lên bờ với `crawl_speed` m/s
@export var emerge_hop := 1.6
@export var crawl_speed := 2.0

var _bit := false
var _emerging := false
var _emerge_tw: Tween
var _emerge_ripple: Node3D


func _init() -> void:
	role = Role.PACK
	display_name = "Đỉa"
	model_path = "res://assets/models/enemies/swamp/leech/leech.glb"
	model_scale = 1.3
	size_class = SizeClass.SMALL
	max_hp = 20.0
	damage = 5
	move_speed = 3.3
	turn_speed = 9.0
	attack_range = 2.2
	windup_time = 0.45
	recover_time = 0.7
	detect_radius = 24.0
	leash_radius = 40.0
	patrol_radius = 1.5
	knockback_strength = 5.5
	heal_drop_chance = 0.08


func body_radius() -> float:
	return 0.32

func body_height() -> float:
	return 0.5


func attack_anim_time() -> float:
	return 0.4


func _build_visual() -> void:
	var skin := Color(0.24, 0.3, 0.18)
	for i in 4:
		add_part(sphere(0.5), skin.lightened(i * 0.04), Vector3(0, 0.2, 0.3 - i * 0.22), Vector3(0.36, 0.3, 0.32))
	add_part(sphere(0.5), Color(0.6, 0.15, 0.2), Vector3(0, 0.22, 0.45), Vector3(0.18, 0.18, 0.12))


## Trồi lên từ nước ở `from` (dưới mặt nước, ngoài mép bè) → nhảy lên `onto` (trên bè). Trước đó vòng gợn nước báo
## `emerge_warn` s. Gọi sau khi đã add vào cây (KillCountEncounter / đợt quái).
func emerge(from: Vector3, onto: Vector3) -> void:
	_emerging = true
	set_active(false)
	global_position = from
	home = onto
	add_to_group("ambush")
	var ripple := _ripple(from)
	_emerge_ripple = ripple
	var tw := create_tween()
	_emerge_tw = tw
	tw.tween_interval(emerge_warn)
	tw.tween_callback(func() -> void:
		if is_instance_valid(ripple):
			ripple.queue_free()
		set_active(true)
		set_physics_process(false)
		face(onto - from)
		_facing = _target_facing
		visual.rotation.y = _facing
		play_once(&"Emerge", 0.5)
		_splash(from))
	var flat := Vector3(onto.x - from.x, 0, onto.z - from.z)
	var hop_k := clampf(emerge_hop / maxf(flat.length(), 0.01), 0.0, 1.0)
	var mid := from.lerp(onto, hop_k)
	mid.y = lerpf(from.y, onto.y, hop_k) + 0.1
	tw.tween_method(func(k: float) -> void:
		var p := from.lerp(mid, k)
		p.y += sin(k * PI) * (1.4 if hop_k >= 1.0 else 0.8)
		global_position = p, 0.0, 1.0, 0.45)
	if hop_k < 1.0:
		var crawl_t := mid.distance_to(onto) / crawl_speed
		tw.tween_callback(func() -> void:
			if anim and anim.has_animation(&"Move"):
				anim.play(&"Move", 0.15))
		tw.tween_method(func(k: float) -> void:
			global_position = mid.lerp(onto, k)
			if body_pivot:
				body_pivot.scale = Vector3(1.0 + sin(k * crawl_t * 9.0) * 0.08, 1.0, 1.0 - sin(k * crawl_t * 9.0) * 0.12), 0.0, 1.0, crawl_t)
		tw.tween_callback(func() -> void:
			if body_pivot:
				body_pivot.scale = Vector3.ONE)
	tw.tween_callback(func() -> void:
		_emerging = false
		velocity = Vector3.ZERO
		set_physics_process(true)
		_set_state(State.CHASE)
		pop_alert(0.5))   # vừa đáp lên bè: "!" báo đã thấy Foxy


## Dấu "!" bật lên `secs` giây (lúc trồi lên / phát hiện Foxy) – không đè lên "!" của báo đòn
func pop_alert(secs: float) -> void:
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		if state == State.CHASE:
			show_alert(t, secs), 0.0, secs, secs)
	tw.tween_callback(func() -> void:
		if state == State.CHASE:
			hide_alert())


func is_emerging() -> bool:
	return _emerging


func is_ambush_hidden() -> bool:
	return _emerging and state != State.DEAD


func ambush_marker_radius() -> float:
	return 1.1


func ambush_hit(kind: StringName, from: Vector3) -> bool:
	if kind != &"hammer" or not _emerging:
		return false
	if _emerge_tw and _emerge_tw.is_valid():
		_emerge_tw.kill()
	if is_instance_valid(_emerge_ripple):
		_emerge_ripple.queue_free()
	_emerging = false
	if not active:
		set_active(true)
	set_physics_process(true)
	_splash(global_position)
	float_text("VĂNG XUỐNG NƯỚC!", Color(0.6, 0.9, 1.0), global_position + Vector3.UP * 1.2)
	var d := global_position - from
	d.y = 0.0
	_die(d)
	return true


func _ripple(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "EmergeRipple"
	var parent: Node = get_parent()
	parent.add_child(root)
	root.global_position = Vector3(at.x, at.y, at.z)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.95, 0.8, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 2:
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.42
		tm.outer_radius = 0.5
		r.mesh = tm
		r.material_override = mat
		r.scale = Vector3(1, 0.1, 1)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(r)
		var tw := r.create_tween().set_loops()
		tw.tween_interval(i * 0.35)
		tw.tween_property(r, "scale", Vector3(2.0, 0.1, 2.0), 0.7).from(Vector3(0.4, 0.1, 0.4))
	# bọt sủi
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0, -2, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.4
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 4
	sm.rings = 2
	sm.material = mat
	p.mesh = sm
	root.add_child(p)
	return root


func _splash(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 16
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -12, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 4
	sm.rings = 2
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.6, 0.72, 0.62)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = m
	p.mesh = sm
	get_parent().add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## Quãng lao + tầm cắn (độ dài vệt đỏ)
func lunge_reach() -> float:
	return lunge_speed * lunge_time + 0.8


func _windup_start() -> void:
	super()
	_shaken = false
	_ring.visible = false   # đòn lao thẳng: vệt đỏ thay vòng


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	show_lane(lunge_reach(), body_radius() * 2.0 + 0.5, 0.3 + 0.7 * k, windup_locked())
	# co mình lấy đà
	body_pivot.scale = Vector3(1.15, 0.8, 0.85 - 0.1 * k)


func _set_state(s: State) -> void:
	if state == State.WINDUP and s != State.WINDUP and body_pivot:
		body_pivot.scale = Vector3.ONE
	if _latched and s != State.ATTACK:
		# bị đánh văng / ngắt giữa lúc đang bám → nhả ra
		_latched = false
		collision_mask = 1
		if _hint:
			_hint.visible = false
	super(s)


func _attack_start() -> void:
	super()
	_bit = false
	body_pivot.scale = Vector3.ONE
	var dir := forward()
	velocity.x = dir.x * lunge_speed
	velocity.z = dir.z * lunge_speed
	velocity.y = 2.5


func _attack_update(delta: float) -> Vector3:
	if _latched:
		return _latch_update(delta)
	if not _bit and try_hit_player(0.85):
		_bit = true
		if _player and _player.has_method("apply_player_slow"):
			_player.call("apply_player_slow", slow_mult, slow_time)
		if can_latch and _latch_count() < max_latched:
			_start_latch()
			return Vector3.ZERO
	if _state_time >= lunge_time and is_on_floor():
		velocity.x *= 0.25
		velocity.z *= 0.25
		end_attack()
	return Vector3.ZERO


# ---------- Bám người (moveset 12/2026) ----------
## Cắn trúng → BÁM lên người Foxy: hút `drain_amount` máu mỗi `drain_tick` s (không bất tử, không đẩy lùi, không hút
## chết), Foxy chậm `latch_slow`. Rũ ra bằng LƯỚT hoặc NHẢY → đỉa văng ra choáng `shaken_stun` s (nhận x1,5).
## Tối đa `max_latched` con bám cùng lúc; bám quá `latch_time` s thì tự nhả.
@export_group("Bám người")
@export var can_latch := true
@export var max_latched := 2
@export var drain_amount := 2
@export var drain_tick := 0.6
@export var latch_time := 4.0
@export_range(0.1, 1.0) var latch_slow := 0.7
@export var shaken_stun := 1.4

var _latched := false
var _latch_t := 0.0
var _drain_t := 0.0
var _latch_angle := 0.0
var _shaken := false
var _hint: Label3D


func is_latched() -> bool:
	return _latched


func _latch_count() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is SwampLeech and (e as SwampLeech).is_latched():
			n += 1
	return n


func _start_latch() -> void:
	_latched = true
	_latch_t = 0.0
	_drain_t = drain_tick
	_latch_angle = randf() * TAU
	collision_mask = 0
	velocity = Vector3.ZERO
	Sfx.play_3d(&"enemy_spit", global_position, -4.0, 0.1)
	if _hint == null:
		_hint = Label3D.new()
		_hint.text = "Lướt / nhảy để rũ!"
		_hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_hint.no_depth_test = true
		_hint.font_size = 44
		_hint.outline_size = 10
		_hint.modulate = Color(1.0, 0.85, 0.4)
		_hint.top_level = true
		add_child(_hint)
	_hint.visible = true


func _latch_update(delta: float) -> Vector3:
	_latch_t += delta
	if _player == null or not is_instance_valid(_player):
		_end_latch(false)
		return Vector3.ZERO
	# bám quanh hông Foxy, xoay dần
	_latch_angle += delta * 1.6
	var off := Vector3(cos(_latch_angle), 0, sin(_latch_angle)) * 0.45
	global_position = _player.global_position + off + Vector3.UP * 0.55
	velocity = Vector3.ZERO
	face(-off)
	if _hint:
		_hint.global_position = _player.global_position + Vector3.UP * 2.9
	if _player.has_method("apply_player_slow"):
		_player.call("apply_player_slow", latch_slow, 0.2)
	_drain_t -= delta
	if _drain_t <= 0.0:
		_drain_t = drain_tick
		var h := _player.get_node_or_null("Health")
		if h and h.has_method("drain"):
			h.drain(drain_amount)
		_burst(Color(0.75, 0.1, 0.15), 3)
		body_pivot.scale = Vector3(1.2, 0.85, 1.2)
		create_tween().tween_property(body_pivot, "scale", Vector3.ONE, 0.25)
	var st := EnemyFx.player_state(_player)
	if st == "dash" or st == "attack_dash" or EnemyFx.player_airborne(self, _player, 0.5):
		_end_latch(true)
	elif _latch_t >= latch_time:
		_end_latch(false)
	return Vector3.ZERO


func _end_latch(shaken: bool) -> void:
	_latched = false
	collision_mask = 1
	if _hint:
		_hint.visible = false
	var away := global_position - (_player.global_position if _player else global_position)
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else -forward()
	global_position.y = (_player.global_position.y if _player else global_position.y) + 0.2
	_knock = away * (7.0 if shaken else 3.0)
	velocity.y = 3.0
	_release_token()
	if shaken:
		_shaken = true
		_burst(Color(0.6, 0.72, 0.62), 10)
		_set_state(State.STUN)
	else:
		_set_state(State.RECOVER)


func stun_duration() -> float:
	return shaken_stun if _shaken else super()


func damage_multiplier(_hit_dir: Vector3) -> float:
	return 1.5 if (_shaken and state == State.STUN) else 1.0


func _die(hit_dir: Vector3) -> void:
	if _latched:
		_latched = false
		collision_mask = 1
	if _hint:
		_hint.visible = false
	super(hit_dir)


func _animate(delta: float, speed: float) -> void:
	super(delta, speed)
	# bò kiểu đỉa: co duỗi thân
	if speed > 0.3 and state != State.ATTACK:
		var t := Time.get_ticks_msec() / 1000.0
		body_pivot.scale = Vector3(1.0, 1.0 + sin(t * 9.0) * 0.12, 1.0 - sin(t * 9.0) * 0.1)
