class_name WindVent
extends Area3D

## Mạch gió Sylph – lối tắt map Rừng (12/2026): giếng đá cổ khắc phù văn gió, miệng giếng bị bó rễ nhiễm (cùng kiểu
## rễ bện của RootNetwork) bóp nghẹt – chỉ rỉ ra vài làn hơi. Đứt đủ 3 củ rễ → thân rễ héo dần tới giếng → `open()`:
## camera lia tới, bó rễ khô quắt rồi vỡ, vòng phù văn sáng lên, cột gió xoáy phụt lên kèm lá bay.
## Foxy bước vào cột gió → được gió nhấc lên, bay theo đường cong (camera đi theo, vệt lá + gió) về bệ đáp `landing`.
## Hình dựng bằng code từ đá rừng (assets/models/jungle/rock), shader gió của Quạt (wind_flow / wind_ground_ring)
## và lưới rễ bện RootMesh – cùng ngôn ngữ hình với vũ khí Quạt và bộ rễ nhiễm.

signal opened

const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")
const PILLARS := ["res://assets/models/jungle/rock/pillar_a.tscn", "res://assets/models/jungle/rock/pillar_b.tscn",
	"res://assets/models/jungle/rock/pillar_c.tscn"]
const SLAB := "res://assets/models/jungle/rock/slab_a.tscn"
const LEAF_ATLAS := "res://assets/models/jungle/leaf_pile/leaf_atlas.png"

@export var landing: NodePath
## RootNetwork bóp nghẹt mạch gió: thân rễ héo tới gần (≤ `network_reach` m) thì mở (lia camera tới). Lúc vào màn mà
## bộ rễ đã đứt hết từ trước (`is_on`) thì mở ngay, không lia.
@export var network: NodePath
@export var network_reach := 4.0
@export var radius := 2.2
@export var column_height := 8.0
@export var flight_time := 2.4
@export var flight_peak := 11.0
@export var open_message := "Mạch gió đã thông – bước vào luồng gió để về Ngã ba!"
@export var first_ride_message := "Gió của Sylph đưa Foxy về Ngã ba!"

var is_open := false
var _busy := false
var _cd := 0.0
var _t := 0.0
var _ring_mat: ShaderMaterial
var _column: Node3D
var _ribbons: Node3D
var _leaves: CPUParticles3D
var _leak: CPUParticles3D
var _clog: Node3D
var _clog_mats: Array[ShaderMaterial] = []
var _runes: Array[MeshInstance3D] = []
var _rune_mat: StandardMaterial3D
var _rode_once := false


func _ready() -> void:
	add_to_group(&"wind_vent")
	collision_layer = 0
	collision_mask = 1 | 2
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius * 0.6
	cyl.height = 3.0
	cs.shape = cyl
	cs.position.y = 1.5
	add_child(cs)
	_build_well()
	_build_column()
	_build_clog()
	body_entered.connect(_on_body)
	_set_state(false, true)
	var net := get_node_or_null(network)
	if net != null:
		if net.has_signal("trunk_withered"):
			net.connect("trunk_withered", _on_trunk_withered)
		_check_network.call_deferred(net)


func _check_network(net: Node) -> void:
	if is_instance_valid(net) and bool(net.get("is_on")):
		_set_state(true, true)


func _on_trunk_withered(pos: Vector3) -> void:
	if is_open:
		return
	if Vector2(pos.x - global_position.x, pos.z - global_position.z).length() <= network_reach:
		open(true)


func _physics_process(_delta: float) -> void:
	# dự phòng: bộ rễ đã héo xong (vd vào lại màn – củ rễ khôi phục trạng thái đứt) mà chưa nhận tín hiệu
	if not is_open and _net_on():
		_set_state(true, true)


func _net_on() -> bool:
	var net := get_node_or_null(network)
	return net != null and bool(net.get("is_on"))


# ------------------------------------------------------------------ hình

func _build_well() -> void:
	# nền đá lát quanh miệng giếng
	var slab_ps: PackedScene = load(SLAB) if ResourceLoader.exists(SLAB) else null
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.3
		if slab_ps == null:
			break
		var s: Node3D = slab_ps.instantiate()
		s.position = Vector3(cos(a) * radius * 1.35, -0.05, sin(a) * radius * 1.35)
		s.rotation.y = -a
		s.scale = Vector3(0.9, 0.5, 0.7)
		add_child(s)
	# vòng trụ đá thấp, nghiêng nhẹ ra ngoài (giếng gió cổ) – trụ phía nam thấp hơn để camera nhìn thấy lòng giếng
	for i in 8:
		var a := TAU * float(i) / 8.0
		var ps: PackedScene = load(PILLARS[i % PILLARS.size()])
		if ps == null:
			continue
		var p: Node3D = ps.instantiate()
		var south := sin(a) > 0.3
		p.position = Vector3(cos(a) * radius, 0, sin(a) * radius)
		p.rotation = Vector3(0.0, -a, 0.0)
		p.rotate_object_local(Vector3.FORWARD, 0.18)
		p.scale = Vector3(0.55, 0.45 if south else 0.85, 0.55)
		add_child(p)
		# phù văn gió khắc trên mặt trụ (vạch sáng xanh ngọc, mờ khi giếng còn nghẹt)
		var rune := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.5 if south else 0.9, 0.04)
		rune.mesh = bm
		rune.position = Vector3(cos(a) * (radius - 0.38), (0.35 if south else 0.75), sin(a) * (radius - 0.38))
		rune.rotation.y = -a + PI * 0.5
		rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rune)
		_runes.append(rune)
	_rune_mat = StandardMaterial3D.new()
	_rune_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rune_mat.albedo_color = Color(0.45, 1.0, 0.88)
	for r in _runes:
		r.material_override = _rune_mat
	# mặt giếng: phiến đá rêu đặc (KHÔNG khoét lỗ tối) khắc xoáy phù văn – gió thoát lên qua các khe nứt phát sáng
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "VentStone"
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.82
	cm.bottom_radius = radius * 0.9
	cm.height = 0.3
	cm.radial_segments = 10
	var st_stone := SurfaceTool.new()
	st_stone.create_from(cm, 0)
	var mdt := MeshDataTool.new()
	var stone_mesh := st_stone.commit()
	mdt.create_from_surface(stone_mesh, 0)
	for vi in mdt.get_vertex_count():
		mdt.set_vertex_color(vi, Color(0.42, 0.45, 0.40, 0.88))
	stone_mesh.clear_surfaces()
	mdt.commit_to_surface(stone_mesh)
	floor_mi.mesh = stone_mesh
	var moss := "res://assets/models/jungle/rock/rock_moss_material.tres"
	if ResourceLoader.exists(moss):
		floor_mi.material_override = load(moss)
	else:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.42, 0.46, 0.4)
		floor_mi.material_override = sm
	floor_mi.position.y = 0.12
	add_child(floor_mi)
	# khe nứt hình xoáy trên phiến đá (sáng xanh ngọc khi mạch gió thông)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var crack := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(radius * 0.55, 0.04, 0.07)
		crack.mesh = bm2
		crack.position = Vector3(cos(a) * radius * 0.38, 0.29, sin(a) * radius * 0.38)
		crack.rotation.y = -a - 0.9
		crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crack.material_override = _rune_mat
		add_child(crack)
		_runes.append(crack)
	# vòng phù văn xoáy trên mặt đất (shader vòng gió của Quạt)
	var ring := MeshInstance3D.new()
	ring.name = "RuneRing"
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 3.4, radius * 3.4)
	ring.mesh = pm
	ring.position.y = 0.3
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mat = WIND_VFX.create_ground_ring_material({
		"color_core": Color(0.92, 1.0, 0.98, 1.0), "color_edge": Color(0.35, 0.95, 0.82, 1.0),
		"alpha_strength": 0.75, "emission_boost": 1.5, "rot_speed": 1.6, "ring_radius": 0.82, "ring_width": 0.05,
		"swirl_arms": 6.0, "swirl_twist": 4.5, "inward_scroll": -1.2, "inner_mist": 0.35,
	})
	ring.material_override = _ring_mat
	add_child(ring)


func _flow(params: Dictionary) -> ShaderMaterial:
	var base := {"color_core": Color(0.96, 1.0, 0.99, 1.0), "color_edge": Color(0.42, 0.96, 0.86, 1.0)}
	base.merge(params, true)
	return WIND_VFX.create_wind_flow_material(base)


func _build_column() -> void:
	_column = Node3D.new()
	_column.name = "Updraft"
	_column.position.y = 0.25
	add_child(_column)
	var core := MeshInstance3D.new()
	core.mesh = WIND_VFX.build_vortex_funnel_mesh(column_height, radius * 0.32, radius * 0.75, 1.0, 32, 20, 1.2, 0.05)
	core.material_override = _flow({"alpha_strength": 0.7, "scroll_speed": Vector2(1.6, -2.2), "threshold": 0.3,
		"edge_fade_v": Vector2(0.1, 0.4)})
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_column.add_child(core)
	var shell := MeshInstance3D.new()
	shell.mesh = WIND_VFX.build_vortex_funnel_mesh(column_height * 1.05, radius * 0.55, radius * 1.05, 1.1, 32, 20, 0.9, 0.08)
	shell.material_override = _flow({"alpha_strength": 0.42, "scroll_speed": Vector2(1.1, -1.4), "threshold": 0.38,
		"edge_fade_v": Vector2(0.12, 0.45), "time_offset": 1.3})
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_column.add_child(shell)
	# dải lụa gió xoắn ốc bốc thẳng lên
	_ribbons = Node3D.new()
	_column.add_child(_ribbons)
	for i in 5:
		var ph := TAU * float(i) / 5.0
		var pts := PackedVector3Array()
		var widths := PackedFloat32Array()
		var sides := PackedVector3Array()
		for s in 34:
			var k := float(s) / 33.0
			var r := lerpf(radius * 0.35, radius * 0.95, k) + 0.1 * float(i % 2)
			var ang := ph + k * TAU * 2.1
			var rad := Vector3(cos(ang), 0, sin(ang))
			pts.append(Vector3(rad.x * r, lerpf(0.1, column_height * (0.85 + 0.05 * (i % 3)), k), rad.z * r))
			sides.append(Vector3.UP * 0.85 + rad * 0.5)
			widths.append(lerpf(0.1, 0.24, sin(k * PI)))
		var rb := MeshInstance3D.new()
		rb.mesh = WIND_VFX.build_ribbon_mesh(pts, widths, sides, true)
		rb.material_override = _flow({"alpha_strength": 0.95, "emission_boost": 1.6, "scroll_speed": Vector2(-3.0, 0.2),
			"time_offset": float(i) * 0.7})
		rb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ribbons.add_child(rb)
	# lá bay xoáy lên
	_leaves = _leaf_particles(26, 2.6, Vector3(radius * 0.5, 0.2, radius * 0.5), 5.5, 8.0)
	_column.add_child(_leaves)


func _leaf_particles(amount: int, life: float, box: Vector3, vmin: float, vmax: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.orbit_velocity_min = 0.35
	p.orbit_velocity_max = 0.6
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var q := QuadMesh.new()
	q.size = Vector2(0.32, 0.32)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	if ResourceLoader.exists(LEAF_ATLAS):
		m.albedo_texture = load(LEAF_ATLAS)
		q.size = Vector2(0.42, 0.42)
		m.uv1_scale = Vector3(0.5, 0.5, 1)
	m.albedo_color = Color(1, 1, 1)
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(0.72, 0.9, 0.42))
	g.set_color(1, Color(0.95, 0.78, 0.3))
	p.color_initial_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Bó rễ nhiễm bóp nghẹt miệng giếng (rễ bện RootMesh – cùng shader root_bark có `wither` của RootNetwork)
func _build_clog() -> void:
	_clog = Node3D.new()
	_clog.name = "RootClog"
	add_child(_clog)
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.4
		var b := a + PI + 0.5
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var path: Array[Vector3] = []
		for s in 9:
			var k := float(s) / 8.0
			var dir := Vector3(cos(a), 0, sin(a)).lerp(Vector3(cos(b), 0, sin(b)), k)
			var r := radius * lerpf(1.15, 1.05, k)
			path.append(Vector3(dir.x * r * (1.0 - sin(k * PI) * 0.75), sin(k * PI) * 1.1 + 0.05, dir.z * r * (1.0 - sin(k * PI) * 0.75)))
		RootMesh.braid(st, path, 3, Vector3(0.2, 0.32, 0.2), Vector3(0.12, 0.16, 0.1), 3.0, 0.0, 0.3, 31 + i)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := RootMesh.material()
		mi.material_override = m
		_clog_mats.append(m)
		_clog.add_child(mi)
	# hơi gió rỉ qua kẽ rễ
	_leak = CPUParticles3D.new()
	_leak.amount = 8
	_leak.lifetime = 1.4
	_leak.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_leak.emission_sphere_radius = radius * 0.5
	_leak.direction = Vector3.UP
	_leak.spread = 25.0
	_leak.gravity = Vector3.ZERO
	_leak.initial_velocity_min = 0.8
	_leak.initial_velocity_max = 1.6
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var m2 := StandardMaterial3D.new()
	m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m2.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m2.vertex_color_use_as_albedo = true
	var gt := GradientTexture2D.new()
	var gg := Gradient.new()
	gg.set_color(0, Color(1, 1, 1, 0.8))
	gg.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gg
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	m2.albedo_texture = gt
	q.material = m2
	_leak.mesh = q
	var cr := Gradient.new()
	cr.set_color(0, Color(0.8, 1, 0.95, 0.0))
	cr.add_point(0.3, Color(0.8, 1, 0.95, 0.5))
	cr.set_color(1, Color(0.8, 1, 0.95, 0.0))
	_leak.color_ramp = cr
	_leak.position.y = 0.6
	add_child(_leak)


func _set_state(open_now: bool, instant: bool) -> void:
	is_open = open_now
	_column.visible = open_now
	_leaves.emitting = open_now
	_leak.emitting = not open_now
	_clog.visible = not open_now
	_rune_mat.albedo_color = Color(0.45, 1.0, 0.88) if open_now else Color(0.18, 0.32, 0.3)
	_ring_mat.set_shader_parameter("alpha_strength", 0.75 if open_now else 0.12)
	if instant and open_now:
		_column.scale = Vector3.ONE


# ------------------------------------------------------------------ mở

## Đứt hết củ rễ, rễ héo tới đây: camera lia tới rồi phát hoạt ảnh mở (gọi từ RootNetwork / script map)
func open(with_camera := true) -> void:
	if is_open:
		return
	if with_camera:
		CameraFocus.show(self, global_position + Vector3(0, 1.0, 0), 3.2, _play_open)
	else:
		_play_open()


func _play_open() -> void:
	if is_open:
		return
	# 1) bó rễ khô quắt (cùng shader héo của gân rễ), rung, rồi vỡ tung
	var tw := create_tween()
	for m in _clog_mats:
		tw.parallel().tween_method(func(v: float) -> void: m.set_shader_parameter("wither", v), 0.0, 1.0, 0.7)
	tw.tween_property(_clog, "scale", Vector3(1.08, 0.9, 1.08), 0.12)
	tw.tween_property(_clog, "scale", Vector3(0.4, 0.1, 0.4), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_set_state(true, false)
		_column.scale = Vector3(0.2, 0.05, 0.2)
		Sfx.play_3d(&"fan_tornado", global_position, 2.0, 0.04)
		var tc := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tc.tween_property(_column, "scale", Vector3.ONE, 0.9)
		var tr := create_tween()
		tr.tween_method(func(v: float) -> void: _ring_mat.set_shader_parameter("alpha_strength", v), 1.6, 0.75, 1.2)
		if open_message != "":
			get_tree().call_group("hud", "flash_message", open_message, 3.2)
		opened.emit())


# ------------------------------------------------------------------ bay

func _process(delta: float) -> void:
	_t += delta
	_cd = maxf(0.0, _cd - delta)
	if _column.visible:
		_column.rotation.y += 1.8 * delta
		_ribbons.rotation.y += 3.2 * delta


func can_highlight() -> bool:
	return is_open


func _on_body(b: Node3D) -> void:
	if not is_open or _busy or _cd > 0.0 or not b.is_in_group("player"):
		return
	var land := get_node_or_null(landing) as Node3D
	if land == null:
		return
	_ride(b, land.global_position)


func _ride(b: Node3D, to: Vector3) -> void:
	_busy = true
	if "cinematic_lock" in b:
		b.set("cinematic_lock", true)
	var hp := b.get_node_or_null("Health")
	if hp and hp.has_method("grant_quiet_immunity"):
		hp.call("grant_quiet_immunity", flight_time + 1.0)
	b.set_physics_process(false)
	if b is CharacterBody3D:
		(b as CharacterBody3D).velocity = Vector3.ZERO
	var anim: Node = b.get("animator")
	if anim and anim.has_method("play"):
		anim.call("play", &"jump", 0.1, 1.0, true, true)
	Sfx.play_3d(&"fan_wind_wave", global_position, 0.0, 0.04)
	var trail := _leaf_particles(18, 0.9, Vector3(0.4, 0.4, 0.4), 0.2, 0.6)
	trail.local_coords = false
	b.add_child(trail)
	trail.emitting = true
	var from := b.global_position
	var c1 := from + Vector3(0, flight_peak, 0)
	var c2 := to + Vector3(0, flight_peak * 0.8, 0)
	var vis := b.get_node_or_null("VisualRoot") as Node3D
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		var u := 1.0 - t
		var p := u * u * u * from + 3.0 * u * u * t * c1 + 3.0 * u * t * t * c2 + t * t * t * to
		b.global_position = p
		if vis:
			vis.rotation.y += 0.25, 0.0, 1.0, flight_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if is_instance_valid(trail):
		trail.emitting = false
		get_tree().create_timer(1.0).timeout.connect(trail.queue_free)
	b.global_position = to + Vector3.UP * 0.2
	b.set_physics_process(true)
	if "cinematic_lock" in b:
		b.set("cinematic_lock", false)
	if not _rode_once and first_ride_message != "":
		_rode_once = true
		get_tree().call_group("hud", "flash_message", first_ride_message, 2.4)
	_cd = 1.5
	_busy = false
