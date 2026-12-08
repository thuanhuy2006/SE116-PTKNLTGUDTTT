@tool
class_name DesertDuneCobra
extends ForestEnemy

## Hổ mang cồn cát (bổ sung 11/2026, chưa có trong GDD) – Tinh anh (ban ngày, canh khu riêng).
## Không bị đẩy lùi, không bị ngắt đòn. Luân phiên 3 đòn:
## - PHUN: bành mang, phun `spit_count` cục nọc vòng cung tỏa hình quạt về phía Foxy → vũng độc (như Rắn tro).
## - ĐỘN THỔ: chui xuống cát (không đánh trúng), gò cát trườn theo Foxy tối đa `burrow_chase_time` giây,
##   rồi dừng – vòng đỏ khóa dưới chân Foxy `burrow_lock_time` giây – phóng lên gây `erupt_damage` trong
##   `erupt_radius` m. Lúc trồi lên đứng sõng `erupt_exposed` giây → cơ hội dồn đòn.
## - QUẬT ĐUÔI: Foxy đứng sát (< `sweep_radius`) thì quật đuôi một vòng (vòng đỏ quanh thân) – lướt ra ngoài.
## Dưới 50% máu gọi `summon_vipers` Rắn cát (một lần).

const VIPER_SCRIPT := "res://entities/enemies/desert/desert_sand_viper.gd"

enum Move { SPIT, BURROW, SWEEP }

@export var spit_count := 3
@export var spit_spread_deg := 22.0
@export var burrow_speed := 6.0
@export var burrow_chase_time := 2.2
@export var burrow_lock_time := 0.65
@export var erupt_radius := 1.9
@export var erupt_damage := 20
@export var erupt_exposed := 0.9
@export var sweep_radius := 2.8
@export var summon_vipers := 2

var _cur_move: Move = Move.SPIT
var _next_ranged: Move = Move.SPIT
var _phase := 0
var _phase_t := 0.0
var _done := false
var _target := Vector3.ZERO
var _burrowing := false
var _mound: MeshInstance3D
var _summoned := false
## Vòng đỏ báo chỗ từng cục nọc sẽ rơi (đòn PHUN), tạo lần đầu dùng
var _spit_rings: Array[MeshInstance3D] = []


func _init() -> void:
	display_name = "Hổ mang cồn cát"
	model_path = "res://assets/models/enemies/desert/dune_cobra/dune_cobra.glb"
	model_scale = 1.15   # model đã to gấp 1,55 lần rắn thường → trong game ~1,6 lần
	size_class = SizeClass.ELITE
	max_hp = 280.0
	damage = 15
	move_speed = 3.0
	turn_speed = 5.0
	attack_range = 9.0
	windup_time = 0.8
	recover_time = 1.2
	interruptible = false
	knockback_immune = true
	detect_radius = 10.0
	leash_radius = 16.0
	patrol_radius = 1.5
	heal_drop_chance = 1.0


func body_radius() -> float:
	return 0.6

func body_height() -> float:
	return 1.4


func _build_visual() -> void:
	var skin := Color(0.37, 0.3, 0.25)
	add_part(sphere(0.5), skin, Vector3(0, 0.25, 0.15), Vector3(1.3, 0.5, 1.3))
	add_part(sphere(0.5), skin, Vector3(0, 0.8, -0.15), Vector3(0.35, 1.0, 0.35))
	add_part(sphere(0.5), Color(0.72, 0.63, 0.48), Vector3(0, 1.0, -0.12), Vector3(1.2, 0.9, 0.15))
	add_part(sphere(0.5), skin.lightened(0.1), Vector3(0, 1.35, -0.4), Vector3(0.6, 0.4, 0.75))


func _build_fx() -> void:
	_mound = MeshInstance3D.new()
	_mound.name = "SandMound"
	var s := SphereMesh.new()
	s.radius = 0.8
	s.height = 0.6
	s.radial_segments = 10
	s.rings = 4
	_mound.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.7, 0.45)
	m.roughness = 1.0
	_mound.material_override = m
	_mound.scale = Vector3(1.2, 0.45, 1.6)
	_mound.visible = false
	add_child(_mound)


# ---------- Chọn đòn ----------

func _windup_start() -> void:
	super()
	var dist := _to_player().length()
	if dist < sweep_radius:
		_cur_move = Move.SWEEP
	else:
		_cur_move = _next_ranged
		_next_ranged = Move.BURROW if _next_ranged == Move.SPIT else Move.SPIT
	if _player:
		_target = _player.global_position


func _windup_update(delta: float) -> void:
	set_tint(Color(1, 0.15, 0.1), 0.45 + 0.4 * sin(_state_time * 30.0))
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	match _cur_move:
		Move.SWEEP:
			var r := sweep_radius * (0.3 + 0.7 * k)
			_ring.scale = Vector3(r, 0.05, r)
		Move.SPIT:
			# Vòng đỏ ở đúng chỗ các cục nọc sẽ rơi; `windup_aim_lock` giây cuối khóa chỗ rơi
			_ring.visible = false
			if _player and not windup_locked():
				face(_to_player())
				_target = _player.global_position
			elif windup_locked():
				_target_facing = _facing
			_show_spit_rings(k)
		Move.BURROW:
			_ring.scale = Vector3(1, 0.05, 1) * (1.2 - 0.8 * k)
			if _player:
				face(_to_player())


func anim_for_state(speed: float) -> StringName:
	if state == State.ATTACK:
		match _cur_move:
			Move.SWEEP:
				return &"Sweep"
			Move.SPIT:
				return &"Spit"
			Move.BURROW:
				return &"Idle"
	return super(speed)


func attack_anim_time() -> float:
	return 0.5 if _cur_move != Move.SWEEP else 0.55


func _attack_start() -> void:
	super()
	_phase = 0
	_phase_t = 0.0
	_done = false
	if _cur_move == Move.BURROW:
		play_once(&"Burrow", 0.5, anim.get_animation(&"Burrow").length / 0.5 if anim and anim.has_animation(&"Burrow") else 1.0)


func _attack_update(delta: float) -> Vector3:
	_phase_t += delta
	match _cur_move:
		Move.SPIT:
			velocity.x = 0.0
			velocity.z = 0.0
			if not _done and _state_time >= 0.18:
				_done = true
				_spit_fan()
			if _state_time >= 0.6:
				end_attack()
		Move.SWEEP:
			velocity.x = 0.0
			velocity.z = 0.0
			if not _done and _state_time >= 0.25:
				_done = true
				shake_camera(0.12)
				Sfx.play_3d(&"hammer_swing", global_position, -1.0, 0.08, 0.95)
				_burst(Color(0.9, 0.75, 0.5), 10)
				try_hit_player(sweep_radius)
			if _state_time >= 0.6:
				end_attack()
		Move.BURROW:
			_burrow_update(delta)
	return Vector3.ZERO


## Chỗ rơi của từng cục nọc trong đòn phun (tỏa hình quạt về phía `_target`)
func _spit_landings() -> Array[Vector3]:
	var to := _target - global_position
	to.y = 0.0
	var dist := clampf(to.length(), 2.5, 9.0)
	var dir := to.normalized() if to.length() > 0.01 else forward()
	var out: Array[Vector3] = []
	for i in spit_count:
		var a := deg_to_rad(spit_spread_deg) * (i - (spit_count - 1) * 0.5)
		var land := global_position + dir.rotated(Vector3.UP, a) * dist
		land.y = _target.y
		out.append(land)
	return out


func _show_spit_rings(k: float) -> void:
	var lands := _spit_landings()
	while _spit_rings.size() < lands.size():
		_spit_rings.append(make_ground_ring())
	for i in _spit_rings.size():
		var r := _spit_rings[i]
		r.visible = i < lands.size()
		if r.visible:
			r.global_position = lands[i] + Vector3.UP * 0.06
			r.scale = Vector3(1.0, 0.05, 1.0) * DesertAshAdder.PoisonPuddle.RADIUS * (0.4 + 0.6 * k)


func _hide_spit_rings() -> void:
	for r in _spit_rings:
		r.visible = false


func _spit_fan() -> void:
	var mouth := global_position + Vector3.UP * 1.4 + forward() * 0.7
	Sfx.play_3d(&"enemy_spit", mouth, -0.5, 0.08, 0.90)
	var lands := _spit_landings()
	for i in lands.size():
		DesertAshAdder.VenomGlob.launch(self, mouth, lands[i], 0.85 + 0.05 * i, 5)
	_hide_spit_rings()


# ---------- Độn thổ ----------

func _set_burrowed(on: bool) -> void:
	_burrowing = on
	_hurt_area.collision_layer = 0 if on else 16
	_mound.visible = on
	_bar.visible = not on and active


func _burrow_update(delta: float) -> void:
	match _phase:
		0:  # chui xuống
			velocity.x = 0.0
			velocity.z = 0.0
			body_pivot.position.y = lerpf(0.0, -1.8, clampf(_phase_t / 0.5, 0.0, 1.0))
			if _phase_t >= 0.5:
				_set_burrowed(true)
				_phase = 1
				_phase_t = 0.0
		1:  # gò cát trườn theo Foxy
			body_pivot.position.y = -1.8
			var to := _to_player()
			if _player:
				_target = _player.global_position
			if to.length() < 0.6 or _phase_t >= burrow_chase_time:
				velocity.x = 0.0
				velocity.z = 0.0
				_phase = 2
				_phase_t = 0.0
				_ring.visible = true
				_ring.top_level = true
				_ring_mat.albedo_color.a = 0.85
			else:
				var v := to.normalized() * burrow_speed
				if not _ground_ahead(to.normalized()):
					v = Vector3.ZERO
				velocity.x = v.x
				velocity.z = v.z
				_mound.rotation.y = atan2(v.x, v.z)
		2:  # khóa vòng đỏ dưới chân Foxy
			velocity.x = 0.0
			velocity.z = 0.0
			var k := clampf(_phase_t / burrow_lock_time, 0.0, 1.0)
			_ring.global_position = _target + Vector3.UP * 0.06
			_ring.scale = Vector3(erupt_radius, 0.05, erupt_radius) * (0.3 + 0.7 * k)
			if _phase_t >= burrow_lock_time:
				_erupt()
		3:  # trồi lên, đứng sõng
			velocity.x = 0.0
			velocity.z = 0.0
			body_pivot.position.y = lerpf(-1.8, 0.0, clampf(_phase_t / 0.3, 0.0, 1.0))
			if _phase_t >= 0.3 + erupt_exposed:
				end_attack()


func _erupt() -> void:
	_ring.visible = false
	_ring.top_level = false
	_ring.position = Vector3(0, 0.05, 0)
	# Trồi lên đúng chỗ vòng đỏ nếu dưới đó có đất
	var q := PhysicsRayQueryParameters3D.create(_target + Vector3.UP * 1.5, _target + Vector3.DOWN * 3.0, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position = hit.position + Vector3.UP * 0.05
	_set_burrowed(false)
	_phase = 3
	_phase_t = 0.0
	if anim and anim.has_animation(&"Emerge"):
		play_once(&"Emerge", 0.6)
	_burst(Color(0.9, 0.75, 0.5), 16)
	Sfx.play_3d(&"hammer_knockup_slam", global_position, 0.0, 0.06, 1.05)
	shake_camera(0.22)
	try_hit_player(erupt_radius, erupt_damage)


func end_attack() -> void:
	if _burrowing:
		_set_burrowed(false)
	body_pivot.position.y = 0.0
	super()


func _anim_update(delta: float, speed: float) -> void:
	# Lúc độn thổ, độ cao thân do code điều khiển (không để lớp cha kéo về 0)
	if state == State.ATTACK and _cur_move == Move.BURROW:
		if anim and _anim_lock > 0.0:
			_anim_lock -= delta
		elif anim and anim.current_animation != &"Idle":
			anim.play(&"Idle")
		return
	super(delta, speed)


# ---------- Gọi rắn ----------

func _on_hit_reaction(_heavy: bool) -> void:
	if not _summoned and hp <= max_hp * 0.5:
		_summoned = true
		_summon.call_deferred()


func _summon() -> void:
	if state == State.DEAD:
		return
	get_tree().call_group("hud", "flash_message", "Hổ mang cồn cát gọi bầy rắn!", 1.6)
	play_once(&"Alert", 0.5)
	var script: Script = load(VIPER_SCRIPT)
	for i in summon_vipers:
		var v: ForestEnemy = script.new()
		v.name = "SummonViper%d" % i
		get_parent().add_child(v)
		var a := TAU * i / maxi(summon_vipers, 1) + randf() * 0.6
		v.global_position = global_position + Vector3(cos(a), 0.2, sin(a)) * 2.5
		v.home = v.global_position
		v.detect_radius = 16.0
		v.spawn_in()


func _set_state(s: State) -> void:
	if s != State.WINDUP and s != State.ATTACK:
		_hide_spit_rings()
	if _ring and s != State.WINDUP and not (s == State.ATTACK and _cur_move == Move.BURROW):
		_ring.top_level = false
		_ring.position = Vector3(0, 0.05, 0)
	super(s)


func set_active(on: bool) -> void:
	super(on)
	if _mound:
		_mound.visible = false
	_hide_spit_rings()
