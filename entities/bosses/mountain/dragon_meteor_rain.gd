class_name DragonMeteorRain
extends Node3D

## Mưa thiên thạch của Rồng Đỏ (mở đầu mỗi lượt dưới đất ở pha 2): `waves` đợt phủ khắp sân, mỗi đợt là một lưới vòng báo lệch ngẫu nhiên phủ
## ~60% mặt sàn, luôn có 1 viên đúng chỗ Foxy sắp đứng – đứng yên thì trúng, chạy ra khe giữa các vòng thì thoát.
## Đá do Búa dựng KHÔNG đỡ được (viên trúng làm vỡ đá). Mỗi đợt chỉ 3 lần vẽ (vòng báo / đá / đuôi lửa – MultiMesh).
## Cả 3 đều đặt vị trí MỘT LẦN ở chỗ rơi rồi để shader tự chạy theo `t` – đừng dời từng bản mỗi khung (12/2026: có máy không thấy đá rơi).

const RING := preload("res://assets/shaders/meteor_ring.gdshader")
const TRAIL := preload("res://assets/shaders/meteor_trail.gdshader")
const ROCK := preload("res://assets/shaders/meteor_rock.gdshader")
const FALL_TIME := 0.7
const FALL_FROM := Vector3(9.0, 38.0, -6.0)

var boss: Node3D
var player: Node3D
var center := Vector3.ZERO
var floor_r := 45.0
var waves := 3
var interval := 2.0
var warn := 1.2
var radius := 5.0
var damage := 12
var hits := 0

var _t := 0.0
var _spawned := 0
var _live: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rng.randomize()


func is_done() -> bool:
	return _spawned >= waves and _live.is_empty()


func _physics_process(delta: float) -> void:
	_t += delta
	if _spawned < waves and _t >= _spawned * interval:
		_spawned += 1
		_spawn_wave()
	for w: Dictionary in _live.duplicate():
		_update_wave(w, delta)


## Lưới ô `step` m (vòng tròn bán kính r chiếm πr²/step² ≈ 60%), dời sao cho 1 vòng trùng chỗ Foxy sắp tới
func wave_points() -> PackedVector3Array:
	var step := radius * 2.29
	var aim := center
	if player and is_instance_valid(player):
		aim = player.global_position
		if player is CharacterBody3D:
			var v := (player as CharacterBody3D).velocity
			aim += Vector3(v.x, 0, v.z).limit_length(7.0) * 0.45
	var rot := _rng.randf() * TAU
	var ax := Vector3(cos(rot), 0, sin(rot))
	var az := Vector3(-ax.z, 0, ax.x)
	var n := ceili(floor_r * 2.0 / step) + 1
	var out := PackedVector3Array()
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var p := aim + ax * (i * step) + az * (j * step)
			if i != 0 or j != 0:
				p += Vector3(_rng.randf_range(-0.9, 0.9), 0, _rng.randf_range(-0.9, 0.9))
			p.y = center.y
			if Vector2(p.x - center.x, p.z - center.z).length() <= floor_r - 1.0:
				out.append(p)
	return out


func _mm(mesh: Mesh, mat: Material, basis: Basis, pts: PackedVector3Array, lift: float, delays: PackedFloat32Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(basis, pts[i] + Vector3.UP * lift))
		mm.set_instance_custom_data(i, Color(delays[i], 0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(center - Vector3(80, 10, 80), Vector3(160, 70, 160))
	add_child(mi)
	return mi


static func _mat(shader: Shader, warn_time: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("warn", warn_time)
	if shader != RING:
		m.set_shader_parameter("fall", FALL_TIME)
	if shader == ROCK:
		m.set_shader_parameter("from", FALL_FROM)
	elif shader == TRAIL:
		m.set_shader_parameter("dist", FALL_FROM.length())
	return m


## ShaderWarmup: bản vẽ nhiều thể hiện của vòng báo / đá / đuôi lửa
static func warm_instanced_materials() -> Array[Material]:
	return [_mat(RING, 1.2), _mat(ROCK, 1.2), _mat(TRAIL, 1.2)]


func _spawn_wave() -> void:
	var pts := wave_points()
	var delays := PackedFloat32Array()
	for i in pts.size():
		delays.append(_rng.randf_range(0.0, 0.35))
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * radius * 2.0
	var sm := SphereMesh.new()
	var k := radius / 5.0      # sân nhỏ (Vô Tận): vòng báo nhỏ thì đá nhỏ theo
	sm.radius = 1.4 * k
	sm.height = 2.6 * k
	sm.radial_segments = 9
	sm.rings = 5
	var tm := CylinderMesh.new()
	tm.top_radius = 0.1 * k
	tm.bottom_radius = 1.35 * k
	tm.height = 9.0 * k
	tm.cap_top = false
	tm.cap_bottom = false
	tm.radial_segments = 10
	tm.rings = 1
	var up := FALL_FROM.normalized()
	var side := up.cross(Vector3.FORWARD).normalized()
	var mats: Array[ShaderMaterial] = [_mat(RING, warn), _mat(ROCK, warn), _mat(TRAIL, warn)]
	var nodes: Array[Node] = [
		_mm(pm, mats[0], Basis.IDENTITY, pts, 0.09, delays),
		_mm(sm, mats[1], Basis.IDENTITY, pts, 0.0, delays),
		_mm(tm, mats[2], Basis(side, up, side.cross(up)), pts, 0.8, delays)]
	for m in mats:
		m.set_shader_parameter("t", 0.0)
	var done := PackedByteArray()
	done.resize(pts.size())
	_live.append({"t": 0.0, "pts": pts, "delay": delays, "done": done, "nodes": nodes, "mats": mats, "snd": 0})


func _update_wave(w: Dictionary, delta: float) -> void:
	w["t"] = float(w["t"]) + delta
	var t: float = w["t"]
	for m: ShaderMaterial in w["mats"]:
		m.set_shader_parameter("t", t)
	var pts: PackedVector3Array = w["pts"]
	var delays: PackedFloat32Array = w["delay"]
	var done: PackedByteArray = w["done"]
	for i in pts.size():
		if done[i] == 0 and t >= warn + delays[i]:
			done[i] = 1
			_impact(pts[i], w)
	w["done"] = done
	if t > warn + 0.35 + 0.4:
		for n: Node in w["nodes"]:
			n.queue_free()
		_live.erase(w)


func _impact(at: Vector3, w: Dictionary) -> void:
	for r in get_tree().get_nodes_in_group("dragon_rock"):
		var rp := (r as Node3D).global_position
		if Vector2(rp.x - at.x, rp.z - at.z).length() < radius:
			r.call("shatter")
	if player == null or not is_instance_valid(player):
		return
	var d := Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length()
	if d < 20.0 and boss:
		boss.call("_spark_at", at + Vector3.UP * 0.4, Color(1.0, 0.45, 0.1), 10)
		if int(w["snd"]) < 3:
			w["snd"] = int(w["snd"]) + 1
			Sfx.play_3d(&"stone_break", at, 0.0, 0.1, 0.65)
	if d < 12.0 and boss:
		boss.call("_shake", 0.14)
	if d <= radius and player.global_position.y - at.y < 2.5 and boss:
		hits += 1
		boss.call("_hurt_player", damage, player.global_position - at)
