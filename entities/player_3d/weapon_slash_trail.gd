class_name WeaponSlashTrail
extends MeshInstance3D

## Hiệu ứng vệt/khối khí theo vũ khí trong không gian thế giới:
## - Kiếm (`Sword`) và Quạt (`Fan`): vệt dải sáng thanh thoát (`style = &"ribbon"`).
## - Búa (`Hammer`): khối khí 3D đặc quánh xoáy quanh đầu búa (`style = &"volume"`).
## - Súng (`Gun`): không phát vệt.

const HAMMER_AIR_MASS_SHADER := preload("res://assets/shaders/hammer_air_mass.gdshader")
const VOLUME_SIDES: int = 10
const VOLUME_SIDES_LIGHT := 6   # điện thoại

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

var _mesh := ArrayMesh.new()
var _mat := StandardMaterial3D.new()
var _volume_mat: ShaderMaterial = null
var _emitting: bool = false
var _light := false                    # điện thoại: ít vòng / mặt hơn
var _ring_dir := PackedVector2Array()   # (cos, sin) của từng mặt quanh ống khí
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
	var sm := get_tree().root.get_node_or_null(^"SettingsManager")
	_light = sm != null and bool(sm.call(&"is_mobile"))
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


# Đường cong đã làm mượt của nét đang dựng – mảng dùng lại, không tạo Dictionary cho từng điểm (12/2026: dựng lưới vệt chém
# mỗi khung tốn 6,1 ms với Búa, 1,1 ms với Kiếm trên điện thoại)
var _sb := PackedVector3Array()   # gốc lưỡi
var _st := PackedVector3Array()   # mũi
var _sl := PackedFloat32Array()   # độ sống 1 → 0
var _sc := PackedColorArray()
var _sk := PackedColorArray()     # màu lõi
var _sr := PackedVector2Array()   # bán kính khối khí (dọc cán, ngang) × cỡ


## Nội suy Catmull-Rom nét `stroke` vào các mảng trên, trả về số điểm
func _smooth(stroke: Array, steps: int) -> int:
	var count := stroke.size()
	var n := (count - 1) * steps + 1
	_sb.resize(n)
	_st.resize(n)
	_sl.resize(n)
	_sc.resize(n)
	_sk.resize(n)
	_sr.resize(n)
	var w := 0
	for i in count:
		var p1: Dictionary = stroke[i]
		var b1: Vector3 = p1.base
		var t1: Vector3 = p1.tip
		var life := maxf(float(p1.lifetime), 0.01)
		var a1 := float(p1.age)
		var c1: Color = p1.color
		var k1: Color = p1.core
		var rad := Vector2(float(p1.radius_radial), float(p1.radius_perp)) * float(p1.volume_scale)
		_sb[w] = b1
		_st[w] = t1
		_sl[w] = clampf(1.0 - a1 / life, 0.0, 1.0)
		_sc[w] = c1
		_sk[w] = k1
		_sr[w] = rad
		w += 1
		if i == count - 1:
			break
		var p2: Dictionary = stroke[i + 1]
		var b2: Vector3 = p2.base
		var t2: Vector3 = p2.tip
		var a2 := float(p2.age)
		var c2: Color = p2.color
		var k2: Color = p2.core
		var b0: Vector3 = stroke[maxi(i - 1, 0)].base
		var t0: Vector3 = stroke[maxi(i - 1, 0)].tip
		var b3: Vector3 = stroke[mini(i + 2, count - 1)].base
		var t3: Vector3 = stroke[mini(i + 2, count - 1)].tip
		for s in range(1, steps):
			var t := float(s) / float(steps)
			_sb[w] = b1.cubic_interpolate(b2, b0, b3, t)
			_st[w] = t1.cubic_interpolate(t2, t0, t3, t)
			_sl[w] = clampf(1.0 - lerpf(a1, a2, t) / life, 0.0, 1.0)
			_sc[w] = c1.lerp(c2, t)
			_sk[w] = k1.lerp(k2, t)
			_sr[w] = rad
			w += 1
	return n


func _rebuild_ribbon_stroke(stroke: Array) -> void:
	if stroke.size() < 2:
		return
	var n := _smooth(stroke, maxi(mini(subdivisions, 3) if _light else subdivisions, 1))
	var v := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	v.resize(n * 2)
	col.resize(n * 2)
	uv.resize(n * 2)
	for k in n:
		var u := float(k) / float(n - 1)
		var life := _sl[k]
		var fade := life * life * smoothstep(0.0, 0.14, u)
		var base_col := _sc[k]
		var tip_col := base_col.lerp(_sk[k], 0.45 * life)
		tip_col.a = clampf(0.92 * fade, 0.0, 1.0)
		base_col.a = clampf(0.24 * fade, 0.0, 1.0)
		var t := _st[k]
		var i := k * 2
		v[i] = t
		# Thu hẹp nhẹ phần đuôi để vệt sáng vát nhọn kiểu slash
		v[i + 1] = t.lerp(_sb[k], lerpf(0.28, 1.0, fade))
		col[i] = tip_col
		col[i + 1] = base_col
		uv[i] = Vector2(u, 0.0)
		uv[i + 1] = Vector2(u, 1.0)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arr)
	_mesh.surface_set_material(_mesh.get_surface_count() - 1, _mat)


## Chỉ số tam giác của một ống `rings` vòng × `sides` mặt: lấy phần đầu của bảng dựng sẵn (không dựng lại mỗi khung)
static var _tube_idx := {}


static func _tube_indices(rings: int, sides: int) -> PackedInt32Array:
	var all: PackedInt32Array = _tube_idx.get(sides, PackedInt32Array())
	var need := (rings - 1) * sides * 6
	if all.size() < need:
		all = PackedInt32Array()
		var row := sides + 1
		for r in maxi(rings, 64) - 1:
			for s in sides:
				var a := r * row + s
				var b := a + row
				all.append_array(PackedInt32Array([a, b, b + 1, a, b + 1, a + 1]))
		_tube_idx[sides] = all
	return all.slice(0, need)


const DOME_SCALES: Array[float] = [0.78, 0.44, 0.14]
const DOME_ADVANCES: Array[float] = [0.38, 0.74, 0.94]


## Dựng khối khí 3D đặc quánh cuốn theo đầu búa: một ống liền gồm chóp đuôi (1 vòng chụm) → các vòng thân phồng → mũi vòm
## (3 vòng) → đỉnh vòm (1 vòng chụm)
func _rebuild_volume_stroke(stroke: Array) -> void:
	var sides := VOLUME_SIDES_LIGHT if _light else VOLUME_SIDES
	var row := sides + 1
	if _ring_dir.size() != row:
		_ring_dir.resize(row)
		for s in row:
			_ring_dir[s] = Vector2.from_angle(TAU * float(s) / float(sides))
	if stroke.size() < 2:
		_rebuild_puff(stroke[0], sides)
		return
	var count := _smooth(stroke, maxi(mini(subdivisions, 2) if _light else subdivisions, 1))
	var last := count - 1
	var rings := count + 5
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	v.resize(rings * row)
	nr.resize(rings * row)
	col.resize(rings * row)
	uv.resize(rings * row)

	var tang := Vector3.FORWARD
	var prev_rad := Vector3.UP
	var c := _sb[0].lerp(_st[0], 0.54)
	var c_prev := c
	var w := row   # vòng 0 = chóp đuôi, điền sau khi biết hướng đầu tiên
	var tail_c := c
	var tail_tang := tang
	for k in count:
		var c_next := _sb[k + 1].lerp(_st[k + 1], 0.54) if k < last else c
		var d := c_next - c_prev
		if d.length_squared() >= 0.00001:
			tang = d.normalized()
		var handle := (_st[k] - _sb[k]).normalized()
		if handle.length_squared() < 0.001:
			handle = Vector3.UP
		var perp := tang.cross(handle)
		if perp.length_squared() < 0.0001:
			perp = tang.cross(Vector3.UP if absf(tang.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT)
		perp = perp.normalized()
		var rad_ax := perp.cross(tang).normalized()
		if k > 0 and rad_ax.dot(prev_rad) < 0.0:
			rad_ax = -rad_ax
			perp = -perp
		prev_rad = rad_ax
		if k == 0:
			tail_tang = tang

		var u := float(k) / float(last)
		var life_sq := _sl[k] * _sl[k]
		# Dáng phồng dày ở khối khí quanh đầu búa, thon tròn về đuôi & đầu mũi
		var bulge := smoothstep(0.0, 0.24, u) * sin(clampf(0.24 + u * 0.76, 0.0, 1.0) * PI * 0.78)
		var shrink := 0.35 + 0.65 * life_sq
		var r_rad := _sr[k].x * (0.28 + 0.85 * bulge) * shrink
		var r_perp := _sr[k].y * (0.30 + 0.82 * bulge) * shrink
		var cc := _sc[k]
		cc.a = clampf(0.92 * life_sq * smoothstep(0.0, 0.14, u), 0.0, 0.95)
		var ax := rad_ax * r_rad
		var ay := perp * r_perp
		var nx := rad_ax / maxf(r_rad, 0.02)
		var ny := perp / maxf(r_perp, 0.02)
		for s in row:
			var cs := _ring_dir[s]
			v[w] = c + ax * cs.x + ay * cs.y
			nr[w] = (nx * cs.x + ny * cs.y).normalized()
			col[w] = cc
			uv[w] = Vector2(u, float(s) / float(sides))
			w += 1
		c_prev = c
		c = c_next

	# Mũi vòm tròn đầu búa (3 vòng thu nhỏ dần + đỉnh)
	c = c_prev
	var head := w - row
	var head_ext := maxf(0.32 * _sr[last].y * _sl[last], 0.08)
	var h_col := col[head]
	for di in DOME_SCALES.size():
		var adv := tang * (DOME_ADVANCES[di] * head_ext)
		var next_col := h_col
		next_col.a = h_col.a * (1.0 - 0.18 * float(di))
		var bend := float(di + 1) * 0.25
		for s in row:
			v[w] = c + adv + (v[head + s] - c) * DOME_SCALES[di]
			nr[w] = nr[head + s].lerp(tang, bend).normalized()
			col[w] = next_col
			uv[w] = Vector2(1.0, float(s) / float(sides))
			w += 1
	var tip := c + tang * head_ext
	var tip_col := col[w - 1]
	var tail := tail_c - tail_tang * 0.10
	var tail_col := col[row]
	for s in row:
		v[w] = tip
		nr[w] = tang
		col[w] = tip_col
		uv[w] = Vector2(1.0, float(s) / float(sides))
		w += 1
		v[s] = tail
		nr[s] = -tail_tang
		col[s] = tail_col
		uv[s] = Vector2(0.0, float(s) / float(sides))
	_commit_tube(v, nr, col, uv, rings, sides)


func _commit_tube(v: PackedVector3Array, nr: PackedVector3Array, col: PackedColorArray, uv: PackedVector2Array, rings: int, sides: int) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = _tube_indices(rings, sides)
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mesh.surface_set_material(_mesh.get_surface_count() - 1, _volume_mat)


## Ngay khung đầu vung búa (mới có 1 điểm): khối cầu khí nén gọn quanh đầu búa
func _rebuild_puff(pt: Dictionary, sides: int) -> void:
	var life := clampf(1.0 - float(pt.age) / maxf(float(pt.lifetime), 0.01), 0.0, 1.0)
	if life <= 0.02:
		return
	var base: Vector3 = pt.base
	var tip: Vector3 = pt.tip
	var c := base.lerp(tip, 0.54)
	var up_ax := (tip - base).normalized()
	if up_ax.length_squared() < 0.001:
		up_ax = Vector3.UP
	var fwd := up_ax.cross(Vector3.UP)
	if fwd.length_squared() < 0.001:
		fwd = up_ax.cross(Vector3.RIGHT)
	fwd = fwd.normalized()
	var right_ax := fwd.cross(up_ax).normalized()
	var rad := float(pt.radius_perp) * float(pt.volume_scale) * life
	var cc: Color = pt.color
	cc.a = clampf(0.88 * life, 0.0, 1.0)
	var row := sides + 1
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	for i in 5:
		var t := float(i) / 4.0
		var cp := cos(t * PI) * 1.25
		var sp := sin(t * PI)
		for s in row:
			var cs := _ring_dir[s]
			var p := (fwd * cp + right_ax * (sp * cs.x) + up_ax * (sp * cs.y * 1.15)) * rad
			v.append(c + p)
			nr.append(p.normalized())
			col.append(cc)
			uv.append(Vector2(t, float(s) / float(sides)))
	_commit_tube(v, nr, col, uv, 5, sides)
