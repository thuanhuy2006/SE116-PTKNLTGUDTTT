@tool
class_name SwampBroodMother
extends ForestEnemy

## Mẹ Trứng (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · GIEO TRỨNG. Không lao vào đánh: giữ khoảng cách
## `keep_dist`, bọc trứng trên lưng phồng lên (vòng đỏ nhỏ ở `eggs_per_throw` chỗ quanh Foxy) rồi NÉM TRỨNG vòng cung
## tới đó. Trứng (`SwampBroodEgg`) nằm lại: dẫm vào thì vỡ (mất máu + chậm), để yên `hatch_time` giây thì NỞ thành
## Đỉa con. Chém vỡ trứng trước khi nở, hoặc lờ trứng mà dí đánh Mẹ (chạy chậm, máu vừa). Tối đa `max_eggs` trứng.
## Foxy áp sát (< `flick_range`) thì quật bọc trứng một vòng đẩy ra.

@export var keep_dist := 6.5
@export var eggs_per_throw := 3
@export var egg_spread := 2.4
@export var egg_flight := 0.75
@export var max_eggs := 6
@export var flick_range := 2.2

var _flick := false
var _spots: Array[Vector3] = []
var _marks: Array[MeshInstance3D] = []
var _done := false


func _init() -> void:
	display_name = "Mẹ Trứng"
	model_path = "res://assets/models/enemies/swamp/brood_mother/brood_mother.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 70.0
	damage = 5
	move_speed = 2.3
	turn_speed = 6.0
	attack_range = 9.0
	windup_time = 0.9
	recover_time = 1.4
	detect_radius = 11.0
	leash_radius = 16.0
	patrol_radius = 2.0


func body_radius() -> float:
	return 0.55

func body_height() -> float:
	return 1.0


func attack_anim_time() -> float:
	return 0.45


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.36, 0.29, 0.23), Vector3(0, 0.3, -0.25), Vector3(0.5, 0.4, 0.5))
	add_part(sphere(0.5), Color(0.79, 0.84, 0.48), Vector3(0, 0.6, 0.25), Vector3(0.9, 0.8, 1.0), Vector3.ZERO, null, 0.4)


func live_eggs() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("brood_egg"):
		if (e as SwampBroodEgg).mother == self and not (e as SwampBroodEgg).is_dead():
			n += 1
	return n


func _do_chase(delta: float) -> Vector3:
	var v := super(delta)
	if _player and state == State.CHASE:
		var to := _to_player()
		if to.length() < keep_dist - 2.0 and to.length() > flick_range:
			v = -to.normalized() * move_speed
	return v


func _can_start_attack() -> bool:
	if _player and _to_player().length() < flick_range:
		return true
	return live_eggs() < max_eggs


func _windup_start() -> void:
	super()
	_flick = _player != null and _to_player().length() < flick_range
	_ring.visible = _flick
	_clear_marks()
	if _flick:
		return
	for i in eggs_per_throw:
		var m := EnemyFx.ground_ring(0.7)
		add_child(m)
		_marks.append(m)
	_pick_spots()


func _pick_spots() -> void:
	_spots.clear()
	if _player == null:
		return
	var c := _player.global_position
	var base := randf() * TAU if _spots.is_empty() else 0.0
	for i in eggs_per_throw:
		# 1 trứng ngay chỗ Foxy, các trứng còn lại vây quanh
		var p := c
		if i > 0:
			var a := base + TAU * float(i) / float(eggs_per_throw - 1 if eggs_per_throw > 1 else 1)
			p = c + Vector3(cos(a), 0, sin(a)) * egg_spread
		_spots.append(p)


func _windup_update(delta: float) -> void:
	super(delta)
	if _flick:
		_ring.scale = Vector3(flick_range, 0.05, flick_range) * clampf(_state_time / windup_time, 0.3, 1.0)
		return
	_ring.visible = false
	if not windup_locked() and _player:
		var shift := _player.global_position - (_spots[0] if not _spots.is_empty() else _player.global_position)
		for i in _spots.size():
			_spots[i] += shift
	for i in _marks.size():
		if i < _spots.size():
			var p := _spots[i]
			_marks[i].global_position = Vector3(p.x, EnemyFx.ground_y(self, p) + 0.05, p.z)
			_marks[i].scale = Vector3(0.7, 0.05, 0.7) * clampf(_state_time / windup_time, 0.3, 1.0)


func _attack_start() -> void:
	super()
	_done = false
	_clear_marks()
	if not _flick:
		Sfx.play_3d(&"enemy_spit", global_position, -2.0, 0.1)
		var from := global_position + Vector3.UP * 1.1 * total_scale() - forward() * 0.3
		for p in _spots:
			var to := Vector3(p.x, EnemyFx.ground_y(self, p), p.z)
			var egg_vis := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.22
			sm.height = 0.55
			egg_vis.mesh = sm
			egg_vis.material_override = EnemyFx.unshaded(Color(0.95, 0.9, 0.62))
			EnemyFx.Lob.launch(self, from, to, egg_flight, 2.6, egg_vis, _lay_egg)


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if _flick and not _done and _state_time >= 0.12:
		_done = true
		_burst(Color(0.79, 0.84, 0.48), 10)
		if try_hit_player(flick_range) and _player is CharacterBody3D:
			var away := _player.global_position - global_position
			away.y = 0.0
			(_player as CharacterBody3D).velocity = away.normalized() * 8.0 + Vector3.UP * 4.0
	if _state_time >= 0.45:
		end_attack()
	return Vector3.ZERO


func _lay_egg(at: Vector3) -> void:
	if not is_inside_tree() or is_dead():
		return
	var e := SwampBroodEgg.new()
	e.name = "BroodEgg"
	e.mother = self
	get_parent().add_child(e)
	e.global_position = at + Vector3.UP * 0.1
	e.home = e.global_position
	e.spawn_in()


func _clear_marks() -> void:
	for m in _marks:
		if is_instance_valid(m):
			m.queue_free()
	_marks.clear()


func _set_state(s: State) -> void:
	if state == State.WINDUP and s != State.WINDUP:
		_clear_marks()
	super(s)
