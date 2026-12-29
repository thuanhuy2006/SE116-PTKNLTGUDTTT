@tool
class_name StormGorge
extends Node3D

## Vực đầy bão cát ở khu 5 (29/12/2026): trượt khỏi bậc đá, rơi xuống dưới mặt đất `catch_depth` m là bị bão cuốn đi → màn tối → về trụ hồi sinh
## gần nhất, không mất máu (như hố cát). Gốc = tâm xoáy, ngang mặt bờ. Hình: mặt bão cuộn quanh tâm + hai lớp bụi mỏng bên trên (chân cột đá, chân vách
## mờ dần vào bão) + cỏ khô, ván gỗ bị cuốn chạy vòng.

signal taken

const SHADER := preload("res://assets/shaders/desert_storm_gorge.gdshader")
const DUST := preload("res://assets/textures/desert/dust_smoke.png")
const WEED := preload("res://assets/models/desert/remake_kit/edge_tumble_roll_mesh.res")
const SPIN := 0.30

## Vùng tính là rơi (ngang × dọc) và bán kính mặt bão
@export var size := Vector2(48.0, 44.0)
@export var radius := 29.0
## Mặt bão thấp hơn mặt bờ bao nhiêu
@export var level := 4.4
@export var catch_depth := 3.2

var falls := 0
var _grab := false
var _junk: Array = []          # [node, bán kính quỹ đạo, góc, tốc độ, cỡ]
var _clock := 0.0
var _hum := 0.0


static func warm_materials() -> Array[Material]:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	return [m]


func _ready() -> void:
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	_junk.clear()
	var few := not Engine.is_editor_hint() and SettingsManager.is_mobile()
	var disc := _disc()
	# [cao hơn mặt bão, độ đậm, 1 = lớp đặc, lệch pha]
	for q: Array in [[0.0, 1.0, 1.0, 0.0], [0.8, 0.62, 0.0, 1.9]] + ([] if few else [[1.55, 0.36, 0.0, 4.1]]):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.render_priority = -3 + int(q[0] * 2.0)
		m.set_shader_parameter("dust_tex", DUST)
		m.set_shader_parameter("alpha", q[1])
		m.set_shader_parameter("light", q[2])
		m.set_shader_parameter("phase", q[3])
		m.set_shader_parameter("spin", SPIN * (1.0 + 0.35 * float(q[0])))
		_piece(disc, m).position.y = -level + float(q[0])
	if Engine.is_editor_hint():
		set_physics_process(false)
		set_process(false)
		return
	var plank := BoxMesh.new()
	plank.size = Vector3(1.5, 0.12, 0.34)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.22, 0.13)
	wood.roughness = 0.9
	plank.material = wood
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 6 if few else 11:
		var n := _piece(plank if i % 3 == 2 else WEED, null)
		_junk.append([n, rng.randf_range(5.0, 18.0), rng.randf() * TAU, rng.randf_range(0.85, 1.3), rng.randf_range(0.8, 1.3)])


func _piece(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.set_meta(&"gen", true)
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("xray_ignore")
	mi.add_to_group("no_highlight")
	add_child(mi)
	return mi


## Mặt tròn chia vòng (đỉnh dập dềnh được)
func _disc() -> ArrayMesh:
	const A := 56
	const R := 14
	var vs := PackedVector3Array([Vector3.ZERO])
	var ix := PackedInt32Array()
	for j in range(1, R + 1):
		for i in A:
			vs.append(Vector3(cos(TAU * i / A), 0, sin(TAU * i / A)) * radius * j / R)
	for i in A:
		ix.append_array([0, 1 + i, 1 + (i + 1) % A])
	for j in R - 1:
		for i in A:
			var a := 1 + j * A + i
			var b := 1 + j * A + (i + 1) % A
			ix.append_array([a, a + A, b, b, a + A, b + A])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


func _process(delta: float) -> void:
	var f := SandTravel.foxy_of(get_tree())
	var near := f != null and global_position.distance_to(f.global_position) < radius + 32.0
	visible = near
	if not near:
		return
	_clock += delta
	for q in _junk:
		var r: float = q[1]
		var a: float = q[2] + _clock * SPIN * q[3] * lerpf(1.0, 1.9, smoothstep(16.0, 3.0, r))
		var n := q[0] as Node3D
		n.position = Vector3(cos(a) * r, -level + 0.55 + 0.5 * sin(_clock * 2.6 * q[3] + r), sin(a) * r)
		n.rotation = Vector3(_clock * 3.1 * q[3], -a, _clock * 1.9 * q[3])
		n.scale = Vector3.ONE * q[4]
	_hum -= delta
	if _hum <= 0.0:
		_hum = randf_range(1.5, 2.2)
		Sfx.play(&"fan_wind_wave", lerpf(-12.0, -22.0, clampf((global_position.distance_to(f.global_position) - radius) / 12.0, 0.0, 1.0)), 0.08, 0.48)


## Hướng gió tại một chỗ: vòng quanh tâm
func wind_at(p: Vector3) -> Vector3:
	var d := (p - global_position) * Vector3(1, 0, 1)
	return Vector3(-d.z, 0, d.x).normalized() if d.length() > 0.5 else Vector3.BACK


func _physics_process(_delta: float) -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f == null or _grab or f.cinematic_lock or SandTravel.busy or f.is_dead():
		return
	var d := f.global_position - global_position
	if d.y > -catch_depth or d.y < -14.0 or absf(d.x) > size.x * 0.5 or absf(d.z) > size.y * 0.5:
		return
	_take(f)


func _take(f: Foxy3D) -> void:
	_grab = true
	falls += 1
	taken.emit()
	SandTravel.hold(f, true, 4.0)
	f.lock_camera_to((f.get_node("CameraPivot") as Node3D).global_position)
	f.animator.play(&"fall", 0.1)
	var vis := f.get_node("VisualRoot") as Node3D
	var tw := f.create_tween().set_parallel(true)
	SandTravel.motion = tw
	tw.tween_property(f, "global_position", f.global_position + wind_at(f.global_position) * 5.5 + Vector3.DOWN * 2.2, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(vis, "rotation:y", vis.rotation.y - TAU * 1.8, 1.0)
	tw.tween_property(vis, "rotation:x", -1.1, 0.6)
	SandFx.puff(get_parent(), f.global_position + Vector3.UP * 0.4, 1.7, 20)
	Sfx.play(&"fan_tornado", -2.0, 0.0, 0.75)
	f.trigger_screen_shake(0.16, 0.7)
	var lv := SandTravel.level_of(self)
	if lv != null and lv.fall_to(f, "storm"):
		while is_inside_tree() and lv.is_respawning:
			await get_tree().process_frame
	elif lv != null:             # màn không phải current_scene (autotest): đưa về ngay
		await get_tree().create_timer(0.9).timeout
		f.global_position = lv.respawn_position
	if not is_inside_tree() or not is_instance_valid(f):
		return
	SandTravel.stop_motion()
	SandTravel.reset_look(f)
	f.unlock_camera()
	SandTravel.hold(f, false)
	_grab = false
