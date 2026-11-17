class_name WeaponSlashTrail
extends MeshInstance3D

## Hiệu ứng vệt/khối khí theo vũ khí trong không gian thế giới:
## - Kiếm (`Sword`) và Quạt (`Fan`): vệt dải sáng thanh thoát (`style = &"ribbon"`).
## - Búa (`Hammer`): khối khí 3D đặc quánh xoáy quanh đầu búa (`style = &"volume"`).
## - Súng (`Gun`): không phát vệt.

const HAMMER_AIR_MASS_SHADER := preload("res://assets/shaders/hammer_air_mass.gdshader")
const VOLUME_SIDES: int = 10

@export var subdivisions: int = 4
@export var min_segment_distance: float = 0.025
@export var max_jump_distance: float = 3.5

## Cấu hình theo từng vũ khí (tọa độ gốc & mũi theo hệ cục bộ của WeaponHolder)
@export var weapon_configs: Dictionary = {
	&"Sword": {
		"style": &"ribbon",
		"base": Vector3(0.0, 0.45, 0.0),
		"tip": Vector3(0.0, 2.20, 0.0),
		"color": Color(0.32, 0.88, 1.0),
		"core": Color(0.90, 0.99, 1.0),
		"lifetime": 0.20,
	},
	&"Fan": {
		"style": &"ribbon",
		"base": Vector3(0.0, 0.65, 0.0),
		"tip": Vector3(0.0, 1.98, 0.0),
		"color": Color(0.42, 1.0, 0.82),
		"core": Color(0.92, 1.0, 0.98),
		"lifetime": 0.25,
	},
	&"Hammer": {
		"style": &"volume",
		"base": Vector3(0.0, 1.65, 0.0),
		"tip": Vector3(0.0, 3.22, 0.0),
		"color": Color(1.0, 0.42, 0.06),
		"core": Color(1.0, 0.68, 0.16),
		"radius_radial": 0.64,
		"radius_perp": 0.50,
		"lifetime": 0.30,
	},
}

var weapon_holder: Node3D = null
var total_samples_recorded: int = 0
var active_style: StringName = &"ribbon"

var _mesh := ImmediateMesh.new()
var _mat := StandardMaterial3D.new()
var _volume_mat: ShaderMaterial = null
var _emitting: bool = false
var _active_weapon: StringName = &""
var _override_active: bool = false
var _override_color: Color = Color.WHITE
var _override_core: Color = Color.WHITE
var _override_volume_scale: float = 1.0
## Mỗi phần tử là một stroke Array[Dictionary]
var _strokes: Array[Array] = []


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	process_priority = 10
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.albedo_color = Color(1.35, 1.35, 1.35, 1.0)
	_mat.no_depth_test = false

	_volume_mat = ShaderMaterial.new()
	_volume_mat.shader = HAMMER_AIR_MASS_SHADER

	mesh = _mesh
	material_override = null


func set_emitting_weapon(weapon_name: StringName, active: bool, new_stroke: bool = false) -> void:
	if not weapon_configs.has(weapon_name):
		_emitting = false
		_active_weapon = &""
		return
	var weapon_changed := weapon_name != _active_weapon
	_active_weapon = weapon_name
	active_style = weapon_configs[weapon_name].get("style", &"ribbon")
	if new_stroke or weapon_changed or (active and not _emitting):
		_start_new_stroke()
	_emitting = active


func set_color_override(active: bool, color: Color = Color.WHITE, core: Color = Color.WHITE, volume_scale: float = 1.0) -> void:
	_override_active = active
	_override_color = color
	_override_core = core
	_override_volume_scale = maxf(volume_scale, 0.5)


func clear_trail() -> void:
	_emitting = false
	_strokes.clear()
	_mesh.clear_surfaces()


func is_emitting() -> bool:
	return _emitting


func get_active_point_count() -> int:
	var n := 0
	for s in _strokes:
		n += s.size()
	return n


func _start_new_stroke() -> void:
	if _strokes.is_empty() or not _strokes[-1].is_empty():
		_strokes.append([])


func _process(delta: float) -> void:
	if top_level and global_transform != Transform3D.IDENTITY:
		global_transform = Transform3D.IDENTITY

	# 1. Cập nhật tuổi các điểm và loại bỏ điểm hết hạn
	var i := 0
	while i < _strokes.size():
		var stroke: Array = _strokes[i]
		var j := 0
		while j < stroke.size():
			stroke[j].age += delta
			if stroke[j].age >= stroke[j].lifetime:
				stroke.remove_at(j)
			else:
				j += 1
		var is_current_tail := (i == _strokes.size() - 1) and _emitting
		if stroke.is_empty() and not is_current_tail:
			_strokes.remove_at(i)
		else:
			i += 1

	# 2. Lấy mẫu vị trí mới theo vũ khí đang vung (chỉ Kiếm / Quạt / Búa)
	if _emitting and weapon_holder != null and is_instance_valid(weapon_holder) and weapon_configs.has(_active_weapon):
		_sample_current_point()

	# 3. Dựng lại lưới dải sáng hoặc khối khí
	_rebuild_mesh()


func _sample_current_point() -> void:
	var cfg: Dictionary = weapon_configs[_active_weapon]
	var xf := weapon_holder.global_transform
	var base_w: Vector3 = xf * (cfg.base as Vector3)
	var tip_w: Vector3 = xf * (cfg.tip as Vector3)

	if _strokes.is_empty():
		_strokes.append([])
	var stroke: Array = _strokes[-1]
	if not stroke.is_empty():
		var prev: Dictionary = stroke[-1]
		var tip_dist: float = (prev.tip as Vector3).distance_to(tip_w)
		var base_dist: float = (prev.base as Vector3).distance_to(base_w)
		if tip_dist > max_jump_distance:
			stroke = []
			_strokes.append(stroke)
		elif tip_dist < min_segment_distance and base_dist < min_segment_distance:
			return

	var col: Color = _override_color if _override_active else (cfg.color as Color)
	var core_col: Color = _override_core if _override_active else (cfg.core as Color)
	var vol_scale: float = _override_volume_scale if _override_active else 1.0

	stroke.append({
		"style": cfg.get("style", &"ribbon"),
		"base": base_w,
		"tip": tip_w,
		"age": 0.0,
		"lifetime": float(cfg.lifetime),
		"color": col,
		"core": core_col,
		"radius_radial": float(cfg.get("radius_radial", 0.56)),
		"radius_perp": float(cfg.get("radius_perp", 0.42)),
		"volume_scale": vol_scale,
	})
	total_samples_recorded += 1


func _rebuild_mesh() -> void:
	_mesh.clear_surfaces()
	for stroke in _strokes:
		if stroke.is_empty():
			continue
		var style: StringName = stroke[0].get("style", &"ribbon")
		if style == &"volume":
			_rebuild_volume_stroke(stroke)
		else:
			_rebuild_ribbon_stroke(stroke)


func _rebuild_ribbon_stroke(stroke: Array) -> void:
	if stroke.size() < 2:
		return
	var smooth := _subdivide_stroke(stroke)
	if smooth.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat)
	var last_idx := smooth.size() - 1
	for k in smooth.size():
		var pt: Dictionary = smooth[k]
		var u := float(k) / float(last_idx)
		var life: float = clampf(1.0 - float(pt.age) / maxf(float(pt.lifetime), 0.01), 0.0, 1.0)
		var fade := life * life * smoothstep(0.0, 0.14, u)
		var base_col: Color = pt.color
		var core_col: Color = pt.core
		var tip_col := base_col.lerp(core_col, 0.45 * life)
		tip_col.a = clampf(0.92 * fade, 0.0, 1.0)
		var inner_col := base_col
		inner_col.a = clampf(0.24 * fade, 0.0, 1.0)

		var b: Vector3 = pt.base
		var t: Vector3 = pt.tip
		# Thu hẹp nhẹ phần đuôi để vệt sáng vát nhọn kiểu slash
		var inner_pos := t.lerp(b, lerpf(0.28, 1.0, fade))

		_mesh.surface_set_color(tip_col)
		_mesh.surface_set_uv(Vector2(u, 0.0))
		_mesh.surface_add_vertex(t)

		_mesh.surface_set_color(inner_col)
		_mesh.surface_set_uv(Vector2(u, 1.0))
		_mesh.surface_add_vertex(inner_pos)
	_mesh.surface_end()


## Dựng khối khí 3D đặc quánh cuốn theo đầu búa (gồm thân ống phồng + mũi vòm tròn đầu búa)
func _rebuild_volume_stroke(stroke: Array) -> void:
	var smooth := _subdivide_stroke(stroke)
	if smooth.size() < 2:
		# Ngay ở frame đầu vung búa, tạo một khối cầu khí nén gọn quanh đầu búa
		var pt0: Dictionary = stroke[0]
		var life0: float = clampf(1.0 - float(pt0.age) / maxf(float(pt0.lifetime), 0.01), 0.0, 1.0)
		if life0 <= 0.02:
			return
		var c0: Vector3 = (pt0.base as Vector3).lerp(pt0.tip as Vector3, 0.54)
		var rad_dir0: Vector3 = ((pt0.tip as Vector3) - (pt0.base as Vector3)).normalized()
		if rad_dir0.length_squared() < 0.001:
			rad_dir0 = Vector3.UP
		var tang0: Vector3 = rad_dir0.cross(Vector3.UP)
		if tang0.length_squared() < 0.001:
			tang0 = rad_dir0.cross(Vector3.RIGHT)
		tang0 = tang0.normalized()
		var r0: float = float(pt0.get("radius_perp", 0.44)) * float(pt0.get("volume_scale", 1.0)) * life0
		var col0: Color = pt0.color
		col0.a = clampf(0.88 * life0, 0.0, 1.0)
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _volume_mat)
		_emit_air_puff(c0, tang0, rad_dir0, r0, col0)
		_mesh.surface_end()
		return

	var count := smooth.size()
	var centers: Array[Vector3] = []
	var tangents: Array[Vector3] = []
	var rad_axes: Array[Vector3] = []
	var perp_axes: Array[Vector3] = []
	var ring_verts: Array[Array] = []
	var ring_norms: Array[Array] = []
	var ring_cols: Array[Color] = []
	var ring_us: Array[float] = []

	for k in count:
		var pt: Dictionary = smooth[k]
		var c: Vector3 = (pt.base as Vector3).lerp(pt.tip as Vector3, 0.54)
		centers.append(c)

	var prev_tang := Vector3.FORWARD
	var prev_rad := Vector3.UP
	var last_idx := count - 1

	for k in count:
		var pt: Dictionary = smooth[k]
		var c_prev: Vector3 = centers[maxi(k - 1, 0)]
		var c_next: Vector3 = centers[mini(k + 1, last_idx)]
		var tang := c_next - c_prev
		if tang.length_squared() < 0.00001:
			tang = prev_tang
		else:
			tang = tang.normalized()
		prev_tang = tang

		var handle_dir: Vector3 = ((pt.tip as Vector3) - (pt.base as Vector3)).normalized()
		if handle_dir.length_squared() < 0.001:
			handle_dir = Vector3.UP
		var perp := tang.cross(handle_dir)
		if perp.length_squared() < 0.0001:
			perp = tang.cross(Vector3.UP if absf(tang.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT)
		perp = perp.normalized()
		var rad_ax := perp.cross(tang).normalized()
		if k > 0 and rad_ax.dot(prev_rad) < 0.0:
			rad_ax = -rad_ax
			perp = -perp
		prev_rad = rad_ax

		tangents.append(tang)
		rad_axes.append(rad_ax)
		perp_axes.append(perp)

		var u := float(k) / float(last_idx)
		var life: float = clampf(1.0 - float(pt.age) / maxf(float(pt.lifetime), 0.01), 0.0, 1.0)
		var life_sq := life * life
		# Dáng phồng dày ở khối khí quanh đầu búa, thon tròn về đuôi & đầu mũi
		var bulge := smoothstep(0.0, 0.24, u) * sin(clampf(0.24 + u * 0.76, 0.0, 1.0) * PI * 0.78)
		var vol_scale: float = float(pt.get("volume_scale", 1.0))
		var r_rad: float = float(pt.get("radius_radial", 0.58)) * vol_scale * (0.28 + 0.85 * bulge) * (0.35 + 0.65 * life_sq)
		var r_perp: float = float(pt.get("radius_perp", 0.44)) * vol_scale * (0.30 + 0.82 * bulge) * (0.35 + 0.65 * life_sq)

		var col: Color = pt.color
		col.a = clampf(0.92 * life_sq * smoothstep(0.0, 0.14, u), 0.0, 0.95)
		ring_cols.append(col)
		ring_us.append(u)

		var verts: Array[Vector3] = []
		var norms: Array[Vector3] = []
		for s in VOLUME_SIDES:
			var ang := TAU * float(s) / float(VOLUME_SIDES)
			var ca := cos(ang)
			var sa := sin(ang)
			var offset := rad_ax * (ca * r_rad) + perp * (sa * r_perp)
			var nrm := (rad_ax * (ca / maxf(r_rad, 0.02)) + perp * (sa / maxf(r_perp, 0.02))).normalized()
			verts.append(centers[k] + offset)
			norms.append(nrm)
		ring_verts.append(verts)
		ring_norms.append(norms)

	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _volume_mat)

	# 1. Thân khối khí 3D khép kín chạy theo quỹ đạo búa
	for k in count - 1:
		var v0: Array = ring_verts[k]
		var v1: Array = ring_verts[k + 1]
		var n0: Array = ring_norms[k]
		var n1: Array = ring_norms[k + 1]
		var col0: Color = ring_cols[k]
		var col1: Color = ring_cols[k + 1]
		var u0: float = ring_us[k]
		var u1: float = ring_us[k + 1]

		for s in VOLUME_SIDES:
			var sn := (s + 1) % VOLUME_SIDES
			var vs0 := float(s) / float(VOLUME_SIDES)
			var vs1 := float(s + 1) / float(VOLUME_SIDES)

			_add_vol_vert(v0[s], n0[s], Vector2(u0, vs0), col0)
			_add_vol_vert(v1[s], n1[s], Vector2(u1, vs0), col1)
			_add_vol_vert(v1[sn], n1[sn], Vector2(u1, vs1), col1)

			_add_vol_vert(v0[s], n0[s], Vector2(u0, vs0), col0)
			_add_vol_vert(v1[sn], n1[sn], Vector2(u1, vs1), col1)
			_add_vol_vert(v0[sn], n0[sn], Vector2(u0, vs1), col0)

	# 2. Mũi vòm tròn đầu búa (3 vòng bo tròn mượt để không lộ đường gấp đa giác)
	var head_pt: Dictionary = smooth[last_idx]
	var head_life: float = clampf(1.0 - float(head_pt.age) / maxf(float(head_pt.lifetime), 0.01), 0.0, 1.0)
	var head_r_ref: float = float(head_pt.get("radius_perp", 0.44)) * float(head_pt.get("volume_scale", 1.0)) * head_life
	var head_ext: float = maxf(0.32 * head_r_ref, 0.08)
	var h_center: Vector3 = centers[last_idx]
	var h_tang: Vector3 = tangents[last_idx]
	var h_verts: Array = ring_verts[last_idx]
	var h_norms: Array = ring_norms[last_idx]
	var h_col: Color = ring_cols[last_idx]
	var dome_scales := [0.78, 0.44, 0.14]
	var dome_advances := [0.38, 0.74, 0.94]
	var prev_ring_v: Array = h_verts
	var prev_ring_n: Array = h_norms
	var prev_col: Color = h_col
	for d_idx in dome_scales.size():
		var sc: float = dome_scales[d_idx]
		var adv: float = dome_advances[d_idx] * head_ext
		var cur_v: Array = []
		var cur_n: Array = []
		var next_col: Color = h_col
		next_col.a = h_col.a * (1.0 - 0.18 * float(d_idx))
		for s in VOLUME_SIDES:
			var radial_ofs: Vector3 = h_verts[s] - h_center
			cur_v.append(h_center + h_tang * adv + radial_ofs * sc)
			cur_n.append((h_norms[s] as Vector3).lerp(h_tang, float(d_idx + 1) * 0.25).normalized())
		for s in VOLUME_SIDES:
			var sn := (s + 1) % VOLUME_SIDES
			var vs0 := float(s) / float(VOLUME_SIDES)
			var vs1 := float(s + 1) / float(VOLUME_SIDES)
			_add_vol_vert(prev_ring_v[s], prev_ring_n[s], Vector2(1.0, vs0), prev_col)
			_add_vol_vert(cur_v[s], cur_n[s], Vector2(1.0, vs0), next_col)
			_add_vol_vert(cur_v[sn], cur_n[sn], Vector2(1.0, vs1), next_col)
			_add_vol_vert(prev_ring_v[s], prev_ring_n[s], Vector2(1.0, vs0), prev_col)
			_add_vol_vert(cur_v[sn], cur_n[sn], Vector2(1.0, vs1), next_col)
			_add_vol_vert(prev_ring_v[sn], prev_ring_n[sn], Vector2(1.0, vs1), prev_col)
		prev_ring_v = cur_v
		prev_ring_n = cur_n
		prev_col = next_col
	var head_tip := h_center + h_tang * head_ext
	for s in VOLUME_SIDES:
		var sn := (s + 1) % VOLUME_SIDES
		var vs0 := float(s) / float(VOLUME_SIDES)
		var vs1 := float(s + 1) / float(VOLUME_SIDES)
		_add_vol_vert(prev_ring_v[s], prev_ring_n[s], Vector2(1.0, vs0), prev_col)
		_add_vol_vert(head_tip, h_tang, Vector2(1.0, (vs0 + vs1) * 0.5), prev_col)
		_add_vol_vert(prev_ring_v[sn], prev_ring_n[sn], Vector2(1.0, vs1), prev_col)

	# 3. Chóp đuôi khép kín
	var t_verts: Array = ring_verts[0]
	var t_norms: Array = ring_norms[0]
	var t_col: Color = ring_cols[0]
	var t_nrm: Vector3 = -tangents[0]
	var tail_tip := centers[0] + t_nrm * 0.10
	for s in VOLUME_SIDES:
		var sn := (s + 1) % VOLUME_SIDES
		var vs0 := float(s) / float(VOLUME_SIDES)
		var vs1 := float(s + 1) / float(VOLUME_SIDES)
		_add_vol_vert(t_verts[sn], t_norms[sn], Vector2(0.0, vs1), t_col)
		_add_vol_vert(tail_tip, t_nrm, Vector2(0.0, (vs0 + vs1) * 0.5), t_col)
		_add_vol_vert(t_verts[s], t_norms[s], Vector2(0.0, vs0), t_col)

	_mesh.surface_end()


func _add_vol_vert(pos: Vector3, norm: Vector3, uv: Vector2, col: Color) -> void:
	_mesh.surface_set_normal(norm)
	_mesh.surface_set_color(col)
	_mesh.surface_set_uv(uv)
	_mesh.surface_add_vertex(pos)


func _emit_air_puff(center: Vector3, fwd: Vector3, up_ax: Vector3, rad: float, col: Color) -> void:
	var right_ax := fwd.cross(up_ax).normalized()
	var rings := 4
	var sides := 8
	for i in rings:
		var v0 := float(i) / float(rings)
		var v1 := float(i + 1) / float(rings)
		var phi0 := v0 * PI
		var phi1 := v1 * PI
		for s in sides:
			var a0 := TAU * float(s) / float(sides)
			var a1 := TAU * float(s + 1) / float(sides)
			var p00 := _ellipsoid_pt(fwd, right_ax, up_ax, phi0, a0, rad)
			var p10 := _ellipsoid_pt(fwd, right_ax, up_ax, phi1, a0, rad)
			var p11 := _ellipsoid_pt(fwd, right_ax, up_ax, phi1, a1, rad)
			var p01 := _ellipsoid_pt(fwd, right_ax, up_ax, phi0, a1, rad)
			_add_vol_vert(center + p00, p00.normalized(), Vector2(v0, float(s) / float(sides)), col)
			_add_vol_vert(center + p10, p10.normalized(), Vector2(v1, float(s) / float(sides)), col)
			_add_vol_vert(center + p11, p11.normalized(), Vector2(v1, float(s + 1) / float(sides)), col)
			_add_vol_vert(center + p00, p00.normalized(), Vector2(v0, float(s) / float(sides)), col)
			_add_vol_vert(center + p11, p11.normalized(), Vector2(v1, float(s + 1) / float(sides)), col)
			_add_vol_vert(center + p01, p01.normalized(), Vector2(v0, float(s + 1) / float(sides)), col)


func _ellipsoid_pt(ax_f: Vector3, ax_r: Vector3, ax_u: Vector3, phi: float, theta: float, rad: float) -> Vector3:
	var sp := sin(phi)
	var cp := cos(phi)
	return (ax_f * cp * 1.25 + ax_r * (sp * cos(theta)) + ax_u * (sp * sin(theta)) * 1.15) * rad


func _subdivide_stroke(stroke: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var count := stroke.size()
	if count == 0:
		return result
	var steps := maxi(subdivisions, 1)
	for i in count - 1:
		var p0: Dictionary = stroke[maxi(i - 1, 0)]
		var p1: Dictionary = stroke[i]
		var p2: Dictionary = stroke[i + 1]
		var p3: Dictionary = stroke[mini(i + 2, count - 1)]
		for s in steps:
			var t := float(s) / float(steps)
			result.append({
				"style": p1.get("style", &"ribbon"),
				"base": _catmull_rom(p0.base, p1.base, p2.base, p3.base, t),
				"tip": _catmull_rom(p0.tip, p1.tip, p2.tip, p3.tip, t),
				"age": lerpf(float(p1.age), float(p2.age), t),
				"lifetime": float(p1.lifetime),
				"color": (p1.color as Color).lerp(p2.color as Color, t),
				"core": (p1.core as Color).lerp(p2.core as Color, t),
				"radius_radial": float(p1.get("radius_radial", 0.58)),
				"radius_perp": float(p1.get("radius_perp", 0.44)),
				"volume_scale": float(p1.get("volume_scale", 1.0)),
			})
	result.append(stroke[count - 1])
	return result


func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)
