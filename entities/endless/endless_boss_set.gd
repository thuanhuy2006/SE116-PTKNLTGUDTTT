class_name EndlessBossSet
extends Node3D

## Cảnh riêng của một Boss Vô Tận, dựng ngay trên Đấu trường Hộ Vệ (không đổi scene): trồi lên lúc vào trận, rút xuống
## lúc Boss đã hạ. Mỗi Boss một file `levels/endless/bosses/<loại>_set.tscn` + một lớp con (pharaoh_set.gd…); file dựng
## bằng tools/build_endless_boss_sets.gd từ màn cốt truyện – đổi số của Boss ở màn thì chạy lại công cụ.
## Luật của sân: mặt sàn phẳng, mọi thứ trong bán kính 18 m, vật cao chừa chỗ cho Foxy đi vòng phía sau.

const FlashLight := preload("res://components/perf/flash_light.gd")
const DIR := "res://levels/endless/bosses/%s_set.tscn"
const RISE_TIME := 1.1
const SINK_TIME := 1.2

## Vật trang trí quanh rìa (tools/build_endless_boss_sets.gd): mỗi mục {scene, at: Array[Transform3D]}, vẽ gộp bằng MultiMesh lúc chạy.
@export var decor: Array[Dictionary] = []
## Hạt bay trong sân: {color, color2, add (cộng sáng), dir: Vector3, size}
@export var motes: Dictionary = {}

## Vật trồi lên / rút xuống: node → độ sâu lúc chìm hẳn (m)
var _risers: Dictionary = {}
var arena: Node = null
var player: Node3D = null


## Cảnh của Boss `kind`; null nếu Boss đó không có cảnh riêng (Vệ Thần Sa Thạch).
static func make(kind: StringName) -> EndlessBossSet:
	var path := DIR % kind
	if not ResourceLoader.exists(path):
		return null
	var busy := ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
	var ps: PackedScene = ResourceLoader.load_threaded_get(path) if busy else load(path)
	var s := ps.instantiate() as EndlessBossSet
	s.name = "BossSet"
	return s


## Nạp trước cảnh của Boss sẽ gặp (gọi ngay khi biết Boss) để lúc "Ra sân!" không khựng. Máy có luồng phụ: nạp ngầm, trả về
## null; web: nạp liền, trả về cảnh – người gọi giữ lại.
static func preload_set(kind: StringName) -> PackedScene:
	var path := DIR % kind
	if not ResourceLoader.exists(path) or ResourceLoader.has_cached(path):
		return null
	var ml := Engine.get_main_loop() as SceneTree
	var gm := ml.root.get_node_or_null("GameManager") if ml != null else null
	if gm != null and bool(gm.call("can_load_in_background")):
		ResourceLoader.load_threaded_request(path)
		return null
	return load(path)


func _enter_tree() -> void:
	arena = get_parent()
	player = arena.get_node_or_null("Player") as Node3D
	_build_decor()
	if has_node("Creepers"):
		($Creepers as Node3D).scale.y = 0.01
	if has_node("Overgrowth"):
		(($Overgrowth as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("grow", 0.0)
	FlashLight.mark_under(self)


## Tông ánh sáng của trận (như THEME_* của sân, thêm "floor" = sắc sàn). Lớp con ghi đè.
func look() -> Dictionary:
	return {}


func _build_decor() -> void:
	for d: Dictionary in decor:
		var leaf: Array = d.get("leaf", [])      # [màu sáng, màu tối] của tán lá – cho hợp tông sân
		var tpl := (d["scene"] as PackedScene).instantiate() as Node3D
		var at: Array = d["at"]
		for m: MeshInstance3D in tpl.find_children("*", "MeshInstance3D", true, false):
			var local := Transform3D.IDENTITY
			var n: Node = m
			while n != tpl and n is Node3D:
				local = (n as Node3D).transform * local
				n = n.get_parent()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = m.mesh
			mm.instance_count = at.size()
			for i in at.size():
				mm.set_instance_transform(i, (at[i] as Transform3D) * local)
			var mi := MultiMeshInstance3D.new()
			mi.name = "Decor"
			mi.multimesh = mm
			mi.material_override = m.material_override if m.material_override != null else m.get_surface_override_material(0)
			var sm := mi.material_override as ShaderMaterial
			if not leaf.is_empty() and sm != null:
				sm = sm.duplicate()
				sm.set_shader_parameter("color", leaf[0])
				sm.set_shader_parameter("shade_color", leaf[1])
				mi.material_override = sm
			mi.cast_shadow = m.cast_shadow
			add_child(mi)
			add_riser(mi, 8.0)
		tpl.free()
	if not motes.is_empty():
		add_child(_make_motes())


## Hạt bay nhẹ trong sân (cát, lá, đom đóm, tàn lửa) – cả bốn sân cùng số hạt.
func _make_motes() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Motes"
	p.amount = 28
	p.lifetime = 5.0
	p.preprocess = 0.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(17, 2.2, 17)
	p.position.y = 2.6
	p.direction = (motes["dir"] as Vector3).normalized()
	p.spread = 35.0
	var v := (motes["dir"] as Vector3).length()
	p.initial_velocity_min = v * 0.5
	p.initial_velocity_max = v
	p.gravity = Vector3.ZERO
	p.angle_max = 360.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2.ONE * float(motes["size"])
	q.material = _mote_material(bool(motes["add"]))
	p.mesh = q
	var g := Gradient.new()
	var c: Color = motes["color"]
	var c2: Color = motes["color2"]
	g.set_color(0, Color(c, 0.0))
	g.set_color(1, Color(c2, 0.0))
	g.add_point(0.2, c)
	g.add_point(0.7, c2)
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func _mote_material(add: bool) -> StandardMaterial3D:
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 32
	tex.height = 32
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	return m


## Lớp con khai vật sẽ trồi lên (gọi trong _ready, vật đang ở đúng chỗ cuối cùng) → chìm sẵn dưới sàn.
func add_riser(n: Node3D, depth: float) -> void:
	_risers[n] = depth
	n.position.y -= depth
	n.visible = false


## Mở màn: mọi vật trồi lên khỏi sàn trong bụi, xong thì `_risen()`. Foxy đứng im lúc đó (không kẹt trong cột).
func rise() -> void:
	if player != null:
		player.set("cinematic_lock", true)
	Sfx.play(&"hammer_shockwave", 0.0, 0.0)
	Sfx.play(&"wave_horn", 0.0, 0.02, 0.8)
	var tw := create_tween().set_parallel()
	var i := 0
	for n: Node3D in _risers:
		n.visible = true
		var late := minf(0.08, 0.6 / _risers.size()) * float(i)
		tw.tween_property(n, "position:y", n.position.y + float(_risers[n]), RISE_TIME).set_delay(late).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		if i % _dust_every() == 0 and not n is MultiMeshInstance3D:
			_dust(n.global_position * Vector3(1, 0, 1), RISE_TIME + late)
		i += 1
	_rim_dust(RISE_TIME)
	_spread(1.0, RISE_TIME * 1.8)
	tw.chain().tween_callback(_risen)


## Lớp con: cho Boss xuất hiện.
func _risen() -> void:
	pass


## Boss vừa hạ: vật rút xuống sàn. Cả cảnh (và Boss) biến mất khi trận chốt thưởng (EndlessArena.on_boss_round_finished).
func sink() -> void:
	for c: CollisionShape3D in find_children("*", "CollisionShape3D", true, false):
		c.set_deferred("disabled", true)
	Sfx.play(&"lever_gate", -4.0)
	var tw := create_tween().set_parallel()
	tw.tween_interval(0.05)
	var i := 0
	for n: Node3D in _risers:
		if is_instance_valid(n) and n.visible:
			tw.tween_property(n, "position:y", n.position.y - float(_risers[n]), SINK_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			if i % _dust_every() == 0 and not n is MultiMeshInstance3D:
				_dust(n.global_position * Vector3(1, 0, 1), SINK_TIME)
			i += 1
			tw.tween_callback(n.hide).set_delay(SINK_TIME)
	_rim_dust(SINK_TIME)
	_spread(0.0, SINK_TIME)


## Trận đã chốt (EndlessArena.on_boss_round_finished): trả lại mọi thứ của sân (camera, trời, vũ khí…) rồi biến mất.
func close() -> void:
	reset_player()
	queue_free()


func reset_player() -> void:
	Engine.time_scale = 1.0
	if player != null and player.has_method("set_camera_zoom"):
		player.call("set_camera_zoom", 1.0, 0.6)


## Lớp phủ mép sàn (rêu, nước, cát, đá cháy) lan từ tường vào / rút ra; rễ trồi lên cùng.
func _spread(to: float, seconds: float) -> void:
	var tw := create_tween().set_parallel()
	var o := get_node_or_null("Overgrowth") as MeshInstance3D
	if o != null:
		var m := o.material_override as ShaderMaterial
		tw.tween_method(func(k: float) -> void: m.set_shader_parameter("grow", k), 1.0 - to, to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var c := get_node_or_null("Creepers") as MeshInstance3D
	if c != null:
		tw.tween_property(c, "scale:y", maxf(to, 0.01), seconds * 0.7).from(maxf(1.0 - to, 0.01)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


## Trang trí gộp chung một node nên bụi đặt riêng: 6 chỗ quanh rìa.
func _rim_dust(seconds: float) -> void:
	if decor.is_empty():
		return
	for i in 6:
		var a := deg_to_rad(35.0 + 58.0 * i)
		_dust(Vector3(sin(a), 0, -cos(a)) * 19.6, seconds)


## Nhiều vật trồi cùng lúc thì chỉ bụi ở vài chỗ.
func _dust_every() -> int:
	return maxi(1, ceili(_risers.size() / 8.0))


func _dust(at: Vector3, seconds: float) -> void:
	var p := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.32
	m.height = 0.64
	m.radial_segments = 6
	m.rings = 3
	m.material = dust_material(look().get("dust", Color(0.72, 0.62, 0.46)))
	p.mesh = m
	p.amount = 22
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 1.9
	p.emission_ring_inner_radius = 1.3
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -2.2, 0)
	var c := Curve.new()
	c.add_point(Vector2(0, 0.4))
	c.add_point(Vector2(0.35, 1.0))
	c.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = c
	add_child(p)
	p.global_position = at + Vector3(0, 0.15, 0)
	var tw := p.create_tween()
	tw.tween_interval(maxf(seconds - 0.2, 0.1))
	tw.tween_callback(p.set.bind("emitting", false))
	tw.tween_interval(1.0)
	tw.tween_callback(p.queue_free)


static func dust_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c, 0.55)
	return m


static func warm_instanced_materials() -> Array[Material]:
	return [dust_material(Color.WHITE)]
