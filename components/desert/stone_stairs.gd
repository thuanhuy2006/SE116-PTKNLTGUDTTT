@tool
class_name StoneStairs
extends Node3D

## Cầu thang đá nối mặt đất với hầm (khu 4, 27/12/2026). Cố ý khác hẳn hố cát lún: vuông, toàn đá, ĐI BỘ xuống – không bị hút, không rơi.
## Hai đầu là hai node: DOWN trên mặt đất, UP dưới hầm, `partner` trỏ vào nhau → đi được cả hai chiều.
## Gốc node = giữa bậc ngoài cùng (DOWN: ngang mặt đất, bậc chạy xuống phía -Z; UP: chân cầu thang dưới hầm, bậc chạy lên phía -Z).

enum Way { DOWN, UP }

const MESH_DOWN := preload("res://assets/models/desert/remake_kit/stair_down_mesh.res")
const MESH_UP := preload("res://assets/models/desert/remake_kit/stair_up_mesh.res")

@export var way: Way = Way.DOWN
@export var partner: NodePath
## Có rương thì cầu thang bị cát lấp tới khi mở rương: cát rút xuống, lộ bậc đá (cuối khu hầm mái nhà). Trống = đi được ngay
@export var chest: NodePath

const SAND := preload("res://assets/textures/desert/sand_v3.png")

var _heap: MeshInstance3D
var _plug: CollisionShape3D


func _ready() -> void:
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	var mi := MeshInstance3D.new()
	mi.mesh = MESH_DOWN if way == Way.DOWN else MESH_UP
	mi.add_to_group("xray_ignore")
	mi.add_to_group("no_highlight")
	mi.set_meta(&"gen", true)
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_mask = 0
	body.set_meta(&"gen", true)
	add_child(body)
	# mặt dốc trơn thay cho từng bậc (bậc hộp chặn chân Foxy)
	var a := Vector3(0, surface(0.35), 0.35)
	var b := Vector3(0, surface(-_run()), -_run())
	_box(body, Vector3(2.7 if way == Way.DOWN else 3.06, 0.5, a.distance_to(b) + 0.2), (a + b) * 0.5, atan2(b.y - a.y, a.z - b.z), true)
	if way == Way.DOWN:
		for sx: float in [-1.0, 1.0]:
			_box(body, Vector3(0.76, 3.24, 5.9), Vector3(sx * 1.70, -1.28, -2.75))
			_box(body, Vector3(0.98, 1.2, 0.86), Vector3(sx * 1.72, 0.26, 0.46))
		_box(body, Vector3(4.0, 3.3, 0.8), Vector3(0, -1.2, -5.7))
	else:
		for sx: float in [-1.0, 1.0]:
			for i in 4:
				var h := 0.55 + 1.96 * (i + 0.6) / 4.0
				_box(body, Vector3(0.66, h, 0.74), Vector3(sx * 1.85, h * 0.5, -0.36 - 0.74 * i))
		_box(body, Vector3(4.0, 5.0, 0.8), Vector3(0, 2.5, -4.0))
	if not chest.is_empty():
		_bury(body)
		if not Engine.is_editor_hint():
			_watch_chest.call_deferred()         # chờ rương đọc xong file lưu
	if Engine.is_editor_hint():
		set_physics_process(false)


## Đống cát lấp kín các bậc (chỉ dùng cho đầu UP)
func _bury(body: StaticBody3D) -> void:
	const NX := 26
	const NZ := 34
	const Z0 := 2.5
	const Z1 := -3.6
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in NZ + 1:
		for i in NX + 1:
			var u := i / float(NX) * 2.0 - 1.0
			var z := lerpf(Z0, Z1, j / float(NZ))
			var x := u * lerpf(1.46, 3.0, smoothstep(0.1, 1.1, z))          # trong lòng thang bó giữa hai tay vịn, ra ngoài xòe thành quạt
			var n := noise.get_noise_2d(x * 1.3, z * 1.3)
			var n2 := noise.get_noise_2d(x * 4.0 + 30.0, z * 4.0)
			# cát từ cửa đổ xuống: dày nhất ở cửa, mỏng dần, hai mép vơi đi để hở bậc đá
			var bed := surface(z) - 0.05
			var thick := lerpf(0.42, 2.0, smoothstep(-1.2, -3.2, z)) + 0.42 * n - (0.62 + 0.5 * n) * pow(absf(u), 2.4)
			var y := bed + thick + 0.05 * n2
			if z > 0.0:                                 # quạt cát dưới chân thang
				var r := Vector2(x / (2.3 + 0.9 * n), z / (1.75 + 0.8 * n)).length()
				y = lerpf(y, 0.62 * (1.0 - r) - 0.03 + 0.04 * n2, smoothstep(0.0, 0.5, z))
				if absf(x) > 1.4 and z < 0.75:            # vướng trụ tay vịn thì thấp xuống
					y = minf(y, 0.16)
			st.set_uv(Vector2(x, z))
			st.set_color(Color.WHITE * (0.93 + 0.22 * n + 0.10 * n2))
			st.add_vertex(Vector3(x, y, z))
	for j in NZ:
		for i in NX:
			var a := j * (NX + 1) + i
			for q: int in [a, a + NX + 1, a + 1, a + 1, a + NX + 1, a + NX + 2]:
				st.add_index(q)
	st.generate_normals()
	_heap = MeshInstance3D.new()
	_heap.mesh = st.commit()
	_heap.material_override = warm_materials()[0]
	_heap.add_to_group("xray_ignore")
	_heap.add_to_group("no_highlight")
	_heap.set_meta(&"gen", true)
	add_child(_heap)
	_box(body, Vector3(3.06, 4.0, 3.6), Vector3(0, 2.0, -1.75))
	_plug = body.get_child(-1)


static func warm_materials() -> Array[Material]:
	var m := StandardMaterial3D.new()
	m.albedo_texture = SAND
	m.albedo_color = Color(1.0, 0.72, 0.46)
	m.vertex_color_use_as_albedo = true
	m.uv1_scale = Vector3.ONE * 0.4
	m.roughness = 1.0
	return [m]


func _watch_chest() -> void:
	var box := get_node_or_null(chest) as TreasureChest
	if box == null or box.is_open:
		_plug.disabled = true
		_heap.queue_free()
		return
	box.opened.connect(_unbury.bind(box))


## Rương mở: nguyên liệu tự bay vào Foxy, cát lấp cầu thang rút xuống
func _unbury(box: TreasureChest) -> void:
	await get_tree().create_timer(0.35).timeout
	for n in get_tree().get_nodes_in_group("amber_pickup"):
		if (n as Node3D).global_position.distance_to(box.global_position) < 5.0:
			n.set("magnet", true)
	SandFx.puff(self, to_global(Vector3(0, 0.5, 0.9)), 1.5, 14)
	AudioManager.play_sfx_3d(&"sand_burst", global_position, -4.0, 0.0, 0.7)
	var tw := create_tween()
	tw.tween_property(_heap, "position:y", -3.6, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_callback(func() -> void: _plug.disabled = true).set_delay(1.25)
	tw.tween_callback(_heap.queue_free)


func _run() -> float:
	return 5.2 if way == Way.DOWN else 2.94


## Độ cao mặt bậc tại z (cục bộ)
func surface(z: float) -> float:
	var k := clampf(-z / _run(), 0.0, 1.0)
	return 0.05 + k * (-2.4 if way == Way.DOWN else 1.96)


func _box(body: StaticBody3D, size: Vector3, at: Vector3, tilt := 0.0, top := false) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.rotation.x = tilt
	cs.position = at - (cs.basis.y * size.y * 0.5 if top else Vector3.ZERO)
	body.add_child(cs)


## Đi tới gần cửa là sang đầu bên kia
func _physics_process(_delta: float) -> void:
	if SandTravel.busy:
		return
	var f := SandTravel.foxy_of(get_tree())
	if f == null or f.cinematic_lock:
		return
	var p := to_local(f.global_position)
	if absf(p.x) > 1.4 or p.z > (-2.9 if way == Way.DOWN else -1.9) or p.z < -6.0 or absf(p.y - surface(p.z)) > 0.9:
		return
	var to := get_node_or_null(partner) as StoneStairs
	if to:
		SandTravel.walk_between(f, self, to)


## Điểm trên trục cầu thang tại z (thế giới)
func spot(z: float) -> Vector3:
	return to_global(Vector3(0, surface(z), z))
