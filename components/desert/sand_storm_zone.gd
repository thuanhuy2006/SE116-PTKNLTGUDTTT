@tool
class_name SandStormZone
extends Node3D

## Dải bão cát thổi không ngừng (map Sa mạc làm lại, 12/2026). Gốc = tâm dải, ngang mặt đất; gió thổi theo trục +Z của node
## (xoay node để đổi hướng gió); `size` = bề ngang dải × chiều dài dọc gió. Đặt dải bão trong khe / lối hở để gió có đường
## vào, đường ra – đừng để gió chui ra từ vách đặc.
## Luật (26/12): vào được, không băng qua được. `calm_time` s đầu chỉ chậm lại · `warn_time` s sau là cảnh báo (bụi lấn vào màn hình, Foxy khom,
## gió đẩy nhẹ) · quá giờ hoặc đi sâu quá `max_depth` → một cơn gió thổi Foxy lùi hẳn ra chỗ vừa vào, mất `blow_damage` máu một lần
## (dừng ở 1 máu). Chỉ là lực đẩy: không khóa điều khiển.
## Bão NỔI GIẬN sau mỗi lần thổi: vào lại thì chỉ còn `again_time[0]` s, rồi `again_time[1]` s; ở ngoài `forget_time` s thì nguôi. Lúc đó cát bay cả
## vùng cũng mạnh lên (`anger()` → `SandWind`). `fierce` (đang có trận bên ngoài): giận suốt, bước vào là bị thổi ra ngay, không mất máu.
## Hình: màn cát liền chạy xiết (`desert_storm_veil` – một tấm, đi xuyên nhiều lớp cát mỏng) + hàng trăm vệt hạt quất qua
## (`desert_storm_grain`) + mặt đất tối đi, cát trườn (`desert_storm_ground`) + cỏ lăn. KHÔNG dùng cụm bụi như mây.

@export var size := Vector2(16.0, 44.0):
	set(v):
		size = v
		if is_node_ready():
			_build()
## m/s – cát ở nóc bay nhanh hơn sát đất
@export var speed := 13.0
@export var grains := 520
## Hai bên dải loang dần bấy nhiêu mét (lớn = từ thưa tới dày từ từ)
@export var soft := 1.5
## Mắt bão: khoảng lặng hình bầu dục giữa dải (bán kính x, z theo trục thế giới, 0 = không có) – bão vây quanh một cái sân. `eye_at` = tâm so với
## gốc dải; `lane` = nửa bề rộng lối vào lặng gió chạy từ tâm về phía nam
@export var eye := Vector2.ZERO
@export var eye_at := Vector2.ZERO
@export var lane := 0.0
## Quá tâm mắt bão về phía nam bấy nhiêu mét thì hết bão (đoạn đường dẫn vào sân)
@export var south := 1000.0
## Nguồn này `is_on` (hạ xong tinh anh trong mắt bão…) thì bão tan hẳn
@export var calm_source: NodePath
## Đi vào sâu thêm thì còn bấy nhiêu tốc độ (quay ra thì không chậm)
@export var slow_mult := 0.75
@export var calm_time := 2.0
@export var warn_time := 2.0
## Vào lại lần 2, lần 3 trở đi thì ở được bấy nhiêu giây (lần đầu = calm_time + warn_time)
@export var again_time := Vector2(1.7, 0.9)
@export var forget_time := 22.0
## Cách chỗ vào quá bấy nhiêu mét thì bị thổi ra luôn (dải hẹp: tối đa hơn nửa bề ngang)
@export var max_depth := 24.0
@export var blow_speed := 17.0
@export var blow_damage := 8
## Foxy ngả người chống gió nhiều nhất bấy nhiêu rad
@export var lean_max := 0.50

## Foxy vừa ra khỏi bão (bị thổi ra hay tự quay ra) sau khi ở trong `secs` giây
signal left(secs: float)
## Cơn gió bắt đầu thổi Foxy ra (đã ở trong bão `secs` giây). Người nghe có thể gọi `hand_over()` để tự đưa Foxy đi
signal blow_started(secs: float)

const VEIL := preload("res://assets/shaders/desert_storm_veil.gdshader")
const GROUND := preload("res://assets/shaders/desert_storm_ground.gdshader")
const GRAIN := preload("res://assets/shaders/desert_storm_grain.gdshader")
const CLOTH := preload("res://assets/shaders/desert_storm_cloth.gdshader")
const DUST := preload("res://assets/textures/desert/dust_smoke.png")
const WEED := preload("res://assets/models/desert/remake_kit/edge_tumble_roll_mesh.res")
## Cây cỏ rải quanh map (tên cụm trong Decor bắt đầu bằng…) → rạp theo gió mạnh cỡ nào
## Cờ dọc đường màu xanh ngọc – thứ lạnh duy nhất nổi hẳn trên nền cát cam (vải gốc màu cam đỏ, lẫn vào vách)
const CLOTH_COLOR := Color(0.07, 0.44, 0.46)
const BEND := {"edge_bush": 0.45, "edge_agave": 0.2, "edge_tumble": 0.9, "desert_grass": 1.0, "desert_shrub": 0.55, "agave_plant": 0.4, "tumbleweed": 0.9}
## Phần nhìn thấy rộng hơn vùng tính (ngang, dọc)
const SPILL := Vector2(13.0, 8.0)
const WALL_GAP := 4.5

var inside := false
var time_in := 0.0
var push_now := 0.0             # gió đang đẩy Foxy bao nhiêu m/s
var _anchor := Vector3.ZERO
var fierce := false
var blowing := false
var _stuck_t := 0.0
var thrown := 0                 # đã thổi Foxy ra mấy lần (chưa nguôi)
var _away := 0.0
var _target := Vector3.ZERO
var _blow_t := 0.0
var _visit := 0.0
var _mats: Array[ShaderMaterial] = []
var _lean := Vector3.ZERO       # Foxy khom người chống gió: hướng ngả (thế giới) × góc (rad)
var _feet: Node3D               # cát văng dưới chân lúc bị đẩy trượt
var _weeds: Array = []          # [node, x, pha, cỡ, tốc độ]
var _sway: Array = []           # [multimesh, số thứ tự, transform gốc, mức rạp, pha]
var _whoosh := 0.0
var _clock := 0.0


static func warm_instanced_materials() -> Array[Material]:
	var out: Array[Material] = []
	var m := ShaderMaterial.new()
	m.shader = GRAIN
	out.append(m)
	return out


func _ready() -> void:
	add_to_group("sand_storm")
	_build()
	if Engine.is_editor_hint():
		set_physics_process(false)
		set_process(false)
	else:
		_catch_wind.call_deferred()


# ------------------------------------------------------------------ hình
func _view() -> Vector2:
	return size + SPILL


## Độ cao mặt đất (so với gốc node) trong khung nhìn thấy, 1 điểm / ~0,5 m
func _height_texture() -> ImageTexture:
	if Engine.is_editor_hint():        # trong editor địa hình chưa hỏi độ cao được – coi như đất phẳng
		var flat_ := Image.create(1, 1, false, Image.FORMAT_RH)
		return ImageTexture.create_from_image(flat_)
	var v := _view()
	var w := clampi(int(v.x * 2.0), 8, 96)
	var h := clampi(int(v.y * 2.0), 8, 160)
	var img := Image.create(w, h, false, Image.FORMAT_RGH)
	var ys := PackedFloat32Array()
	ys.resize(w * h)
	for j in h:
		for i in w:
			var p := global_transform * Vector3(((i + 0.5) / w - 0.5) * v.x, 0, ((j + 0.5) / h - 0.5) * v.y)
			var y := ForestTerrain.height_any(p.x, p.z)
			ys[j * w + i] = clampf((y if not is_nan(y) else 0.0) - global_position.y, -1.0, 12.0)
	# kênh thứ hai: chỗ cao nhất trong vòng `WALL_GAP` m – bão vây quanh sân tan dần trước khi tới chân vách, không bay phủ lên mặt vách
	var near := ys
	if eye.x > 0.0:
		near = _spread_max(_spread_max(ys, w, h, int(WALL_GAP * w / v.x), true), w, h, int(WALL_GAP * h / v.y), false)
	for j in h:
		for i in w:
			img.set_pixel(i, j, Color(ys[j * w + i], near[j * w + i], 0))
	return ImageTexture.create_from_image(img)


static func _spread_max(a: PackedFloat32Array, w: int, h: int, r: int, across: bool) -> PackedFloat32Array:
	var out := a.duplicate()
	for j in h:
		for i in w:
			var m := -9.0
			for k in range(maxi((i if across else j) - r, 0), mini((i if across else j) + r, (w if across else h) - 1) + 1):
				m = maxf(m, a[j * w + k] if across else a[k * w + i])
			out[j * w + i] = m
	return out


func _mat(shader: Shader, ht: Texture2D, params: Dictionary, priority: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = priority
	m.set_shader_parameter("height_tex", ht)
	m.set_shader_parameter("size", _view())
	m.set_shader_parameter("core", size.x * 0.5 - soft)
	m.set_shader_parameter("eye", Vector4(eye_at.x, eye_at.y, eye.x, eye.y))
	m.set_shader_parameter("lane", lane)
	m.set_shader_parameter("south", south)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _multi(mesh: Mesh, count: int, mat: Material, seed_: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), (i + rng.randf() * 0.8) / count, rng.randf(), rng.randf()))
	var g := MultiMeshInstance3D.new()
	g.set_meta(&"gen", true)
	g.multimesh = mm
	g.material_override = mat
	var v := _view()
	g.custom_aabb = AABB(Vector3(-v.x * 0.5 - 3, -2, -v.y * 0.5 - 3), Vector3(v.x + 6, 14, v.y + 6))
	_skip(g)
	add_child(g)


func _build() -> void:
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	_mats.clear()
	_weeds.clear()
	var v := _view()
	var ht := _height_texture()
	# mặt đất
	var pm := PlaneMesh.new()
	pm.size = v
	pm.subdivide_width = int(v.x * 2.0)
	pm.subdivide_depth = int(v.y * 2.0)
	pm.custom_aabb = AABB(Vector3(-v.x * 0.5, -2, -v.y * 0.5), Vector3(v.x, 14, v.y))
	var gr := MeshInstance3D.new()
	gr.set_meta(&"gen", true)
	gr.mesh = pm
	gr.material_override = _mat(GROUND, ht, {"dust_tex": DUST, "speed": speed * 0.6}, -2)
	_mats.append(gr.material_override)
	_skip(gr)
	add_child(gr)
	# màn cát – rộng hơn dải một chút: tia nhìn xiên vào từ nóc
	var few := not Engine.is_editor_hint() and SettingsManager.is_mobile()
	var vm := PlaneMesh.new()
	vm.size = v + Vector2(10.0, 10.0)
	vm.custom_aabb = AABB(Vector3(-v.x * 0.5 - 5, 0, -v.y * 0.5 - 5), Vector3(v.x + 10, 6, v.y + 10))
	var veil := MeshInstance3D.new()
	veil.set_meta(&"gen", true)
	veil.mesh = vm
	var mv := _mat(VEIL, ht, {"dust_tex": DUST, "speed": speed, "layers": 4 if few else 7}, 2)
	veil.material_override = mv
	_mats.append(mv)
	_skip(veil)
	add_child(veil)
	# vệt hạt
	var gm := _mat(GRAIN, ht, {"speed": speed * 1.5}, 3)
	_mats.append(gm)
	_multi(_streak(), int(grains * (0.5 if few else 1.0)), gm, 8)
	if Engine.is_editor_hint():
		return
	# cỏ lăn theo gió
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 7:
		var n := MeshInstance3D.new()
		n.mesh = WEED
		n.set_meta(&"gen", true)
		_skip(n)
		add_child(n)
		_weeds.append([n, rng.randf_range(-0.42, 0.42) * size.x, rng.randf(), rng.randf_range(0.8, 1.35), rng.randf_range(0.8, 1.25)])


## Một luồng gió cát tách khỏi bão, quét từ `from` tới `to` (mặt đất phẳng) rồi tan
func gust_across(from: Vector3, to: Vector3, secs: float, wide := 13.0, length := 32.0, thick := 1.7, along := false) -> void:
	var img := Image.create(1, 1, false, Image.FORMAT_RH)
	var pm := PlaneMesh.new()
	pm.size = Vector2(wide + 12.0, length + 12.0)      # rộng hơn luồng bụi: tia nhìn xiên vào từ nóc
	pm.custom_aabb = AABB(Vector3(-wide * 0.5 - 6, 0, -length * 0.5 - 6), Vector3(wide + 12, 6, length + 12))
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var m := _mat(VEIL, ImageTexture.create_from_image(img), {"dust_tex": DUST, "speed": speed * 1.5, "layers": 4, "size": Vector2(wide, length),
			"eye": Vector4.ZERO, "core": wide * 0.16, "density": 0.0}, 3)
	mi.material_override = m
	_skip(mi)
	add_child(mi)
	_mats.append(m)
	mi.global_position = from
	if along:                    # luồng gió thổi đúng hướng nó đang bay (mặc định: theo hướng gió của bão)
		mi.global_rotation = Vector3(0, atan2(to.x - from.x, to.z - from.z), 0)
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "global_position", to, secs)
	tw.tween_method(func(k: float) -> void:
		m.set_shader_parameter("density", thick * smoothstep(0.0, 0.2, k) * (1.0 - smoothstep(0.65, 1.0, k))), 0.0, 1.0, secs)
	tw.chain().tween_callback(func() -> void:
		_mats.erase(m)
		mi.queue_free())


## Vệt 1 × 1: UV.x dọc thân, UV.y hai mép
static func _streak() -> Mesh:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	return q


## Cờ và cây cỏ đứng trong / sát dải bão thì bay, rạp theo gió – đứng im giữa bão trông rất giả
func _catch_wind() -> void:
	var lv := owner
	if lv == null:
		return
	for g: MultiMeshInstance3D in lv.find_children("*", "MultiMeshInstance3D", true, false):
		var bend := 0.0
		for k: String in BEND:
			if String(g.name).begins_with(k):
				bend = BEND[k]
		if bend <= 0.0 or g.multimesh == null:
			continue
		for i in g.multimesh.instance_count:
			var xf := g.multimesh.get_instance_transform(i)
			var p := g.global_transform * xf.origin
			var s := smoothstep(-6.0, 2.0, depth_in(p)) * bend
			if s > 0.05 and absf(p.y - global_position.y) < 3.0:
				_sway.append([g.multimesh, i, xf, s, p.x * 1.7 + p.z * 0.9])
	for mi: MeshInstance3D in lv.find_children("*banner*", "MeshInstance3D", true, false):
		if mi.mesh == null or depth_in(mi.global_position) < -5.0 or mi.global_position.distance_to(global_position) > size.length():
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if src and src.resource_name.contains("cloth"):
				var m := ShaderMaterial.new()
				m.shader = CLOTH
				m.set_shader_parameter("color", CLOTH_COLOR)
				m.set_shader_parameter("wind", (mi.global_basis.inverse() * wind_dir() * Vector3(1, 0, 1)).normalized())
				mi.set_surface_override_material(i, m)


func _blow() -> void:
	var axis := Vector3.UP.cross(wind_dir())
	for e: Array in _sway:
		var ph: float = e[4]
		var a: float = e[3] * (0.42 + 0.16 * sin(_clock * 6.1 + ph) + 0.09 * sin(_clock * 14.3 + ph * 2.3))
		var xf: Transform3D = e[2]
		(e[0] as MultiMesh).set_instance_transform(e[1], Transform3D(Basis(axis, a) * xf.basis, xf.origin))


func _skip(mi: GeometryInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("xray_ignore")
	mi.add_to_group("no_highlight")


func _process(delta: float) -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f == null:
		return
	var near := global_position.distance_to(f.global_position) < size.length() * 0.5 + 34.0
	for c in get_children():
		if c is GeometryInstance3D:
			c.visible = near
	if not near:
		return
	_clock += delta
	_blow()
	for m in _mats:
		m.set_shader_parameter("foxy", f.global_position + Vector3.UP * 0.9)
	var v := _view()
	for w in _weeds:
		var n := w[0] as Node3D
		var t := fmod(w[2] + _clock * speed * 0.62 * w[4] / v.y, 1.0)
		var z := (t - 0.5) * v.y
		var x: float = w[1] + sin(z * 0.3 + w[2] * 20.0) * 1.2
		var g := global_transform * Vector3(x, 0, z)
		var gy := ForestTerrain.height_any(g.x, g.z)
		var hop := absf(sin(_clock * 3.1 * w[4] + w[2] * 9.0))
		n.global_position = Vector3(g.x, (0.0 if is_nan(gy) else gy) + 0.48 * w[3] + 0.9 * hop * hop, g.z)
		n.rotation.x = _clock * 6.5 * w[4]
		n.rotation.y = w[2] * TAU
		n.scale = Vector3.ONE * maxf(w[3] * smoothstep(0.0, 0.06, t) * smoothstep(1.0, 0.94, t) * (smoothstep(-1.0, 2.5, eye_out(g)) if eye.x > 0.0 else 1.0), 0.001)
	# tiếng gió rít khi ở gần
	_whoosh -= delta
	var d := -depth_in(f.global_position)
	if _whoosh <= 0.0 and d < 9.0:
		_whoosh = randf_range(1.3, 2.0)
		Sfx.play(&"fan_wind_wave", lerpf(-9.0, -20.0, clampf(d / 9.0, 0.0, 1.0)), 0.08, 0.5)


## Ngoài bão nhưng gần tới mức nào: 0 = cách ≥ 16 m, 1 = sát mép (gió nhẹ của `SandWind` dồn dập hơn)
func nearness(f: Foxy3D) -> float:
	if absf(f.global_position.y - global_position.y) > 12.0:
		return 0.0
	return smoothstep(-16.0, 0.0, depth_in(f.global_position))


## Bão đang giận tới mức nào ở chỗ Foxy 0..1 – cả vùng quanh bão, xa dần thì hết
func anger(f: Foxy3D) -> float:
	if not (fierce or blowing or thrown > 0) or absf(f.global_position.y - global_position.y) > 12.0:
		return 0.0
	var k := 1.0 if fierce or blowing or thrown > 1 else 0.85
	if not fierce and not blowing:
		k *= 1.0 - smoothstep(forget_time * 0.6, forget_time, _away)
	return k * smoothstep(-52.0, -30.0, depth_in(f.global_position))


## Ở trong được bao nhiêu giây thì bị thổi ra
func patience() -> float:
	if fierce:
		return 0.45
	return calm_time + warn_time if thrown == 0 else (again_time.x if thrown == 1 else again_time.y)


## Mức bụi ở mép màn hình (`SandWind` hỏi mỗi khung): chỉ có khi đã bước vào bão, tăng theo thời gian đã ở
func edge_want(f: Foxy3D) -> float:
	if absf(f.global_position.y - global_position.y) > 12.0 or SandTravel.busy:
		return 0.0
	if blowing:
		return 0.95
	var d := depth_in(f.global_position)
	if d < 0.0:
		return 0.0
	return 0.36 * smoothstep(0.0, 2.5, d) + 0.14 * smoothstep(0.0, 6.0, d) + 0.32 * clampf(time_in / patience(), 0.0, 1.0) + (0.14 if thrown > 0 else 0.0)


# ------------------------------------------------------------------ luật
## Đang ở sâu trong dải bao nhiêu mét (âm = ở ngoài)
func depth_in(p: Vector3) -> float:
	var d := to_local(p)
	var k := minf(size.x * 0.5 - absf(d.x), size.y * 0.5 - absf(d.z))
	return minf(k, eye_out(p)) if eye.x > 0.0 else k


## Cách mép mắt bão bao nhiêu mét (âm = đang ở khoảng lặng) – cùng công thức trong ba shader
func eye_out(p: Vector3) -> float:
	var q := Vector2(p.x - global_position.x, p.z - global_position.z) - eye_at
	var k := ((q / eye).length() - 1.0) * minf(eye.x, eye.y)
	return minf(minf(k, absf(q.x) - lane) if q.y > 0.0 else k, south - q.y)


## Bão tan dần trong `secs` giây rồi thôi hẳn (hạ xong tinh anh)
func die_down(secs := 3.0) -> void:
	fierce = false
	hand_over()
	thrown = 0
	set_physics_process(false)
	remove_from_group("sand_storm")
	var f := SandTravel.foxy_of(get_tree())
	if f:
		_calm(f, 1.0)
		_tilt(f, Vector3.ZERO, 1.0)
	if secs <= 0.0:
		_gone()
		return
	for w in _weeds:
		(w[0] as Node).queue_free()
	_weeds.clear()
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		for m in _mats:
			m.set_shader_parameter("strength", k), 1.0, 0.0, secs)
	tw.tween_callback(_gone)


func _gone() -> void:
	set_process(false)
	for c in get_children():
		if c is Node3D:
			c.visible = false


func wind_dir() -> Vector3:
	var w := global_transform.basis.z
	w.y = 0.0
	return w.normalized()


func _physics_process(delta: float) -> void:
	if not calm_source.is_empty():
		var src := get_node_or_null(calm_source)
		if src and src.get("is_on") == true:
			die_down(3.5)
			return
	var f := SandTravel.foxy_of(get_tree())
	if f == null:
		return
	if SandTravel.busy or (f.cinematic_lock and not blowing):
		_lean = Vector3.ZERO       # người khác đang điều khiển thân Foxy
		blowing = false
		_calm(f, delta)
		return
	var din := depth_in(f.global_position)
	var level_ok := absf(f.global_position.y - global_position.y) < 12.0
	if blowing:
		if level_ok:
			_blow_step(f, din, delta)
		else:
			blowing = false        # bị đưa đi chỗ khác giữa chừng (DebugStart, hồi sinh)
		return
	if not level_ok or din < 0.8:
		_away += delta
		if _away > forget_time:
			thrown = 0
		time_in = maxf(time_in - delta * 2.0, 0.0)
		if inside:
			inside = false
			if level_ok:
				left.emit(_visit)
		if f.is_on_floor():
			_anchor = f.global_position
		_calm(f, delta)
		return
	if not inside:
		inside = true
		_visit = 0.0
		# rơi thẳng vào giữa bão (hồi sinh, F1…): lối ra là mép gần nhất trên đường về chỗ đứng trước đó
		var dir := _anchor - f.global_position
		dir.y = 0.0
		if dir.length() > 4.0:
			dir = dir.normalized()
			_anchor = f.global_position
			for i in int(size.x):
				if depth_in(_anchor) < 0.5:
					break
				_anchor += dir
		Sfx.play(&"fan_wind_wave", -2.0, 0.05, 0.6)
	time_in += delta
	_visit += delta
	var back := _anchor - f.global_position
	back.y = 0.0
	var out := back.normalized() if back.length() > 0.3 else -wind_dir()
	var limit := patience()
	_away = 0.0
	if time_in >= limit or back.length() > minf(max_depth, size.x * 0.55):
		_start_blow(f, back)
		return
	var k := clampf((time_in - calm_time) / warn_time, 0.0, 1.0) if thrown == 0 else clampf(0.35 + time_in / limit, 0.0, 1.0)
	push_now = lerpf(push_now, lerpf(0.8, 5.0, k), 1.0 - exp(-6.0 * delta))
	if f.velocity.dot(out) < -0.1:
		f.apply_player_slow(lerpf(slow_mult, 0.55, k), 0.15)
	_shove(f, (out * push_now + wind_dir() * 0.6) * delta)
	_brace(f, out, 0.35 + 0.65 * k, delta)
	if Engine.get_physics_frames() % maxi(int(Engine.physics_ticks_per_second * 0.35), 1) == 0:
		f.trigger_screen_shake(0.02 + 0.09 * k, 0.35)


func _start_blow(f: Foxy3D, back: Vector3) -> void:
	blowing = true
	_stuck_t = 0.0
	thrown += 1
	_away = 0.0
	_blow_t = 0.0
	# đưa ra quá mép vài mét, thoát hẳn khỏi đoạn bụi thưa
	_target = _anchor + (back.normalized() if back.length() > 0.3 else -wind_dir()) * 6.0
	Sfx.play(&"fan_wind_wave", 3.0, 0.0, 0.45)
	Sfx.play(&"fan_tornado", -3.0, 0.0, 0.6)
	f.trigger_screen_shake(0.22, 0.6)
	if not fierce and blow_damage > 0:
		f.suppress_hurt_state = true         # cát quất rát chứ không làm khựng
		f.take_dot_damage(blow_damage)
		f.suppress_hurt_state = false
	blow_started.emit(_visit)


## Nhường Foxy cho người khác đưa đi: bão thôi đẩy, coi như Foxy đã ra ngoài
func hand_over() -> void:
	blowing = false
	inside = false
	time_in = 0.0


## Cơn gió thổi Foxy lùi ra: mạnh nhanh trong 0,25 s, tới sát đích thì dịu
func _blow_step(f: Foxy3D, din: float, delta: float) -> void:
	_blow_t += delta
	var back := _target - f.global_position
	back.y = 0.0
	var out := back.normalized()
	push_now = minf(blow_speed * smoothstep(0.0, 0.25, _blow_t), maxf(back.length() * 5.0, 3.0))
	f.apply_player_slow(0.25, 0.15)
	if _shove(f, out * push_now * delta, true):
		_stuck_t += delta
	_brace(f, out, 1.0, delta)
	# đích nằm sau cột / vách: đã ra khỏi bão rồi thì thả Foxy luôn, không ghì mãi vào đó
	if back.length() < 0.6 or _blow_t > 3.5 or (_stuck_t > 0.35 and din < 0.3):
		blowing = false
		inside = false
		time_in = 0.0
		_anchor = f.global_position
		left.emit(maxf(_visit, 1.0))


## Đẩy đi một quãng, gặp vách / dốc thì trượt theo. `round`: đâm thẳng vào cột thì lách vòng qua nó. Trả về true nếu bị chặn
func _shove(f: Foxy3D, motion: Vector3, round := false) -> bool:
	var hit := f.move_and_collide(motion)
	if hit == null:
		return false
	var left_over := hit.get_remainder()
	var along := left_over.slide(hit.get_normal())
	if round and absf(hit.get_normal().y) < 0.5:
		var side := hit.get_normal().cross(Vector3.UP).normalized()
		if side.dot(motion) < 0.0:
			side = -side
		along = side * left_over.length()
	f.move_and_collide(along)
	return true


func _calm(f: Foxy3D, delta: float) -> void:
	push_now = maxf(push_now - 24.0 * delta, 0.0)
	_kick(f, Vector3.ZERO, 0.0)
	if _lean != Vector3.ZERO:
		_tilt(f, Vector3.ZERO, delta)


## Foxy chống gió: ngả người ngược hướng đẩy, cát văng dưới chân theo chiều trượt. `k` 0..1 = gió mạnh cỡ nào
func _brace(f: Foxy3D, out: Vector3, k: float, delta: float) -> void:
	var st: Object = f.fsm.current_state
	var a := lean_max * k
	if st != f.fsm.states.idle and st != f.fsm.states.move:
		a *= 0.35                                    # đang chém / nhảy / lướt: chỉ ngả nhẹ
	elif f.velocity.dot(out) > 0.5:
		a *= 0.25                                    # đang chạy ra theo gió
	else:
		a *= 1.0 + 0.10 * sin(_clock * 9.0) + 0.06 * sin(_clock * 21.0)
	_tilt(f, -out * a, delta)
	_kick(f, out, k if f.is_on_floor() else 0.0)


func _tilt(f: Foxy3D, want: Vector3, delta: float) -> void:
	_lean = _lean.lerp(want, 1.0 - exp(-10.0 * delta))
	if want == Vector3.ZERO and _lean.length() < 0.005:
		_lean = Vector3.ZERO
	# VisualRoot chỉ dùng trục Y để quay mặt → trục X / Z để ngả người
	var d := _lean.rotated(Vector3.UP, -f.visual_root.rotation.y)
	f.visual_root.rotation.x = d.z
	f.visual_root.rotation.z = -d.x


func _kick(f: Foxy3D, out: Vector3, k: float) -> void:
	if _feet == null:
		if k <= 0.0:
			return
		_feet = Node3D.new()
		_feet.top_level = true
		add_child(_feet)
		SandFx.spray(_feet, 90, {"up": Vector2(0.5, 2.2), "out_speed": Vector2(0.2, 1.2), "start_r": 0.4, "g": 9.0, "width": 0.034, "len": 0.008, "alpha": 0.7,
				"col_c": Color(0.76, 0.56, 0.34), "gate": 0.0}, 4)
		SandFx.dust(_feet, 12, {"period": 0.75, "radius": Vector2(0.1, 0.5), "rise": Vector2(0.05, 0.4), "puff": Vector2(0.6, 1.5), "alpha": 0.8, "gate": 0.0}, 4)
	_feet.visible = k > 0.02
	if not _feet.visible:
		return
	_feet.global_position = f.global_position
	SandFx.push(_feet, "gate", k)
	SandFx.push(_feet, "drift", out * 1.2 + wind_dir() * 2.4)
