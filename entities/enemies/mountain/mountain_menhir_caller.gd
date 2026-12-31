@tool
class_name MountainMenhirCaller
extends ForestEnemy

## Thầy Cột Đá (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · DỰNG CỘT NHỐT. Giơ hai bàn tay đá lên: một vòng chấm
## đỏ hiện quanh Foxy (bán kính `cage_radius`, chừa MỘT khe hở) – hết báo thì `pillar_count` cột đá trồi lên thành
## lồng (đứng đúng chỗ cột trồi thì bị hất + mất máu). Cột cao hơn tầm nhảy, đứng `pillar_life` giây rồi đổ.
## Lồng đang dựng thì Thầy ném TẢNG ĐÁ vòng cung vào chỗ Foxy (vòng đỏ chỗ rơi).
## Thoát: chạy ra khe hở trước khi cột trồi, hoặc đập vỡ cột – BÚA 1 nhát, vũ khí khác `pillar_hits` nhát.

@export var cage_radius := 3.4
@export var pillar_count := 10
@export var pillar_life := 6.0
@export var pillar_hits := 3
@export var pillar_damage := 10
@export var boulder_radius := 1.7
@export var boulder_flight := 0.9
@export var keep_dist := 6.0

const RUNE := Color(1.0, 0.6, 0.24)

var _cage := false
var _center := Vector3.ZERO
var _gap := 0
var _gap_angle := 0.0
var _marks: Array[MeshInstance3D] = []
var _pillars: Array[Node3D] = []
var _done := false


func _init() -> void:
	display_name = "Thầy Cột Đá"
	model_path = "res://assets/models/enemies/mountain/menhir_caller/menhir_caller.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 100.0
	damage = 15
	move_speed = 2.2
	turn_speed = 5.0
	attack_range = 10.0
	windup_time = 1.1
	recover_time = 1.3
	detect_radius = 12.0
	leash_radius = 18.0
	patrol_radius = 2.0
	knockback_immune = true


func body_radius() -> float:
	return 0.6

func body_height() -> float:
	return 1.3


func attack_anim_time() -> float:
	return 0.5


func _build_visual() -> void:
	add_part(sphere(0.6), Color(0.43, 0.42, 0.39), Vector3(0, 0.6, 0), Vector3(1.1, 1.0, 1.0))
	add_part(box(Vector3(0.4, 0.1, 0.05)), RUNE, Vector3(0, 0.95, 0.55), Vector3.ONE, Vector3.ZERO, null, 1.0)


func cage_up() -> bool:
	var alive: Array[Node3D] = []
	for p in _pillars:
		if is_instance_valid(p) and not p.get("_gone"):
			alive.append(p)
	_pillars = alive
	return not _pillars.is_empty()


func _do_chase(delta: float) -> Vector3:
	var v := super(delta)
	if _player and state == State.CHASE and _to_player().length() < keep_dist - 2.0:
		v = -_to_player().normalized() * move_speed
	return v


func _windup_start() -> void:
	super()
	_cage = not cage_up()
	_clear_marks()
	if _player:
		_center = _player.global_position
	_gap = randi() % (pillar_count / 2 + 1)      # chỉ nửa vòng phía xa Thầy (xem pillar_pos)
	if _cage:
		_ring.visible = false
		for i in pillar_count:
			var m := EnemyFx.ground_disc(0.5, EnemyFx.RED, 0.45)
			add_child(m)
			_marks.append(m)
	else:
		_ring.visible = false
		var m := EnemyFx.ground_ring(boulder_radius, EnemyFx.RED, RING_ALPHA)
		EnemyFx.add_ring_fill(m)
		add_child(m)
		_marks.append(m)


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	if _player and not windup_locked():
		_center = _player.global_position
	var k := windup_progress()
	if _cage:
		for i in _marks.size():
			var p := pillar_pos(i)
			_marks[i].visible = i != _gap
			_marks[i].global_position = Vector3(p.x, EnemyFx.ground_y(self, p) + 0.05, p.z)
			_marks[i].scale = Vector3(0.55, 1, 0.55) * (0.4 + 0.6 * k)
	elif not _marks.is_empty():
		_marks[0].global_position = Vector3(_center.x, EnemyFx.ground_y(self, _center) + 0.05, _center.z)
		_marks[0].scale = Vector3(boulder_radius, 0.05, boulder_radius) * (0.4 + 0.6 * k)


func pillar_pos(i: int) -> Vector3:
	var to := global_position - _center
	to.y = 0.0
	# khe hở chọn ngẫu nhiên nhưng không bao giờ quay thẳng về phía Thầy (không cho chạy tắt tới đánh ngay)
	var a0 := atan2(to.z, to.x) + PI * 0.5
	var a := a0 + TAU * float(i) / float(pillar_count)
	return _center + Vector3(cos(a), 0, sin(a)) * cage_radius


func _attack_start() -> void:
	super()
	_done = false
	_clear_marks()
	if _cage:
		shake_camera(0.2)
		Sfx.play_3d(&"hammer_slam", global_position, -2.0, 0.05)
		for i in pillar_count:
			if i != _gap:
				_raise_pillar(pillar_pos(i))
	else:
		var from := global_position + Vector3.UP * 1.6 * total_scale()
		var to := Vector3(_center.x, EnemyFx.ground_y(self, _center), _center.z)
		var rock := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.45
		sm.height = 0.8
		sm.radial_segments = 6
		sm.rings = 3
		rock.mesh = sm
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.43, 0.42, 0.39)
		rock.material_override = rm
		var b := EnemyFx.Blast.spawn(self, to, boulder_radius, boulder_flight, damage, RUNE)
		b.on_blast = func(_p: Vector3) -> void: shake_camera(0.12)
		EnemyFx.Lob.launch(self, from, to, boulder_flight, 3.5, rock, func(_p: Vector3) -> void: pass)
		Sfx.play_3d(&"fan_swing", global_position, -4.0, 0.1)


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if _state_time >= 0.5:
		end_attack()
	return Vector3.ZERO


func _raise_pillar(p: Vector3) -> void:
	var pl := MenhirPillar.new()
	pl.caller = self
	pl.life = pillar_life
	pl.hits_needed = pillar_hits
	pl.damage = pillar_damage
	pl.center = _center
	EnemyFx.scene_parent(self).add_child(pl)
	pl.global_position = Vector3(p.x, EnemyFx.ground_y(self, p), p.z)
	_pillars.append(pl)


func _clear_marks() -> void:
	for m in _marks:
		if is_instance_valid(m):
			m.queue_free()
	_marks.clear()


func _set_state(s: State) -> void:
	if state == State.WINDUP and s != State.WINDUP:
		_clear_marks()
	super(s)


func _die(hit_dir: Vector3) -> void:
	_clear_marks()
	for p in _pillars:
		if is_instance_valid(p):
			(p as MenhirPillar).crumble()
	super(hit_dir)


## Cột đá trồi lên (StaticBody layer 1 – chắn Foxy), group `tail_hittable`: Búa 1 nhát vỡ, đòn khác `hits_needed` nhát
class MenhirPillar:
	extends StaticBody3D

	const HEIGHT := 3.6
	const RADIUS := 0.62

	var caller: Node
	var life := 6.0
	var hits_needed := 3
	var damage := 10
	var center := Vector3.ZERO
	var _hits := 0
	var _t := 0.0
	var _mesh: MeshInstance3D
	var _rune: MeshInstance3D
	var _gone := false

	func _ready() -> void:
		add_to_group("tail_hittable")
		collision_layer = 1
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = RADIUS
		cyl.height = HEIGHT
		cs.shape = cyl
		cs.position.y = HEIGHT * 0.5
		add_child(cs)
		_mesh = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = RADIUS * 0.7
		cm.bottom_radius = RADIUS
		cm.height = HEIGHT
		cm.radial_segments = 6
		_mesh.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.4, 0.39, 0.37)
		m.roughness = 0.95
		_mesh.material_override = m
		_mesh.position.y = HEIGHT * 0.5
		add_child(_mesh)
		_rune = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 1.2, 0.05)
		_rune.mesh = bm
		_rune.material_override = EnemyFx.unshaded(MountainMenhirCaller.RUNE)
		_rune.position = Vector3(0, HEIGHT * 0.6, RADIUS * 0.82)
		_mesh.add_child(_rune)
		_rune.position = Vector3(0, 0.3, RADIUS * 0.82)
		# trồi lên từ dưới đất
		_mesh.position.y = -HEIGHT * 0.5
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_mesh, "position:y", HEIGHT * 0.5, 0.28)
		EnemyFx.burst(get_parent(), global_position + Vector3.UP * 0.3, Color(0.5, 0.47, 0.42), 8, 3.5)
		_check_impale()

	## Foxy đứng đúng chỗ cột trồi: mất máu + bị hất vào trong lồng
	func _check_impale() -> void:
		var pl := EnemyFx.first_player(self)
		if pl == null:
			return
		var d := pl.global_position - global_position
		if absf(d.y) > 1.6 or Vector2(d.x, d.z).length() > RADIUS + 0.45:
			return
		EnemyFx.hurt(caller, pl, damage, global_position)
		var push := center - global_position
		push.y = 0.0
		if push.length() < 0.01:
			push = Vector3(d.x, 0, d.z)
		if pl is CharacterBody3D:
			(pl as CharacterBody3D).velocity = push.normalized() * 7.0 + Vector3.UP * 5.0
			pl.set("knockback_timer", 0.3)

	func _physics_process(delta: float) -> void:
		_t += delta
		if _t >= life and not _gone:
			crumble()
		elif life - _t < 1.0 and _mesh:
			_mesh.position.x = sin(_t * 50.0) * 0.04

	func on_tail_hit(_attacker_pos: Vector3, _from_echo: bool) -> void:
		if _gone:
			return
		var pl := EnemyFx.first_player(self)
		var w: Variant = pl.get("current_weapon") if pl else null
		_hits += hits_needed if w == &"Hammer" else 1
		EnemyFx.burst(get_parent(), global_position + Vector3.UP * 1.2, Color(0.6, 0.56, 0.5), 6, 3.0)
		Sfx.play_3d(&"hit_armor", global_position, -4.0, 0.1)
		if _hits >= hits_needed:
			crumble()
		elif _mesh:
			var tw := create_tween()
			tw.tween_property(_mesh, "rotation:z", 0.08, 0.05)
			tw.tween_property(_mesh, "rotation:z", 0.0, 0.1)

	func crumble() -> void:
		if _gone:
			return
		_gone = true
		collision_layer = 0
		remove_from_group("tail_hittable")
		EnemyFx.burst(get_parent(), global_position + Vector3.UP * 1.0, Color(0.5, 0.47, 0.42), 14, 4.0)
		Sfx.play_3d(&"armor_break", global_position, -6.0, 0.1)
		var tw := create_tween()
		tw.tween_property(_mesh, "position:y", -HEIGHT * 0.5, 0.35)
		tw.tween_callback(queue_free)

	func can_highlight() -> bool:
		return not _gone
