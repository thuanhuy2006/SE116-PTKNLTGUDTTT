class_name FireflyLantern
extends StaticBody3D

## Lồng đom đóm (khu ngày đêm, sương đêm): BAN ĐÊM chém lồng thì một đàn đom đóm bay ra, dẫn đường theo `path`
## (điểm thế giới – lời giải mê cung). Đàn bay trước Foxy, đi xa quá `lead_distance` thì dừng chờ; để lạc
## (cách đàn quá `lost_distance` trong `lost_time` giây) thì đàn tan – phải chém lồng khác / chém lại.
## Đàn và vệt bay qua khoét sương (group "fog_clearer" – NightFog đọc `fog_clear_points()`).
## Ban ngày lồng tối, chém chỉ hiện gợi ý.

signal released
signal arrived

@export var path: PackedVector3Array = PackedVector3Array()
@export var speed := 3.6
@export var lead_distance := 3.0
@export var lost_distance := 11.0
@export var lost_time := 4.0
## Tới cuối đường thì đàn lượn tại chỗ bấy nhiêu giây rồi tan
@export var linger := 10.0
## Vệt đã bay qua còn sáng bấy nhiêu giây (0 = không để lại vệt: sương phủ lại ngay sau đàn đom đóm)
@export var trail_life := 0.0
## Bán kính vùng sáng quanh đàn đom đóm (Foxy đi theo trong vòng này mới thấy đường)
@export var swarm_radius := 4.0

var _swarm: Node3D
var _dots: Array[Node3D] = []
var _seed: Array[Vector3] = []
var _idx := 0
var _lost := 0.0
var _end_left := 0.0
var _trail: Array[Vector4] = []
var _trail_t: Array[float] = []
var _since_trail := 0.0
var _cage_mat: StandardMaterial3D
var _player: Node3D
var _hint_cd := 0.0


func _ready() -> void:
	add_to_group("tail_hittable")
	add_to_group("fog_clearer")
	add_to_group("firefly_lantern")
	if get_node_or_null("Visual") == null:
		_build()
	_cage_mat = (get_node("Visual/Cage") as MeshInstance3D).material_override as StandardMaterial3D
	DayNight.time_changed.connect(func(_n: bool) -> void: _update_glow())
	_update_glow()


func is_active() -> bool:
	return _swarm != null


func _build() -> void:
	var v := Node3D.new()
	v.name = "Visual"
	add_child(v)
	Vis.node(v, "Pole", Vis.box(Vector3(0.16, 2.3, 0.16)), Vis.mat(Color(0.6, 0.65, 0.35)), Vector3(0, 1.15, 0))
	Vis.node(v, "Arm", Vis.box(Vector3(0.7, 0.1, 0.1)), Vis.mat(Color(0.6, 0.65, 0.35)), Vector3(0.3, 2.25, 0))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 1.0, 0.55, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.8, 1.0, 0.4)
	var cage := Vis.node(v, "Cage", Vis.cyl(0.28, 0.32, 0.6), null, Vector3(0.6, 1.85, 0))
	cage.material_override = m
	var light := OmniLight3D.new()
	light.name = "Glow"
	light.light_color = Color(0.8, 1.0, 0.45)
	light.omni_range = 4.0
	light.position = Vector3(0.6, 1.85, 0)
	v.add_child(light)
	Vis.shape(self, Vis.box_shape(Vector3(1.2, 2.6, 0.8)), Vector3(0.3, 1.3, 0))


func _update_glow() -> void:
	var lit := DayNight.is_night and _swarm == null
	if _cage_mat:
		_cage_mat.emission_energy_multiplier = 1.6 if lit else 0.15
	var l := get_node_or_null("Visual/Glow") as OmniLight3D
	if l:
		l.light_energy = 1.2 if lit else 0.0


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	if not DayNight.is_night:
		if _hint_cd <= 0.0:
			_hint_cd = 2.5
			get_tree().call_group("hud", "flash_message", "Đom đóm đang ngủ – quay lại khi trời tối.", 2.0)
		return
	if _swarm != null or path.size() < 2:
		return
	if not WeaponGate.check(self, &"Sword", _from):
		return
	release()


func release() -> void:
	_swarm = Node3D.new()
	_swarm.name = "FireflySwarm"
	_swarm.top_level = true
	add_child(_swarm)
	_swarm.global_position = path[0] + Vector3(0, 1.2, 0)
	var m := Vis.mat(Color(1.0, 1.0, 0.55), true)
	m.emission_energy_multiplier = 2.5
	var mesh := Vis.sphere(0.08)
	_dots.clear()
	_seed.clear()
	for i in 16:
		var d := MeshInstance3D.new()
		d.mesh = mesh
		d.set_surface_override_material(0, m)
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_swarm.add_child(d)
		_dots.append(d)
		_seed.append(Vector3(randf() * TAU, randf() * TAU, randf_range(0.6, 1.6)))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 1.0, 0.6)
	light.light_energy = 1.5
	light.omni_range = 5.0
	_swarm.add_child(light)
	_idx = 1
	_lost = 0.0
	_end_left = linger
	_since_trail = 99.0
	_update_glow()
	released.emit()


func _dissolve() -> void:
	if _swarm:
		_swarm.queue_free()
	_swarm = null
	_dots.clear()
	_update_glow()


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta
	var now := Time.get_ticks_msec() * 0.001
	while not _trail_t.is_empty() and now - _trail_t[0] > trail_life:
		_trail.pop_front()
		_trail_t.pop_front()
	if _swarm == null:
		return
	if not DayNight.is_night:
		_dissolve()
		return
	if _player == null or not is_instance_valid(_player):
		var ps := get_tree().get_nodes_in_group("player")
		_player = ps[0] if ps.size() > 0 else null
	var pos := _swarm.global_position
	var flat := Vector2(pos.x, pos.z)
	var pd := 0.0
	if _player:
		pd = flat.distance_to(Vector2(_player.global_position.x, _player.global_position.z))
	# Lạc đàn
	if pd > lost_distance:
		_lost += delta
		if _lost >= lost_time:
			get_tree().call_group("hud", "flash_message", "Đàn đom đóm tan mất… tìm lồng khác!", 2.0)
			_dissolve()
			return
	else:
		_lost = 0.0
	if _idx < path.size():
		if pd <= lead_distance:
			var target := path[_idx] + Vector3(0, 1.2, 0)
			var step := speed * delta
			var to := target - pos
			if to.length() <= step:
				_swarm.global_position = target
				_idx += 1
				if _idx >= path.size():
					arrived.emit()
			else:
				_swarm.global_position = pos + to.normalized() * step
	else:
		_end_left -= delta
		if _end_left <= 0.0:
			_dissolve()
			return
	_since_trail += delta * speed
	if trail_life > 0.0 and _since_trail >= 3.0:
		_since_trail = 0.0
		_trail.append(Vector4(pos.x, pos.z, 2.6, 0.75))
		_trail_t.append(now)
		if _trail.size() > 14:
			_trail.pop_front()
			_trail_t.pop_front()
	var t := now
	for i in _dots.size():
		var s: Vector3 = _seed[i]
		_dots[i].position = Vector3(sin(t * 1.4 * s.z + s.x) * 0.9, sin(t * 2.1 + s.y) * 0.35, cos(t * 1.1 * s.z + s.y) * 0.9)


func fog_clear_points() -> Array[Vector4]:
	var out: Array[Vector4] = []
	if _swarm:
		out.append(Vector4(_swarm.global_position.x, _swarm.global_position.z, swarm_radius, 1.0))
	out.append_array(_trail)
	# Lồng đang sáng soi một khoảng nhỏ
	if DayNight.is_night:
		out.append(Vector4(global_position.x, global_position.z, 2.2, 0.6))
	return out


## Vị trí đàn (test / sóc)
func swarm_position() -> Vector3:
	return _swarm.global_position if _swarm else Vector3.INF


## "Vũ khí là chìa khóa" (12/2026): chỉ Kiếm tác dụng – huy hiệu InteractHighlight hiện icon Kiếm, vũ khí khác nảy lại
func interact_weapon() -> StringName:
	return &"Sword"
