class_name DesertAmbience
extends Node3D

## Hệ thống hiệu ứng khí quyển Sa Mạc V3 bám theo người chơi (Dịu mắt & Tối ưu combat):
## 1) LowWindSand (CPUParticles3D): Gió cát bay là là sát mặt đất (<= 0.8m, dưới đầu gối Foxy) với độ trong suốt nhẹ.
## 2) SunDustMotes (CPUParticles3D): Đốm bụi nắng vàng lấp lánh; tự chuyển sang đốm tinh linh xanh ngọc khi vào vùng Đêm.
## 3) HeatShimmerWisps (CPUParticles3D): Vệt gợn nhiệt mỏng ở rìa xa; tự giảm hẳn khi đứng gần Hồ/Ốc Đảo hoặc Ban đêm.
## 4) RollingTumbleweeds (Node3D): 4 bụi cỏ lăn (Visual-only, không va chạm cứng) lăn chậm theo gió trên đồi cát mở,
##    bám độ cao địa hình ForestTerrain và tự né / mờ dần khi lại gần Foxy (<= 2.8m) hoặc gặp mặt nước.

const TUMBLEWEED_SCENE := preload("res://entities/objects/desert/tumbleweed.tscn")

@export var area := Vector3(32.0, 6.0, 26.0)
@export var wind_sand_count := 48
@export var dust_mote_count := 56
@export var heat_wisp_count := 22
@export var tumbleweed_count := 4
## Hình cỏ lăn riêng của màn (gốc ở tâm quả cầu); để trống = tumbleweed.tscn
@export var tumbleweed_mesh: Mesh
@export var wind_dir := Vector3(0.88, 0.0, 0.47)

var _wind_sand: CPUParticles3D
var _dust_motes: CPUParticles3D
var _heat_wisps: CPUParticles3D
var _tumbleweed_root: Node3D
var _tumbleweeds: Array[Node3D] = []
var _tw_velocities: Array[Vector3] = []
var _tw_phases: Array[float] = []
var _player: Node3D
var _terrain: Node3D
var _is_night: bool = false
var _oasis_blend: float = 0.0
var _last_oasis_blend: float = -1.0
var _rng := RandomNumberGenerator.new()
static var _radial_tex_cache: Dictionary = {}


func _ready() -> void:
	_rng.seed = 20261122
	wind_dir = wind_dir.normalized()

	_wind_sand = _make_low_wind_sand()
	_dust_motes = _make_sun_dust_motes()
	_heat_wisps = _make_heat_shimmer_wisps()
	add_child(_wind_sand)
	add_child(_dust_motes)
	add_child(_heat_wisps)

	_tumbleweed_root = Node3D.new()
	_tumbleweed_root.name = "RollingTumbleweeds"
	add_child(_tumbleweed_root)
	_spawn_tumbleweeds()

	if Engine.has_singleton("DayNight") or has_node("/root/DayNight"):
		var dn := get_node_or_null("/root/DayNight")
		if dn:
			if not dn.time_changed.is_connected(_on_time_changed):
				dn.time_changed.connect(_on_time_changed)
			_on_time_changed(bool(dn.get("is_night")))


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	if _terrain == null or not is_instance_valid(_terrain):
		var cs := get_tree().current_scene
		if cs != null:
			_terrain = cs.get_node_or_null("Terrain") as Node3D

	var p := _player.global_position
	# Giữ gió cát luôn sát đất (y + 0.38m, biên độ hộp 0.35m -> <= 0.75m dưới đầu gối Foxy)
	_wind_sand.global_position = p + Vector3(0.0, 0.38, -0.5)
	_dust_motes.global_position = p + Vector3(0.0, 1.55, -0.8)
	_heat_wisps.global_position = p + Vector3(0.0, 0.55, -2.5)

	# Giảm gió cát & tắt gợn nhiệt khi đứng gần Hồ Ốc Đảo / Ao Làng / Hồ Núi
	var near_oasis := _is_near_oasis_or_lake(p)
	var target_oasis := 1.0 if near_oasis else 0.0
	_oasis_blend = move_toward(_oasis_blend, target_oasis, delta * 1.5)
	if not is_equal_approx(_oasis_blend, _last_oasis_blend):
		_last_oasis_blend = _oasis_blend
		_update_atmosphere_modulation()
	_update_tumbleweeds(delta, p)


func _is_near_oasis_or_lake(p: Vector3) -> bool:
	var p2 := Vector2(p.x, p.z)
	# Hồ Ốc Đảo (26, 47, r~26), Ao Làng (-94, 38.5, r~13), Hồ Núi (-26, -64, r~14)
	if p2.distance_to(Vector2(26.0, 47.0)) < 26.0:
		return true
	if p2.distance_to(Vector2(-94.0, 38.5)) < 13.5:
		return true
	if p2.distance_to(Vector2(-26.0, -64.0)) < 14.0:
		return true
	return false


func _on_time_changed(night: bool) -> void:
	_is_night = night
	if _wind_sand != null:
		_wind_sand.speed_scale = 0.65 if night else 1.0
	if _dust_motes != null and _dust_motes.mesh != null:
		var m := _dust_motes.mesh.surface_get_material(0) as StandardMaterial3D
		if m != null:
			m.albedo_color = Color(0.55, 0.95, 0.88, 0.72) if night else Color(1.0, 0.90, 0.64, 0.58)
			m.emission = Color(0.35, 0.92, 0.82) if night else Color(0.98, 0.82, 0.45)
			m.emission_energy_multiplier = 1.85 if night else 0.95
	_update_atmosphere_modulation()


func _update_atmosphere_modulation() -> void:
	if _wind_sand != null and _wind_sand.mesh != null:
		var sm := _wind_sand.mesh.surface_get_material(0) as StandardMaterial3D
		if sm != null:
			var base_a := 0.16 if _is_night else 0.24
			sm.albedo_color.a = lerpf(base_a, 0.08, _oasis_blend)
	if _heat_wisps != null:
		_heat_wisps.emitting = (not _is_night) and (_oasis_blend < 0.65)
		if _heat_wisps.mesh != null:
			var hm := _heat_wisps.mesh.surface_get_material(0) as StandardMaterial3D
			if hm != null:
				hm.albedo_color.a = 0.11 * (1.0 - _oasis_blend) * (0.0 if _is_night else 1.0)


func _make_soft_radial_texture(size_px: int, inner_alpha: float = 1.0, aspect_x: float = 1.0) -> ImageTexture:
	var key := "%d|%.3f|%.3f" % [size_px, inner_alpha, aspect_x]
	if _radial_tex_cache.has(key):
		return _radial_tex_cache[key]
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half := float(size_px - 1) * 0.5
	for y in range(size_px):
		var ny := (float(y) - half) / maxf(half, 1.0)
		for x in range(size_px):
			var nx := ((float(x) - half) / maxf(half, 1.0)) / maxf(aspect_x, 0.1)
			var r := sqrt(nx * nx + ny * ny)
			var a := clampf(1.0 - smoothstep(0.0, 1.0, r), 0.0, 1.0)
			a = a * a * inner_alpha
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var tex := ImageTexture.create_from_image(img)
	_radial_tex_cache[key] = tex
	return tex


func _make_low_wind_sand() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "LowWindSand"
	p.amount = wind_sand_count
	p.lifetime = 3.2
	p.preprocess = 2.5
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	# Chỉ phát hạt trong dải mỏng cao 0.35m sát mặt đất (không vượt quá đầu gối Foxy)
	p.emission_box_extents = Vector3(area.x * 0.5, 0.32, area.z * 0.5)
	p.direction = Vector3(wind_dir.x, -0.02, wind_dir.z).normalized()
	p.spread = 14.0
	p.gravity = Vector3(0.0, -0.05, 0.0)
	p.initial_velocity_min = 3.2
	p.initial_velocity_max = 5.4
	p.scale_amount_min = 0.85
	p.scale_amount_max = 1.45

	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 0.94, 0.82, 0.85),
		Color(0.96, 0.86, 0.68, 0.85),
		Color(0.92, 0.80, 0.60, 0.0),
	])
	p.color_ramp = g

	var q := QuadMesh.new()
	q.size = Vector2(1.45, 0.28)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_soft_radial_texture(32, 0.9, 1.8)
	m.albedo_color = Color(0.95, 0.83, 0.60, 0.24)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _make_sun_dust_motes() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "SunDustMotes"
	p.amount = dust_mote_count
	p.lifetime = 5.5
	p.preprocess = 4.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(area.x * 0.45, 1.35, area.z * 0.45)
	p.direction = Vector3(wind_dir.x * 0.5, 0.25, wind_dir.z * 0.5)
	p.spread = 140.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.45
	p.tangential_accel_min = -0.12
	p.tangential_accel_max = 0.12
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.15

	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	p.color_ramp = g

	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_soft_radial_texture(24, 1.0, 1.0)
	m.albedo_color = Color(1.0, 0.90, 0.64, 0.58)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = Color(0.98, 0.82, 0.45)
	m.emission_energy_multiplier = 0.95
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _make_heat_shimmer_wisps() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "HeatShimmerWisps"
	p.amount = heat_wisp_count
	p.lifetime = 3.8
	p.preprocess = 2.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(area.x * 0.48, 0.28, area.z * 0.42)
	p.direction = Vector3(0.15, 1.0, 0.08).normalized()
	p.spread = 22.0
	p.gravity = Vector3(0.0, 0.08, 0.0)
	p.initial_velocity_min = 0.18
	p.initial_velocity_max = 0.38
	p.scale_amount_min = 0.9
	p.scale_amount_max = 1.5

	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 0.96, 0.86, 0.0),
		Color(1.0, 0.94, 0.80, 0.65),
		Color(1.0, 0.90, 0.72, 0.55),
		Color(1.0, 0.88, 0.68, 0.0),
	])
	p.color_ramp = g

	var q := QuadMesh.new()
	q.size = Vector2(1.8, 0.42)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_soft_radial_texture(32, 0.65, 1.6)
	m.albedo_color = Color(1.0, 0.93, 0.76, 0.11)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _spawn_tumbleweeds() -> void:
	# Tách riêng phần Visual của tumbleweed.tscn (bỏ StaticBody3D/CollisionShape3D để không bao giờ cản đường Foxy/quái)
	var proto := TUMBLEWEED_SCENE.instantiate()
	var proto_vis := proto.get_node_or_null("Visual") as MeshInstance3D
	var tw_mesh: Mesh = proto_vis.mesh if proto_vis != null else null
	var tw_mat: Material = proto_vis.material_override if proto_vis != null else null
	proto.free()
	if tumbleweed_mesh != null:
		tw_mesh = tumbleweed_mesh
		tw_mat = null
	if tw_mesh == null:
		return

	for i in range(tumbleweed_count):
		var holder := Node3D.new()
		holder.name = "RollingTumbleweed_%d" % i
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = tw_mesh
		if tw_mat != null:
			mi.material_override = tw_mat
		mi.scale = Vector3.ONE * _rng.randf_range(0.55, 0.78)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
		_tumbleweed_root.add_child(holder)

		var off := Vector3(_rng.randf_range(-14.0, 14.0), 0.35, _rng.randf_range(-11.0, 11.0))
		holder.position = off
		_tumbleweeds.append(holder)
		var spd := _rng.randf_range(1.65, 2.45)
		var dir := (wind_dir + Vector3(_rng.randf_range(-0.22, 0.22), 0.0, _rng.randf_range(-0.22, 0.22))).normalized()
		_tw_velocities.append(dir * spd)
		_tw_phases.append(_rng.randf() * TAU)


func _update_tumbleweeds(delta: float, player_pos: Vector3) -> void:
	var half_x := area.x * 0.55
	var half_z := area.z * 0.55
	for i in range(_tumbleweeds.size()):
		var tw := _tumbleweeds[i]
		if not is_instance_valid(tw):
			continue
		_tw_phases[i] += delta * 3.6
		var vel := _tw_velocities[i]
		var gp := tw.global_position + vel * delta

		# Tự động né mềm khi đến gần người chơi (<= 3.0m) để không vướng tầm mắt lúc đánh quái
		var to_tw := Vector2(gp.x - player_pos.x, gp.z - player_pos.z)
		var dist_p := to_tw.length()
		if dist_p < 3.0 and dist_p > 0.05:
			var push_out := to_tw.normalized() * (3.0 - dist_p) * delta * 3.5
			gp.x += push_out.x
			gp.z += push_out.y

		# Hồi vòng lại phía đầu gió khi trôi ra khỏi khung màn hình quanh người chơi hoặc rơi vào vùng ốc đảo
		if absf(gp.x - player_pos.x) > half_x or absf(gp.z - player_pos.z) > half_z:
			gp.x = player_pos.x - wind_dir.x * (half_x * 0.85) + _rng.randf_range(-8.0, 8.0)
			gp.z = player_pos.z - wind_dir.z * (half_z * 0.85) + _rng.randf_range(-7.0, 7.0)

		var ground_y := player_pos.y
		if _terrain != null:
			var tdata: Resource = _terrain.get("data") as Resource
			if tdata != null and tdata.has_method("height_at"):
				ground_y = float(tdata.call("height_at", gp.x, gp.z))

		# Nếu gặp vùng vực sâu hoặc mặt nước thấp ở Ốc Đảo/Ao Làng thì ẩn tạm bụi cỏ lăn đó
		var in_oasis := _is_near_oasis_or_lake(gp)
		tw.visible = (ground_y > -1.0) and (not in_oasis)
		var bounce := absf(sin(_tw_phases[i])) * 0.24
		gp.y = ground_y + 0.34 + bounce
		tw.global_position = gp

		var mesh_node := tw.get_node_or_null("Mesh") as Node3D
		if mesh_node != null:
			mesh_node.rotation.z -= vel.length() * delta * 2.2
			mesh_node.rotation.x += vel.length() * delta * 0.85
