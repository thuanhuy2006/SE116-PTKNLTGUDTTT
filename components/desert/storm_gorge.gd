@tool
class_name StormGorge
extends Node3D

## Vực đầy bão cát ở khu 5 (29/12/2026): trượt khỏi bậc đá, rơi xuống dưới mặt đất `catch_depth` m là bị bão cuốn đi → màn tối → về trụ hồi sinh
## gần nhất, không mất máu (như hố cát). Cả dòng cát chạy từ BẮC xuống NAM (+Z), ngược chiều người chơi. Gốc ngang mặt bờ; `surface` = lưới mặt bão do
## builder dựng sẵn (chỉ trong lòng vực, UV theo dòng chảy). Bên trên có hai lớp bụi mỏng + cỏ khô, ván gỗ bị cuốn xuôi dòng.

signal taken

const SHADER := preload("res://assets/shaders/desert_storm_gorge.gdshader")
const GRAIN := preload("res://assets/shaders/desert_storm_grain.gdshader")
const DUST := preload("res://assets/textures/desert/dust_smoke.png")
const WEED := preload("res://assets/models/desert/remake_kit/edge_tumble_roll_mesh.res")
const SPEED := 13.0           # như bão khu 1 (SandStormZone.speed)

@export var surface: Mesh
## Vùng tính là rơi (ngang × dọc), tâm là gốc node
@export var size := Vector2(60.0, 100.0)
## Mặt bão thấp hơn mặt bờ bao nhiêu
@export var level := 4.4
@export var catch_depth := 3.2
## Vật chắn dòng: x, z quanh gốc node, bán kính. Cỏ, ván trôi vòng qua; Foxy bị cuốn không xuyên vào
@export var blocks: PackedVector3Array = []
## Cỏ, ván trôi trong khoảng này (x từ – tới, z từ – tới, quanh gốc node)
@export var lane := Vector4(-20.0, 11.0, -34.0, 46.0)

var falls := 0
var _grab := false
var _junk: Array = []          # [node, x, chỗ bắt đầu 0..1, tốc độ, cỡ]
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
	# [cao hơn mặt bão, độ dày bụi, mặt kín?, lệch pha, số lớp]
	for q: Array in [[0.0, 1.0, 1.0, 0.0, 4 if few else 6]] + ([[1.1, 0.22, 0.0, 2.3, 2]] if few else [[0.9, 0.24, 0.0, 1.9, 2], [1.9, 0.15, 0.0, 4.1, 2]]):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.render_priority = -3 + int(q[0] * 1.5)
		m.set_shader_parameter("dust_tex", DUST)
		m.set_shader_parameter("density", q[1])
		m.set_shader_parameter("solid", q[2])
		m.set_shader_parameter("phase", q[3])
		m.set_shader_parameter("layers", q[4])
		m.set_shader_parameter("speed", SPEED * (1.0 + 0.15 * float(q[0])))
		_piece(surface, m).position.y = -level + float(q[0])
	if Engine.is_editor_hint():
		set_physics_process(false)
		set_process(false)
		return
	_grains(320 if few else 800)
	var plank := BoxMesh.new()
	plank.size = Vector3(1.5, 0.12, 0.34)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.22, 0.13)
	wood.roughness = 0.9
	plank.material = wood
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 7 if few else 14:
		var n := _piece(plank if i % 3 == 2 else WEED, null)
		_junk.append([n, rng.randf_range(lane.x, lane.y), (i + rng.randf() * 0.7) / 14.0, rng.randf_range(0.85, 1.3), rng.randf_range(0.8, 1.3)])


## Vệt cát bay là là trên mặt bão, từ bắc xuống nam
static func _grain_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GRAIN
	m.render_priority = 1
	m.set_shader_parameter("speed", SPEED * 1.5)
	m.set_shader_parameter("len", 0.7)
	m.set_shader_parameter("width", 0.05)
	m.set_shader_parameter("alpha", 0.55)
	return m


static func warm_instanced_materials() -> Array[Material]:
	return [_grain_material()]


func _grains(count: int) -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), (i + rng.randf() * 0.8) / count, rng.randf(), rng.randf()))
	var g := MultiMeshInstance3D.new()
	g.set_meta(&"gen", true)
	g.multimesh = mm
	var m := _grain_material()
	var area := Vector2((lane.y - lane.x) * 1.45, (lane.w - lane.z) * 1.25)
	m.set_shader_parameter("size", area)
	g.material_override = m
	g.custom_aabb = AABB(Vector3(-area.x * 0.5, -1, -area.y * 0.5), Vector3(area.x, 6, area.y))
	g.position.y = -level + 0.7
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_to_group("xray_ignore")
	g.add_to_group("no_highlight")
	add_child(g)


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


func _process(delta: float) -> void:
	var f := SandTravel.foxy_of(get_tree())
	var near := f != null and global_position.distance_to(f.global_position) < size.length() * 0.5 + 24.0
	visible = near
	if not near:
		return
	_clock += delta
	for q in _junk:
		var t := fposmod(q[2] + _clock * SPEED * 0.8 * q[3] / (lane.w - lane.z), 1.0)
		var z := lerpf(lane.z, lane.w, t)
		var x: float = q[1] + 0.8 * sin(z * 0.22 + q[2] * 20.0)
		var k := smoothstep(0.0, 0.05, t) * smoothstep(1.0, 0.95, t)
		for b in blocks:
			var dx: float = x - b.x
			if b.z > 5.0:                  # bãi đáp, bờ: chìm dần vào bão trước khi tới
				k *= smoothstep(b.z - 1.0, b.z + 3.0, Vector2(dx, z - b.y).length())
			else:
				x += (signf(dx) if dx != 0.0 else 1.0) * maxf(b.z + 0.8 - absf(dx), 0.0) * exp(-pow((z - b.y) / (b.z * 2.0), 2.0))
		var n := q[0] as Node3D
		n.visible = k > 0.02
		n.position = Vector3(x, -level + 0.75 + 0.5 * sin(_clock * 3.4 * q[3] + q[2] * 9.0), z)
		n.rotation = Vector3(_clock * 6.0 * q[3], q[2] * TAU, _clock * 1.3 * q[3])
		n.scale = Vector3.ONE * maxf(q[4] * k, 0.02)
	_hum -= delta
	if _hum <= 0.0:
		_hum = randf_range(1.5, 2.2)
		Sfx.play(&"fan_wind_wave", lerpf(-12.0, -22.0, clampf((maxf(absf(f.global_position.x - global_position.x) - 23.0, 0.0)) / 12.0, 0.0, 1.0)), 0.08, 0.48)


## Bị cuốn xuôi dòng tới đâu: về nam, dừng trước bãi đáp / bờ / cột đá
func swept_to(p: Vector3) -> Vector3:
	var to := p
	for i in 12:
		var next := to + Vector3(0, 0, 0.55)
		var at := next - global_position
		for b in blocks:
			if Vector2(at.x - b.x, at.z - b.y).length() < b.z + 0.6:
				return to
		to = next
	return to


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
	tw.tween_property(f, "global_position", swept_to(f.global_position) + Vector3.DOWN * 2.2, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(vis, "rotation:y", vis.rotation.y - TAU * 1.3, 1.0)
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
