@tool
class_name SandFalls
extends Node3D

## Vách đá có cát tràn (khu hầm cuối, 31/12/2026 – thay hai con Nhân Sư đứng quạt sóng). Lúc nghỉ mỗi dòng chỉ rỉ mỏng; tới lượt thì chảy dày
## dần → cát ứ ở trên → cả khối đổ xuống, tràn về phía nam qua khoảng trống giữa hai mái nhà. Đứng trên mái luôn an toàn; đang nhảy qua
## mà cát tới thì bị cuốn xuống cát lún (`sea.take`), không mất máu.
## Gốc node = chân vách, ngang mặt cát. Hình vách: `fall_cliff()` trong build_remake_kit.py.

signal poured(lane: int)

const POUR := preload("res://assets/shaders/desert_sand_pour.gdshader")
const SLOPE := preload("res://assets/shaders/desert_sand_slope.gdshader")
const CLIFF := preload("res://assets/shaders/desert_fall_cliff.gdshader")
const ROCK := preload("res://assets/textures/cliff_rock.png")
const SAND := preload("res://assets/textures/desert/sand_v3.png")
const NOISE := preload("res://assets/textures/desert/ruin_noise.png")
const CLIFFS := {"fall_cliff_2": preload("res://assets/models/desert/remake_kit/fall_cliff_2_mesh.res"),
		"fall_cliff_3": preload("res://assets/models/desert/remake_kit/fall_cliff_3_mesh.res")}

## Đường cát chảy theo mặt cắt nam–bắc (z, cao): từ mặt vách xuống chân. Giống PT của desert_sand_pour và FALL_PATH của bộ dựng Blender
const PATH: Array[Vector2] = [Vector2(-8.6, 8.5), Vector2(-5.2, 8.1), Vector2(-4.4, 7.2), Vector2(-3.5, 5.8), Vector2(-2.7, 4.45), Vector2(-1.9, 3.35),
		Vector2(-1.1, 2.35), Vector2(-0.3, 1.45), Vector2(0.7, 0.62), Vector2(1.8, 0.12), Vector2(4.4, -0.10)]
const THICKEN := 0.8                 # dòng sắp đổ chảy dày dần
const SWELL := 0.8                   # cát ứ ra ở trên
const WARN := THICKEN + SWELL
const RUN := 0.5                     # lăn xuống sườn: nhanh dần
const HEAD0 := -1.9
const HEAD1 := 1.6                   # mũi cát ở đây (m, trước chân vách) khi tới chân dốc
const HIT := Vector2(-3.0, 1.0)      # đoạn cát dày cuốn được Foxy, so với mũi

@export_enum("fall_cliff_2", "fall_cliff_3") var cliff := "fall_cliff_2"
## Từng dòng: x · bề rộng · nhô ra phía nam (m) · đổ chậm bao nhiêu giây sau dòng đầu
@export var lanes: PackedVector4Array
## Giây giữa hai lần đổ của cùng một dòng
@export var period := 4.0
## Tốc độ cát chạy qua khe (m/s)
@export var speed := 9.0
@export var sea: NodePath
## Foxy cách vách trong khoảng này (theo x) thì cát mới đổ
@export var wake := 26.0
## Khối đá chắn không cho nhảy lên vách: x trái, x phải (so với gốc)
@export var block := Vector2(-6.0, 5.0)

var pours := 0
var _t := 0.0
var _lanes: Array[Dictionary] = []

static var _slope_mesh: ArrayMesh
static var _strip: ArrayMesh
static var _cliff_mat: ShaderMaterial


static func height_at(z: float) -> float:
	var y := PATH[0].y
	for i in PATH.size() - 1:
		var t := clampf((z - PATH[i].x) / (PATH[i + 1].x - PATH[i].x), 0.0, 1.0)
		y += (PATH[i + 1].y - PATH[i].y) * lerpf(t, smoothstep(0.0, 1.0, t), 0.6)
	return y


func _ready() -> void:
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	_lanes.clear()
	if _cliff_mat == null:
		_cliff_mat = ShaderMaterial.new()
		_cliff_mat.shader = CLIFF
		for q in [["rock_tex", ROCK], ["sand_tex", SAND], ["noise_tex", NOISE]]:
			_cliff_mat.set_shader_parameter(q[0], q[1])
	_mesh(self, CLIFFS[cliff], _cliff_mat)
	var wall := StaticBody3D.new()
	wall.collision_mask = 0
	wall.add_to_group("bullet_pass_through")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(block.y - block.x, 14.0, 10.0)
	cs.shape = box
	cs.position = Vector3((block.x + block.y) * 0.5, 6.0, -4.8)
	wall.add_child(cs)
	_gen(self, wall)
	for l in lanes:
		_lanes.append(_make_lane(l))
	set_physics_process(not Engine.is_editor_hint())


func _gen(parent: Node, n: Node) -> void:
	n.set_meta(&"gen", true)
	parent.add_child(n)


func _mesh(parent: Node, m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for g in ["xray_ignore", "no_highlight", "no_hit_flash"]:
		mi.add_to_group(g)
	_gen(parent, mi)
	return mi


func _make_lane(l: Vector4) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(l.x, 0.0, l.z)
	_gen(self, root)
	var sm := ShaderMaterial.new()
	sm.shader = SLOPE
	sm.set_shader_parameter("sand_tex", SAND)
	sm.set_shader_parameter("puff_tex", NOISE)
	sm.set_shader_parameter("flow", 0.1)
	_mesh(root, _slope(), sm).scale.x = l.y
	var mats: Array[ShaderMaterial] = []
	var body := Node3D.new()
	body.visible = false
	_gen(root, body)
	var w := lerpf(1.0, l.y, 0.4)                     # tới khe thì dòng nào cũng phủ gần kín
	for q in [[1.9, 2.05 * w, 10.0, 0.0], [1.35, 1.45 * w, 8.0, 0.57]]:
		var m := ShaderMaterial.new()
		m.shader = POUR
		m.render_priority = 1 + mats.size()
		m.set_shader_parameter("puff_tex", NOISE)
		for p in [["high", q[0]], ["wide", q[1]], ["back", q[2]], ["seed", q[3] + l.x * 0.13], ["dens", 1.25]]:
			m.set_shader_parameter(p[0], p[1])
		_mesh(body, _strip_mesh(), m).custom_aabb = AABB(Vector3(-4, -1, -9), Vector3(8, 13, 32))
		mats.append(m)
	var bits := Node3D.new()                          # bụi và cục cát bay theo mũi
	_gen(body, bits)
	var tint := Color(0.92, 0.84, 0.76)
	for q in [[14, 0.55, Vector3(0, 0.5, -0.6), 1.3, 0.55], [12, 0.8, Vector3(0, 0.2, -2.2), 1.7, 0.42]]:
		var d := SandFx.dust(bits, q[0], {"loop": true, "period": q[1], "radius": Vector2(0.2, 1.35), "rise": Vector2(0.0, 0.9), "puff": Vector2(0.6, 1.25) * float(q[3]),
				"alpha": q[4], "drift": Vector3(0, 0, -3.5), "tint": tint}, 5)
		d.position = q[2]
	SandFx._clods(bits, 16, {"size": Vector2(0.04, 0.12), "up": Vector2(1.6, 4.2), "out_speed": Vector2(0.4, 2.2), "start_r": 1.0})
	return {"at": l, "slope": sm, "body": body, "mats": mats, "bits": bits, "run": l.x, "p": -1.0, "flow": 0.1}


## Mặt cát phủ theo sườn vách, xòe ra ở chân. UV.y = mét dọc dòng
static func _slope() -> ArrayMesh:
	if _slope_mesh:
		return _slope_mesh
	const NX := 12
	const NZ := 52
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s := 0.0
	var last := Vector2(PATH[0].x, height_at(PATH[0].x))
	for b in NZ + 1:
		var z := lerpf(PATH[0].x, 4.8, float(b) / NZ)
		var y := height_at(z)
		s += last.distance_to(Vector2(z, y))
		last = Vector2(z, y)
		var w := lerpf(1.45, 1.75, smoothstep(-2.0, 1.2, z)) + 0.9 * smoothstep(1.2, 4.0, z)
		for a in NX + 1:
			var u := 2.0 * a / NX - 1.0
			st.set_uv(Vector2(float(a) / NX, s))
			st.add_vertex(Vector3(u * w, y + 0.02 + 0.22 * u * u * smoothstep(2.0, 0.4, z) + 0.10 * (1.0 - u * u) * smoothstep(0.5, 2.0, z), z))
	for b in NZ:
		for a in NX:
			var i := b * (NX + 1) + a
			for t in [i, i + NX + 1, i + 1, i + 1, i + NX + 1, i + NX + 2]:
				st.add_index(t)
	st.generate_normals()
	_slope_mesh = st.commit()
	return _slope_mesh


## Lưới phẳng 0..1, shader tự uốn thành khối cát
static func _strip_mesh() -> ArrayMesh:
	if _strip:
		return _strip
	const NX := 16
	const NZ := 36
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in NZ + 1:
		for a in NX + 1:
			st.set_uv(Vector2(float(a) / NX, float(b) / NZ))
			st.add_vertex(Vector3(float(a) / NX, 0.0, float(b) / NZ))
	for b in NZ:
		for a in NX:
			var i := b * (NX + 1) + a
			for t in [i, i + 1, i + NX + 1, i + 1, i + NX + 2, i + NX + 1]:
				st.add_index(t)
	_strip = st.commit()
	return _strip


## Pha 0..period của dòng `i`; âm = chưa tới lượt lần đầu. Dòng lùi sau đổ sớm hơn để các dòng tới khe đúng nhịp
func _phase(i: int) -> float:
	var l := lanes[i]
	var t := _t - l.w - (l.z + 2.0) / speed
	return fposmod(t, period) if t >= 0.0 else t


func _head(k: float) -> float:
	if k < RUN:                                       # nhanh dần đều, tới chân dốc thì vừa đúng `speed`
		var v0 := 2.0 * (HEAD1 - HEAD0) / RUN - speed
		return HEAD0 + v0 * k + (speed - v0) * k * k / (2.0 * RUN)
	return HEAD1 + speed * (k - RUN)


## Thời gian (giây) tới lúc cát chạm z (thế giới) ở dòng `i`, 0 = đang ở đó; dùng cho bot thử
func next_hit(i: int, z: float) -> float:
	var p := _phase(i)
	var a := WARN + RUN + (z - global_position.z - lanes[i].z - HEAD1 - HIT.y) / speed
	if p < a:
		return a - p
	if p < a + (HIT.y - HIT.x) / speed:
		return 0.0
	return period - p + a


func _physics_process(delta: float) -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f == null or absf(f.global_position.x - global_position.x) > wake or absf(f.global_position.y - global_position.y) > 20.0:
		return
	_t += delta
	for i in _lanes.size():
		_update(i, f, delta)


func _update(i: int, f: Foxy3D, delta: float) -> void:
	var o := _lanes[i]
	var p := _phase(i)
	var last: float = o.p
	o.p = p
	var k := p - WARN
	var flow := 0.1
	var head := 0.0
	var power := 0.0
	var gate := 0.0
	var at := global_position + Vector3(lanes[i].x, 0.0, lanes[i].z)
	if p >= 0.0 and p < THICKEN:
		flow = lerpf(0.1, 0.55, p / THICKEN)
	elif p >= THICKEN and k < 0.0:
		var t := (p - THICKEN) / SWELL
		flow = lerpf(0.55, 0.95, t)
		head = lerpf(-3.2, HEAD0, t) + 0.10 * sin(p * 26.0) * (1.0 - t)
		power = 0.35 + 0.08 * sin(p * 31.0)
		gate = smoothstep(0.0, 0.3, t)
		if last < THICKEN:
			Sfx.play_3d(&"sand_burst", at, -13.0, 0.05, 0.6)
	elif k >= 0.0:
		flow = lerpf(1.0, 0.1, smoothstep(RUN, 1.3, k))
		head = _head(k)
		power = 1.0
		gate = smoothstep(18.0, 12.5, head)
		if last < WARN and last >= 0.0:
			pours += 1
			poured.emit(i)
			Sfx.play_3d(&"sand_burst", at, -4.0, 0.05, 0.8)
			Sfx.play_3d(&"fan_wind_wave", at, -9.0, 0.05, 0.6)
		if last < WARN + RUN and k >= RUN and k < RUN + 0.2:          # đập xuống chân dốc
			for x in [-1.0, 1.0]:
				SandFx.puff(get_parent(), at + Vector3(x, 0.35, 1.9), 1.3, 16)
	o.run += (1.6 + 5.4 * flow) * delta
	var sm: ShaderMaterial = o.slope
	sm.set_shader_parameter("run", o.run)
	if flow != o.flow:
		o.flow = flow
		sm.set_shader_parameter("flow", flow)
	var body: Node3D = o.body
	body.visible = gate > 0.01
	if not body.visible:
		return
	var tail := -maxf(minf(head + 4.0, 9.5 - maxf(head - 6.0, 0.0) * 0.5), 3.0)
	for m: ShaderMaterial in o.mats:
		m.set_shader_parameter("head", head)
		m.set_shader_parameter("power", power)
		m.set_shader_parameter("gate", gate)
		m.set_shader_parameter("tail", tail)
	var bits: Node3D = o.bits
	bits.position = Vector3(0.0, 0.5 + height_at(head - 0.4), head - 0.4)
	bits.visible = gate > 0.2
	if k < RUN or gate < 0.3 or f.is_on_floor() or SandTravel.busy or f.cinematic_lock:
		return
	var d := f.global_position - at
	if absf(d.x) < 1.5 and d.z - head > HIT.x and d.z - head < HIT.y and d.y < 5.2:
		var s := get_node_or_null(sea) as SandSea
		if s:
			Sfx.play(&"player_hurt", -4.0, 0.03, 1.0)
			f.trigger_screen_shake(0.22, 0.3)
			s.take(f, Vector3(0, 0, 4.0))
