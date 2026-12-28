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
	_box(body, Vector3(2.7, 0.5, a.distance_to(b) + 0.2), (a + b) * 0.5, atan2(b.y - a.y, a.z - b.z), true)
	if way == Way.DOWN:
		for sx: float in [-1.0, 1.0]:
			_box(body, Vector3(0.76, 3.24, 5.9), Vector3(sx * 1.70, -1.28, -2.75))
			_box(body, Vector3(0.98, 1.2, 0.86), Vector3(sx * 1.72, 0.26, 0.46))
		_box(body, Vector3(4.0, 3.3, 0.8), Vector3(0, -1.2, -5.7))
	else:
		for sx: float in [-1.0, 1.0]:
			for i in 4:
				var h := 0.55 + 1.96 * (i + 0.6) / 4.0
				_box(body, Vector3(0.66, h, 0.74), Vector3(sx * 1.66, h * 0.5, -0.36 - 0.74 * i))
		_box(body, Vector3(4.0, 5.0, 0.8), Vector3(0, 2.5, -4.0))
	if Engine.is_editor_hint():
		set_physics_process(false)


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
