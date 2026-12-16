@tool
class_name ForestSickleMantis
extends ForestEnemy

## Bọ Ngựa Liềm (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Vừa · NÉM VÒNG VỀ. Giương 2 lưỡi liềm tinh thể rồi ném
## ra: hai lưỡi bay theo hai cánh cung đối xứng (hình số 8 nằm ngang), giao nhau ở CHỖ Foxy đứng lúc khóa rồi quay
## về tay – trúng cả lượt đi lẫn lượt về. Đường bay vẽ sẵn bằng chuỗi chấm đỏ dưới đất lúc gồng.
## Lúc hai lưỡi còn đang bay, bọ ngựa TAY KHÔNG: đứng chờ, nhận `unarmed_mult` sát thương → né xong là lao vào chém.
## Foxy đứng quá sát (< `slash_range`) thì chém chéo hai liềm (vòng đỏ ngắn) thay vì ném.

@export var throw_min := 3.5
@export var throw_max := 10.0
@export var blade_time := 1.5
@export var blade_width := 2.6
@export var blade_damage := 10
@export var slash_range := 3.2
@export var unarmed_mult := 1.6

const BLADE_COLOR := Color(0.78, 0.62, 1.0)

var _slash := false
var _aim := Vector3.ZERO
var _dots: Array[MeshInstance3D] = []
var _blades: Array[Node3D] = []
var _done := false


func _init() -> void:
	display_name = "Bọ Ngựa Liềm"
	model_path = "res://assets/models/enemies/forest/sickle_mantis/sickle_mantis.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 50.0
	damage = 10
	move_speed = 3.0
	turn_speed = 8.0
	attack_range = 8.0
	windup_time = 0.9
	recover_time = 1.0
	detect_radius = 11.0
	leash_radius = 16.0
	patrol_radius = 2.5


func body_radius() -> float:
	return 0.4

func body_height() -> float:
	return 1.1


func attack_anim_time() -> float:
	return 0.5


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.37, 0.54, 0.23), Vector3(0, 0.5, 0.1), Vector3(0.35, 0.35, 0.8))
	for s in [-1, 1]:
		add_part(box(Vector3(0.06, 0.5, 0.1)), BLADE_COLOR, Vector3(0.18 * s, 0.7, 0.3), Vector3.ONE, Vector3.ZERO, null, 0.8)


func is_unarmed() -> bool:
	return not _blades.is_empty()


## Giữ khoảng cách vừa tầm ném; đang tay không thì đứng yên chờ liềm về
func _do_chase(delta: float) -> Vector3:
	if is_unarmed():
		if _player:
			face(_to_player())
		return Vector3.ZERO
	var v := super(delta)
	if _player and _to_player().length() < throw_min - 0.5 and _to_player().length() > slash_range and not _has_token:
		v = -_to_player().normalized() * move_speed * 0.6
	return v


func _can_start_attack() -> bool:
	return not is_unarmed()


func _windup_start() -> void:
	super()
	_slash = _player != null and _to_player().length() < slash_range
	_ring.visible = _slash
	if _player:
		_aim = _player.global_position
	if not _slash and shows_warn_lane():
		_make_dots()


func _windup_update(delta: float) -> void:
	super(delta)
	if _slash:
		_ring.scale = Vector3(slash_range, 0.05, slash_range) * clampf(_state_time / windup_time, 0.3, 1.0)
		return
	_ring.visible = false
	if _player and not windup_locked():
		_aim = _player.global_position
	_place_dots(clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0))


func _attack_start() -> void:
	super()
	_clear_dots()
	_done = false
	if not _slash:
		Sfx.play_3d(&"fan_swing", global_position, -2.0, 0.1)
		for side in [1.0, -1.0]:
			_throw(side)


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if _slash:
		if not _done and _state_time >= 0.12:
			_done = true
			_burst(BLADE_COLOR, 10)
			Sfx.play_3d(&"sword_swing", global_position, -3.0, 0.1)
			try_hit_player(slash_range)
		if _state_time >= 0.45:
			end_attack()
		return Vector3.ZERO
	# đứng chờ hai lưỡi bay về
	if _blades.is_empty() and _state_time >= 0.3:
		end_attack()
	return Vector3.ZERO


func attack_controls_velocity() -> bool:
	return true


## Đường bay một lưỡi (t 0..1): đi ra rồi về, lệch sang `side` ở lượt đi, sang phía kia ở lượt về → hai lưỡi
## đối xứng vẽ thành hình số 8 nằm ngang, giao nhau ở chỗ khóa (t = 0,5).
func blade_point(t: float, side: float, start: Vector3, aim: Vector3) -> Vector3:
	var to := aim - start
	to.y = 0.0
	var d := clampf(to.length(), throw_min, throw_max)
	var dir := to.normalized() if to.length() > 0.01 else forward()
	var lat := dir.cross(Vector3.UP)
	var p := start + dir * d * sin(t * PI) + lat * side * blade_width * sin(t * TAU)
	return p


func _make_dots() -> void:
	_clear_dots()
	for i in 22:
		var r := EnemyFx.ground_disc(0.18, EnemyFx.RED, 0.55)
		add_child(r)
		_dots.append(r)


func _place_dots(k: float) -> void:
	var n := _dots.size() / 2
	for i in _dots.size():
		var side := 1.0 if i < n else -1.0
		var t := float(i % n + 1) / float(n + 1)
		var p := blade_point(t, side, global_position, _aim)
		var dot := _dots[i]
		dot.visible = t <= 0.2 + 0.8 * k
		dot.global_position = Vector3(p.x, EnemyFx.ground_y(self, p, global_position.y) + 0.06, p.z)
		(dot.material_override as StandardMaterial3D).albedo_color.a = 0.75 if windup_locked() else 0.4


func _clear_dots() -> void:
	for d in _dots:
		if is_instance_valid(d):
			d.queue_free()
	_dots.clear()


func _throw(side: float) -> void:
	var b := SickleBlade.new()
	b.mantis = self
	b.side = side
	b.start = global_position
	b.aim = _aim
	b.secs = blade_time
	b.damage = blade_damage
	EnemyFx.scene_parent(self).add_child(b)
	b.global_position = global_position + Vector3.UP
	_blades.append(b)
	b.tree_exited.connect(func() -> void: _blades.erase(b))


func damage_multiplier(_hit_dir: Vector3) -> float:
	return unarmed_mult if is_unarmed() else 1.0


func _set_state(s: State) -> void:
	if state == State.WINDUP and s != State.WINDUP:
		_clear_dots()
	super(s)


func _die(hit_dir: Vector3) -> void:
	_clear_dots()
	for b in _blades.duplicate():
		if is_instance_valid(b):
			b.queue_free()
	super(hit_dir)


## Lưỡi liềm bay: lượt về bám theo chỗ bọ ngựa đang đứng; trúng Foxy tối đa 1 lần mỗi lượt (đi / về)
class SickleBlade:
	extends Node3D

	var mantis: ForestSickleMantis
	var side := 1.0
	var start := Vector3.ZERO
	var aim := Vector3.ZERO
	var secs := 1.5
	var damage := 10
	var _t := 0.0
	var _hit_out := false
	var _hit_back := false
	var _spin: Node3D

	func _ready() -> void:
		_spin = Node3D.new()
		add_child(_spin)
		var mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.42
		tm.outer_radius = 0.6
		tm.rings = 16
		tm.ring_segments = 4
		mi.mesh = tm
		mi.scale = Vector3(1, 0.25, 1)
		mi.material_override = EnemyFx.unshaded(ForestSickleMantis.BLADE_COLOR)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spin.add_child(mi)
		var glow := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.25
		sm.height = 0.5
		glow.mesh = sm
		glow.material_override = EnemyFx.unshaded(Color(0.85, 0.7, 1.0), 0.5, true)
		_spin.add_child(glow)

	func _physics_process(delta: float) -> void:
		_t += delta
		var k := clampf(_t / maxf(secs, 0.01), 0.0, 1.0)
		var home := start
		if is_instance_valid(mantis) and not mantis.is_dead():
			home = mantis.global_position
		# lượt về: điểm cuối trượt dần sang chỗ bọ ngựa đang đứng
		var base := start.lerp(home, maxf(k - 0.5, 0.0) * 2.0)
		var p: Vector3
		if is_instance_valid(mantis):
			p = mantis.blade_point(k, side, base, aim)
		else:
			p = start.lerp(aim, sin(k * PI))
		p.y = EnemyFx.ground_y(self, p, start.y) + 0.9
		global_position = p
		_spin.rotate_y(delta * 22.0)
		var pl := EnemyFx.first_player(self)
		if pl:
			var d := pl.global_position + Vector3.UP * 0.6 - global_position
			if Vector2(d.x, d.z).length() < 0.85 and absf(d.y) < 1.4:
				if k < 0.5 and not _hit_out:
					_hit_out = true
					EnemyFx.hurt(mantis, pl, damage, global_position)
				elif k >= 0.5 and not _hit_back:
					_hit_back = true
					EnemyFx.hurt(mantis, pl, damage, global_position)
		if k >= 1.0 or (k > 0.5 and not is_instance_valid(mantis)):
			queue_free()
