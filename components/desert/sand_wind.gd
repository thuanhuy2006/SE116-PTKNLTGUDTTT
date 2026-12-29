class_name SandWind
extends Node

## Gió của cả map Sa mạc (12/2026): một hướng (`wind_deg`, giống trục +Z của dải bão), một NHỊP CHUNG – `gust` 0..1 lên trong mỗi cơn
## rồi lặng hẳn. Cờ, bụi cỏ quanh Foxy, cát là là sát đất và tiếng gió đều theo nhịp đó.
## CÁT BAY quanh màn hình = hạt mịn bị gió cuốn thành luồng (`desert_wind_grain`) + màn bụi rất mỏng che nhẹ (`desert_wind_veil`).
## Cả hai nằm trong cảnh, mạnh yếu theo một số `power` 0..1, chia mức:
##   khu 1 (nhẹ) → khu 2 (vừa) → khu 3 (gió vách) → sát bão → bão NỔI GIẬN (đã thổi Foxy ra: cả bãi mạnh hẳn lên) → trong bão (1,0).
##   Trong bão thêm bụi lấn vào từ rìa (`desert_storm_edge`) – `SandStormZone.edge_want()`. Dưới phố ngầm: không có.
## Quanh Foxy luôn thưa và trong hơn. Đang đánh quái (không phải lúc bão nổi giận) thì dịu bớt.

@export var wind_deg := -24.8
@export var blow_time := Vector2(2.2, 3.0)
@export var calm_time := Vector2(4.0, 6.0)
@export_group("Mức cát bay")
@export_range(0.0, 1.0) var power_khu1 := 0.30
@export_range(0.0, 1.0) var power_khu2 := 0.38
@export_range(0.0, 1.0) var power_khu3 := 0.47
@export_range(0.0, 1.0) var power_khu4 := 0.52
@export_range(0.0, 1.0) var power_near := 0.60
@export_range(0.0, 1.0) var power_angry := 0.82
## Mỗi cơn gió cộng thêm bấy nhiêu
@export_range(0.0, 1.0) var power_gust := 0.16
@export_range(0.0, 1.0) var veil_max := 0.62
@export_group("")

const STORM_EDGE := preload("res://assets/shaders/desert_storm_edge.gdshader")
const GRAIN := preload("res://assets/shaders/desert_wind_grain.gdshader")
const VEIL := preload("res://assets/shaders/desert_wind_veil.gdshader")
const CLOTH := preload("res://assets/shaders/desert_storm_cloth.gdshader")
const DUST := preload("res://assets/textures/desert/dust_smoke.png")
const OverlayGrid := preload("res://components/perf/overlay_grid.gd")
const SWAY_RADIUS := 17.0
const GRAINS := 3000
const GRAINS_MOBILE := 900

var gust := 0.0                      # cơn gió đang mạnh bao nhiêu 0..1
var near := 0.0                      # gần bão bao nhiêu 0..1
var angry := 0.0                     # bão gần đây đang nổi giận 0..1
var power := 0.0                     # cát bay mạnh cỡ nào 0..1
var level := 0.0                     # bụi bão ở mép màn hình 0..1
var _rect: Control
var _mat: ShaderMaterial
var _grain: MultiMeshInstance3D
var _veil: MeshInstance3D
var _dist := 0.0                     # gió đã thổi được bao nhiêu mét
var _clock := 0.0
var _bclock := 0.0                    # đồng hồ lay cỏ
var _bump := 0.0
var _bump_t := 0.0
var _scan := 0.0
var _fighting := false
var _flow := Vector2(-0.4, 0.9)
var _cam_at := Vector3.INF
var _t := 0.0                        # thời gian trong cơn / lúc lặng hiện tại
var _len := 1.5
var _blowing := false
var _flags: Array = []               # [mesh, vật liệu]
var _grass: Array = []               # [multimesh, số thứ tự, transform gốc, mức rạp, vị trí]
var _live: Array = []                # bụi cỏ đang lay (gần Foxy)
var _amb_sand: CPUParticles3D


func _ready() -> void:
	add_to_group("sand_wind")
	var cl := CanvasLayer.new()
	cl.layer = 0                     # trên cảnh 3D, dưới HUD
	add_child(cl)
	_mat = ShaderMaterial.new()
	_mat.shader = STORM_EDGE
	_mat.set_shader_parameter("dust_tex", DUST)
	_rect = OverlayGrid.new()
	_rect.material = _mat
	cl.add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	_build_grains()
	_build_veil()
	_catch.call_deferred()


func _build_grains() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = GRAINS_MOBILE if SettingsManager.is_mobile() else GRAINS
	var rng := RandomNumberGenerator.new()
	rng.seed = 2612
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_grain = MultiMeshInstance3D.new()
	_grain.multimesh = mm
	_grain.material_override = _grain_material()
	_skip(_grain)


func _build_veil() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 90)
	_veil = MeshInstance3D.new()
	_veil.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = VEIL
	m.render_priority = 4
	m.set_shader_parameter("dust_tex", DUST)
	_veil.material_override = m
	_skip(_veil)


func _skip(g: GeometryInstance3D) -> void:
	(g.material_override as ShaderMaterial).set_shader_parameter("wind", wind_dir())
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.custom_aabb = AABB(Vector3(-600, -60, -600), Vector3(1200, 120, 1200))
	g.top_level = true
	for k in ["xray_ignore", "no_highlight", "no_distance_cull"]:
		g.add_to_group(k)
	add_child(g)


static func _grain_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GRAIN
	m.render_priority = 5
	m.set_shader_parameter("dust_tex", DUST)
	return m


static func warm_instanced_materials() -> Array[Material]:
	return [_grain_material()] as Array[Material]


## Một cơn gió bão quét qua: đẩy bụi rìa lên `k` trong `secs` giây
func bump(k: float, secs: float) -> void:
	_bump = k
	_bump_t = secs


func wind_dir() -> Vector3:
	return Vector3(sin(deg_to_rad(wind_deg)), 0.0, cos(deg_to_rad(wind_deg)))


func _process(delta: float) -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f == null:
		return
	var under := f.global_position.x > 230.0
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.3
		_fighting = _in_fight(f)
		_pick_grass(f.global_position, under)
	var storm := 0.0
	var close := 0.0
	var mad := 0.0
	if not under:
		for z: SandStormZone in get_tree().get_nodes_in_group("sand_storm"):
			storm = maxf(storm, z.edge_want(f))
			close = maxf(close, z.nearness(f))
			mad = maxf(mad, z.anger(f))
	near = lerpf(near, close, 1.0 - exp(-2.0 * delta))
	angry = lerpf(angry, mad, 1.0 - exp(-(3.0 if mad > angry else 0.8) * delta))
	if _bump_t > 0.0:
		_bump_t -= delta
		storm = maxf(storm, _bump)
	_rhythm(delta, under)
	level = lerpf(level, storm, 1.0 - exp(-(5.0 if storm > level else 2.5) * delta))
	_clock += delta * (0.7 + 0.5 * level)
	_bclock += delta * (0.75 + 0.55 * gust + 0.6 * near)
	_track_camera(f)
	_draw_edge()
	_blow_sand(f, delta, under)
	_sway()
	if _amb_sand:
		_amb_sand.speed_scale = 0.6 + 0.9 * gust + 0.4 * near + 0.8 * angry


## Nhịp gió: lặng → nổi lên 0,6 s → thổi → lắng 0,9 s
func _rhythm(delta: float, under: bool) -> void:
	_t += delta
	if _t >= _len:
		_t = 0.0
		_blowing = not _blowing
		var span := blow_time if _blowing else calm_time
		_len = randf_range(span.x, span.y) * (lerpf(1.0, 1.35, near) if _blowing else lerpf(1.0, 0.3, near))
		if _blowing and not under and level < 0.2:
			Sfx.play(&"fan_wind_wave", lerpf(-17.0, -13.0, near) - (4.0 if _fighting else 0.0), 0.08, 0.5)
	gust = smoothstep(0.0, 0.6, _t) * (1.0 - smoothstep(_len - 0.9, _len, _t)) if _blowing else 0.0
	gust = maxf(gust, smoothstep(0.1, 0.5, level))
	gust = maxf(gust, 0.55 * angry)              # bão nổi giận: gió không lặng hẳn


func _track_camera(f: Foxy3D) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var o := f.global_position
	var c := cam.unproject_position(o)
	var h := maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var ex := (cam.unproject_position(o + Vector3.RIGHT) - c) / h
	var ez := (cam.unproject_position(o + Vector3.BACK) - c) / h
	_cam_at = cam.global_position
	var w := wind_dir()
	var to := ex * w.x + ez * w.z
	if to.length() > 0.0001:
		_flow = to.normalized()


func _draw_edge() -> void:
	_rect.visible = level > 0.01
	if _rect.visible:
		for k: Array in [["amount", level], ["clock", _clock], ["flow", _flow], ["aspect", _rect.size.x / maxf(_rect.size.y, 1.0)]]:
			_mat.set_shader_parameter(k[0], k[1])


# ------------------------------------------------------------------ cát bay
## Mức cát bay ở chỗ Foxy đang đứng (chưa tính bão nổi giận / đang ở trong bão)
func base_power(at: Vector3) -> float:
	if at.x > 230.0:
		return 0.0
	var k := power_khu1
	if at.z < 124.0 and at.x < 170.0:
		k = power_khu4
	elif at.x > 92.0:
		k = power_khu2 if at.z > 141.0 else power_khu3
	return maxf(k, lerpf(k, power_near, near))


func _blow_sand(f: Foxy3D, delta: float, under: bool) -> void:
	var want := 0.0
	if not under:
		want = base_power(f.global_position) + power_gust * gust * (1.0 - level)
		if _fighting:
			want *= 0.7
		want = maxf(want, (power_angry + power_gust * 0.6 * gust * (1.0 - level)) * angry)
		want = clampf(maxf(want, smoothstep(0.05, 0.6, level)), 0.0, 1.0)
	power = lerpf(power, want, 1.0 - exp(-(3.0 if want > power else 1.4) * delta))
	_dist += lerpf(5.5, 21.0, power) * delta
	var on := power > 0.02
	_grain.visible = on
	_veil.visible = on
	if not on:
		return
	var g := _grain.material_override as ShaderMaterial
	g.set_shader_parameter("foxy", f.global_position)
	g.set_shader_parameter("dist", _dist)
	g.set_shader_parameter("power", power)
	_veil.global_position = f.global_position + Vector3(0, 2.4, 0)
	var v := _veil.material_override as ShaderMaterial
	v.set_shader_parameter("dist", _dist)
	v.set_shader_parameter("amount", veil_max * pow(power, 0.85) * (1.0 - 0.75 * smoothstep(0.1, 0.6, level)) * (0.55 if _fighting else 1.0))      # trong bão đã có bụi rìa; đang đánh thì phải thấy rõ quái
	v.set_shader_parameter("clear_mid", 0.18 if _fighting else 0.34)


# ------------------------------------------------------------------ cờ, bụi cỏ
## Gom cờ và bụi cỏ ngoài bão (trong / sát bão do `SandStormZone` lo)
func _catch() -> void:
	var lv := owner
	if lv == null:
		return
	var zones := get_tree().get_nodes_in_group("sand_storm")
	var out := func(p: Vector3, m: float) -> bool:
		return p.x < 230.0 and zones.all(func(z: SandStormZone) -> bool: return z.depth_in(p) < -m)
	for mi: MeshInstance3D in lv.find_children("*banner*", "MeshInstance3D", true, false):
		if mi.mesh == null or not out.call(mi.global_position, 5.0):
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if src and src.resource_name.contains("cloth"):
				var m := ShaderMaterial.new()
				m.shader = CLOTH
				m.set_shader_parameter("color", SandStormZone.CLOTH_COLOR)
				m.set_shader_parameter("wind", (mi.global_basis.inverse() * wind_dir() * Vector3(1, 0, 1)).normalized())
				m.set_shader_parameter("lift", 0.12)
				m.set_shader_parameter("flap", 0.25)
				mi.set_surface_override_material(i, m)
				_flags.append([mi, m])
	if not SettingsManager.is_mobile():
		for g: MultiMeshInstance3D in lv.find_children("*", "MultiMeshInstance3D", true, false):
			for k: String in SandStormZone.BEND:
				if g.multimesh and String(g.name).begins_with(k):
					for i in g.multimesh.instance_count:
						var xf := g.multimesh.get_instance_transform(i)
						var p := g.global_transform * xf.origin
						if out.call(p, 6.0):
							_grass.append([g.multimesh, i, xf, SandStormZone.BEND[k], p])
	var amb := get_node_or_null("../DesertAmbience")
	if amb:
		_amb_sand = amb.get("_wind_sand")


func _pick_grass(at: Vector3, under: bool) -> void:
	var now := []
	if not under:
		for e: Array in _grass:
			if (e[4] as Vector3).distance_squared_to(at) < SWAY_RADIUS * SWAY_RADIUS:
				now.append(e)
	for e: Array in _live:
		if not now.has(e):
			(e[0] as MultiMesh).set_instance_transform(e[1], e[2])
	_live = now


func _sway() -> void:
	for e: Array in _flags:
		if (e[0] as MeshInstance3D).global_position.distance_squared_to(_cam_at) < 1600.0:
			var m: ShaderMaterial = e[1]
			m.set_shader_parameter("lift", 0.12 + 0.62 * maxf(gust, angry * 0.8) + 0.12 * near)
			m.set_shader_parameter("flap", 0.25 + 0.6 * maxf(gust, angry))
	var axis := Vector3.UP.cross(wind_dir())
	for e: Array in _live:
		var p: Vector3 = e[4]
		# cơn gió lướt qua bãi: bụi đầu gió rạp trước
		var ph := p.x * 1.7 + p.z * 0.9
		var a: float = e[3] * (0.03 * sin(_bclock * 1.7 + ph) + gust * (0.24 + 0.09 * sin(_bclock * 4.6 + ph) + 0.05 * sin(_bclock * 10.3 + ph * 2.3)))
		var xf: Transform3D = e[2]
		(e[0] as MultiMesh).set_instance_transform(e[1], Transform3D(Basis(axis, a) * xf.basis, xf.origin))


func _in_fight(f: Foxy3D) -> bool:
	for n in get_tree().get_nodes_in_group("forest_enemy"):
		var e := n as ForestEnemy
		if e and e.active and e.state >= ForestEnemy.State.CHASE and e.state <= ForestEnemy.State.STUN \
				and e.global_position.distance_squared_to(f.global_position) < 256.0:
			return true
	return false
