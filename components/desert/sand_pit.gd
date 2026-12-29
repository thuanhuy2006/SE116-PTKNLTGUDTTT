@tool
class_name SandPit
extends Node3D

## Hố cát lún (map Sa mạc làm lại, 12/2026). Gốc node = tâm hố, ngang mặt đất quanh hố. Địa hình bên dưới do builder khoét sẵn.
## Một luật duy nhất: hố NUỐT (27/12 bỏ hẳn kiểu phun cát nâng lên – đường lên mặt đất / lên vách là cơ quan lốc `SandVortex`).
##   PIT        hố cát trơn: hút Foxy (thoát được bằng nhảy / lướt trong `escape_time` s), chìm hẳn → về checkpoint, không mất máu.
##              Quái nhỏ bị đẩy / hất / lao vào là bị nuốt (tính là hạ), quái vừa mắc kẹt `hold_medium` s, hở lưng. Quái tự đi thì biết tránh.
##              Hố luôn mở, nuốt bao nhiêu cũng được (27/12 bỏ kiểu nuốt đủ 3 con thì lấp lại).
##   WELL_DOWN  giếng có vành đá trên mặt đất: rơi vào là xuống phố ngầm (`target` = chỗ đáp).

signal swallowed_player
signal swallowed_enemy(enemy: ForestEnemy)

enum Kind { PIT, WELL_DOWN }

const DISC_SHADER := preload("res://assets/shaders/desert_sand_pit.gdshader")
const TERRAIN_MAT := preload("res://assets/materials/desert_remake_terrain_material.tres")
const DRIFT_SHADER := preload("res://assets/shaders/desert_sand_drift.gdshader")
const RIM_SCENE := preload("res://entities/objects/desert/ancient_well_rim.tscn")
const FX := preload("res://components/desert/sand_fx.gd")   # để ShaderWarmup thấy vật liệu bụi cát
const COPY_PARAMS := ["sand_tex", "mask_noise", "sand_scale", "sand_tint", "sand_dark", "sand_light", "region_scale", "sand_warm", "sand_cool"]
const WELL_GLOW := Color(0.16, 0.62, 0.55)

@export var kind: Kind = Kind.PIT
@export var radius := 2.5
@export var depth := 1.3
@export var target: NodePath
## Sắc cát của nền quanh hố (phố ngầm tối hơn mặt đất) – đen = lấy theo địa hình Sa mạc
@export var ground_tint := Color.BLACK
## Ánh xanh ngọc hắt lên từ lòng giếng (chỉ WELL_DOWN). > 1: thêm quầng sáng tỏa lên khỏi miệng – giếng mà người chơi phải TỰ nhảy xuống
@export var light := 0.55
@export_group("Cảm giác")
## Lực kéo vào tâm (m/s) ở mép và ở tâm
@export var pull_edge := 1.6
@export var pull_core := 4.2
## Tốc độ chạy còn lại khi đang lún
@export var wade_mult := 0.55
## Lún đủ chừng này giây thì chìm hẳn (càng gần tâm lún càng nhanh)
@export var escape_time := 1.5
@export_group("Quái")
@export var hold_medium := 3.0

var sink := 0.0                 # 0..1: Foxy đã lún bao nhiêu
var eaten := 0
var _mat: ShaderMaterial
var _disc: MeshInstance3D
var _drift: MultiMeshInstance3D
var _foxy: Foxy3D
var _held := {}                 # quái vừa đang kẹt: id → lúc được thả (theo _clock)
var _clock := 0.0
var _grab := false

static var _disc_mesh: ArrayMesh


## Đĩa bán kính 1, vòng dày ở tâm (chỗ phễu dốc) – mọi hố dùng chung
static func disc_mesh() -> ArrayMesh:
	if _disc_mesh != null:
		return _disc_mesh
	var rings := 20
	var segs := 48
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	v.append(Vector3.ZERO)
	n.append(Vector3.UP)
	uv.append(Vector2(0.5, 0.5))
	for r in range(1, rings + 1):
		var k := pow(float(r) / rings, 1.25)
		for s in segs:
			var a := TAU * s / segs
			v.append(Vector3(cos(a) * k, 0, sin(a) * k))
			n.append(Vector3.UP)
			uv.append(Vector2(0.5 + cos(a) * k * 0.5, 0.5 + sin(a) * k * 0.5))
	for s in segs:
		idx.append_array([0, 1 + s, 1 + (s + 1) % segs])
	for r in range(1, rings):
		for s in segs:
			var a0 := 1 + (r - 1) * segs + s
			var a1 := 1 + (r - 1) * segs + (s + 1) % segs
			var b0 := a0 + segs
			var b1 := a1 + segs
			idx.append_array([a0, b0, a1, a1, b0, b1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	_disc_mesh = ArrayMesh.new()
	_disc_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_disc_mesh.custom_aabb = AABB(Vector3(-20, -14, -20), Vector3(40, 18, 40))
	return _disc_mesh


## Vật liệu cát xoáy lấy đúng ảnh / màu cát của địa hình Sa mạc
static func sand_material(params: Dictionary, shader: Shader = DISC_SHADER) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for p in COPY_PARAMS:
		m.set_shader_parameter(p, TERRAIN_MAT.get_shader_parameter(p))
	for p in params:
		m.set_shader_parameter(p, params[p])
	return m


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	add_to_group("sand_pit")


func _build() -> void:
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	_disc = MeshInstance3D.new()
	_disc.name = "Sand"
	_disc.set_meta(&"gen", true)
	_disc.mesh = disc_mesh()
	var p := {"radii": Vector2(radius, radius) * 1.12, "depth": depth, "open": 1.0, "shade": 0.62}
	if ground_tint != Color.BLACK:
		p["sand_tint"] = ground_tint
	match kind:
		Kind.PIT:
			p["swirl_speed"] = 1.0
			p["cone"] = 1.0
		Kind.WELL_DOWN:
			p["radii"] = Vector2(radius, radius) * 1.04
			p["depth"] = 1.5
			p["shaft_radius"] = radius * 0.62
			p["shaft_depth"] = 5.5
			p["swirl_speed"] = 1.6
			p["shade"] = 0.55
			p["glow"] = WELL_GLOW * light
	_mat = sand_material(p)
	_disc.material_override = _mat
	_disc.position.y = 0.03 if kind != Kind.WELL_DOWN else -0.85      # giếng: mặt cát tụt sâu dưới miệng
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.add_to_group("xray_ignore")
	_disc.add_to_group("no_highlight")
	add_child(_disc)
	if kind == Kind.WELL_DOWN:
		var rim := RIM_SCENE.instantiate() as Node3D
		rim.name = "Rim"
		rim.set_meta(&"gen", true)
		rim.scale = Vector3.ONE * (radius / 2.0)
		_dress_rim(rim, ground_tint)
		add_child(rim)
		if light > 1.0:
			_glow_up()
	if Engine.is_editor_hint():
		return
	# vệt bụi bị hút xoáy vào tâm
	_drift = SandFx.dust(self, 6, {"period": 2.8, "radius": Vector2(radius * 1.05, radius * 0.45), "rise": Vector2(0.15, -depth * 0.25),
			"puff": Vector2(radius * 0.62, radius * 0.4), "alpha": 0.2 if kind == Kind.PIT else 0.0, "swirl": -0.6, "ground": Vector2(-3.0, -2.5)}, 1)
	_drift.set_meta(&"gen", true)


## Quầng sáng loe dần lên khỏi miệng giếng (không dùng đèn thật – điện thoại tắt đèn điểm)
func _glow_up() -> void:
	const N := 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [bán kính, cao, độ đậm]
	var rings := [[0.70, -0.9, 0.95], [0.84, 0.1, 0.50], [1.0, 1.0, 0.16], [1.12, 2.0, 0.0]]
	for k in rings.size() - 1:
		for i in N:
			for q: Array in [[k, i], [k + 1, i], [k + 1, i + 1], [k, i], [k + 1, i + 1], [k, i + 1]]:
				var g: Array = rings[q[0]]
				var a: float = TAU * q[1] / N
				st.set_color(Color(1, 1, 1, g[2]))
				st.add_vertex(Vector3(cos(a) * g[0] * radius, g[1], sin(a) * g[0] * radius))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.10, 0.62, 0.52, 0.55)
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.name = "Quang"
	mi.set_meta(&"gen", true)
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for g in ["xray_ignore", "no_highlight", "no_hit_flash"]:
		mi.add_to_group(g)
	add_child(mi)


## Cát vun quanh vành: tô đúng màu cát của nền
static func _dress_rim(rim: Node3D, tint: Color) -> void:
	var d := rim.get_node_or_null("Drift") as MeshInstance3D
	if d == null:
		return
	d.material_override = sand_material({} if tint == Color.BLACK else {"sand_tint": tint}, DRIFT_SHADER)
	d.add_to_group("xray_ignore")


# ------------------------------------------------------------------ mỗi bước vật lý
func _physics_process(delta: float) -> void:
	_clock += delta
	var f := _find_foxy()
	if f != null and not SandTravel.busy and not _grab:
		_foxy_step(f, delta)
	if kind == Kind.PIT:
		for e in _enemies_near(radius + 1.6):
			_enemy_step(e, delta)


func _foxy_step(f: Foxy3D, delta: float) -> void:
	var d := _flat(f.global_position)
	var r := d.length()
	var dy := f.global_position.y - global_position.y
	if kind == Kind.WELL_DOWN and r < radius * 1.1 and dy > 0.0 and dy < 3.5 and not f.is_on_floor():
		f.move_and_collide(-d / maxf(r, 0.01) * minf(3.5, r / maxf(delta, 0.001)) * delta)   # nhảy vào: miệng giếng hút nhẹ vào giữa
	if kind == Kind.WELL_DOWN and r < radius and dy < -0.5 and dy > -13.0:
		_swallow(f)                # lọt vào lòng giếng là rơi luôn, không giằng co
		return
	if r > radius or dy > 0.35 or dy < -depth - 2.0:
		_unsink(f, delta)
		return
	if not f.is_on_floor() and dy > -depth * 0.6:
		_unsink(f, delta * 0.4)      # đang nhảy qua: không kéo
		return
	var dash: bool = f.fsm != null and f.fsm.current_state == f.fsm.states.dash
	if dash:
		return
	var k := 1.0 - clampf(r / radius, 0.0, 1.0)
	var in_dir := -d / maxf(r, 0.01)
	var tangent := Vector3(-in_dir.z, 0, in_dir.x)
	var pull := lerpf(pull_edge, pull_core, k)
	var step := (in_dir * minf(pull, r / maxf(delta, 0.001)) + tangent * 0.9 * (0.4 + k)) * delta
	f.move_and_collide(step)
	f.apply_player_slow(wade_mult, 0.12)
	var before := sink
	var need := escape_time if kind == Kind.PIT else 0.55
	sink = minf(sink + delta * (1.0 + 1.1 * k) / need, 1.0)
	(f.get_node("VisualRoot") as Node3D).position.y = -0.95 * smoothstep(0.0, 1.0, sink)
	if floori(before * 4.0) != floori(sink * 4.0) or before == 0.0:
		SandFx.puff(get_parent(), f.global_position + Vector3.UP * 0.1, 0.8, 7)
		Sfx.play(&"footstep_grass", 2.0, 0.08, 0.6)
		f.trigger_screen_shake(0.05 + 0.08 * sink, 0.2)
	if sink >= 1.0:
		_swallow(f)


func _unsink(f: Foxy3D, delta: float) -> void:
	if sink <= 0.0:
		return
	sink = maxf(sink - delta * 5.0, 0.0)
	(f.get_node("VisualRoot") as Node3D).position.y = -0.95 * smoothstep(0.0, 1.0, sink)


## Chìm hẳn
func _swallow(f: Foxy3D) -> void:
	_grab = true
	swallowed_player.emit()
	SandTravel.hold(f, true, 4.0)
	f.lock_camera_to((f.get_node("CameraPivot") as Node3D).global_position)
	f.animator.play(&"fall", 0.1)
	var vis := f.get_node("VisualRoot") as Node3D
	var center := global_position + Vector3.DOWN * depth * 0.8
	var tw := f.create_tween().set_parallel(true)
	SandTravel.motion = tw
	tw.tween_property(f, "global_position", center, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(vis, "rotation:y", vis.rotation.y - TAU * 1.6, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(vis, "position:y", -2.9, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	Sfx.play(&"fan_wind_wave", 0.0, 0.03, 0.55)
	f.trigger_screen_shake(0.12, 0.8)
	await get_tree().create_timer(0.55).timeout
	SandFx.puff(get_parent(), global_position + Vector3.DOWN * 0.4, radius * 0.6, 20)
	if kind == Kind.WELL_DOWN:
		await get_tree().create_timer(0.25).timeout
		var to := get_node_or_null(target) as Node3D
		sink = 0.0
		await SandTravel.drop_to(f, to.global_position, to.global_position + Vector3.UP * 0.4)
		_grab = false
		return
	var lv := SandTravel.level_of(self)
	if lv != null and lv.fall_to(f, "sand"):
		while is_inside_tree() and lv.is_respawning:
			await get_tree().process_frame
	elif lv != null:             # màn không phải current_scene (autotest): đưa về ngay
		await get_tree().create_timer(0.45).timeout
		SandTravel.stop_motion()
		SandTravel.reset_look(f)
		f.unlock_camera()
		f.global_position = lv.respawn_position
		SandTravel.hold(f, false)
	SandTravel.reset_look(f)
	sink = 0.0
	_grab = false


# ------------------------------------------------------------------ quái
func _enemies_near(r: float) -> Array[ForestEnemy]:
	var out: Array[ForestEnemy] = []
	for n in get_tree().get_nodes_in_group("forest_enemy"):
		var e := n as ForestEnemy
		if e == null or not e.active or e.is_dead() or e.has_meta(&"sand_eaten") or e.has_meta(&"walks_in"):      # walks_in: bài giới thiệu tự cho nó lún
			continue
		var d := e.global_position - global_position
		if absf(d.y) < depth + 2.5 and d.x * d.x + d.z * d.z < r * r:
			out.append(e)
	return out


## Hướng ra khỏi hố. Nằm đúng tâm thì không có "phía ngoài" → ra về phía Foxy (không thì quái kẹt mãi giữa hố)
func _way_out(d: Vector3) -> Vector3:
	if d.length() > 0.05:
		return d.normalized()
	var f := _find_foxy()
	var to := _flat(f.global_position) if f else Vector3.ZERO
	return to.normalized() if to.length() > 0.05 else Vector3.RIGHT


func _enemy_step(e: ForestEnemy, delta: float) -> void:
	if e.size_class >= ForestEnemy.SizeClass.LARGE or not e.uses_gravity():
		return
	var d := _flat(e.global_position)
	var r := d.length()
	var id := e.get_instance_id()
	var now := _clock
	if _held.has(id) and now > float(_held[id]) + 1.8:
		_held.erase(id)
	var hidden := e.is_ambush_hidden()
	# bị đẩy / bị hất / đang lao đòn, hoặc đã nằm gọn trong lòng hố
	var fell: bool = float(e.get("_slam_t")) > 0.0 or bool(e.get("_airborne")) or e.state == ForestEnemy.State.ATTACK \
			or (r < radius * 0.72 and not _held.has(id))
	# cát chảy về hố: quái đang choáng / văng dở sát mép thì trượt nốt xuống
	if not hidden and not _held.has(id) and r > radius * 0.5 and r < radius + 1.4 \
			and (e.state == ForestEnemy.State.STUN or float(e.get("_slam_t")) > 0.0):
		e.global_position -= d / r * (5.0 if e.size_class == ForestEnemy.SizeClass.SMALL else 3.0) * delta
		fell = true
	if (hidden or not fell) and not (_held.has(id) and now < float(_held[id])):
		# tự đi thì biết tránh: trượt vòng quanh mép hố
		var keep := radius + e.scaled_radius() * 0.6
		if r < keep:
			e.global_position += _way_out(d) * minf(keep - r, 6.0 * delta)
		return
	if r > radius * 0.86 or e.global_position.y > global_position.y + 0.6:
		return
	if e.size_class == ForestEnemy.SizeClass.SMALL:
		_eat(e)
	elif not _held.has(id):
		_held[id] = now + hold_medium
		e.call("_react_stun", hold_medium)
		SandFx.puff(get_parent(), e.global_position, 1.2, 14)
		Sfx.play_3d(&"land", e.global_position, 2.0, 0.05, 0.6)
	elif now < float(_held[id]):
		e.global_position -= d / maxf(r, 0.01) * minf(r, 1.6 * delta)
	elif float(e.get("_slam_t")) <= 0.0:
		# hết giờ: vùng ra khỏi hố (1,8 s sau mới kẹt lại được)
		e.velocity.y = 9.0
		e.call("_knock_push", _way_out(d) * 11.0, 18.0)


## Nuốt quái nhỏ: quay tròn chìm xuống rồi mới tính là hạ (vẫn rơi nguyên liệu)
func _eat(e: ForestEnemy) -> void:
	e.set_meta(&"sand_eaten", true)
	e.set_physics_process(false)
	e.collision_layer = 0
	eaten += 1
	swallowed_enemy.emit(e)
	SandFx.puff(get_parent(), e.global_position, 1.0, 12)
	Sfx.play_3d(&"fan_wind_wave", global_position, 0.0, 0.06, 0.7)
	# hạ gốc xuống ngay (hình giữ nguyên chỗ) – không thì con đang chìm vẫn "chiếm chỗ", chặn con bị đẩy theo sau
	e.global_position.y -= 1.7
	e.visual.position.y += 1.7
	var tw := e.create_tween().set_parallel(true)
	tw.tween_property(e, "global_position", global_position + Vector3.DOWN * (depth + 3.2), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(e.visual, "rotation:y", e.visual.rotation.y + TAU * 2.0, 0.7)
	tw.tween_property(e.visual, "scale", e.visual.scale * 0.55, 0.7)
	await tw.finished
	if is_instance_valid(e) and not e.is_dead():
		e.visible = false
		e.global_position = global_position + Vector3.UP * 0.4
		e.call("_die", Vector3.ZERO)


# ------------------------------------------------------------------
func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x - global_position.x, 0, p.z - global_position.z)


func _find_foxy() -> Foxy3D:
	if _foxy == null or not is_instance_valid(_foxy):
		_foxy = SandTravel.foxy_of(get_tree())
	return _foxy
