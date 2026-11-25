@tool
class_name SluiceYard
extends StaticBody3D

## Cống đá ngầm (bãi bùn tây): sân tường đá `size` (x, z) cao `wall_h` m, cửa song sắt (`Portcullis`) giữa tường nam.
## Nằm ở bậc 0 – chỉ khô khi nước Thấp. Cửa khóa tới khi nhặt chìa khóa cống (GaugeGear gọi `unlock()`) → cửa kéo
## lên, lia camera. Bên trong để ấn / rương (builder đặt). Gốc node ở tâm sân, mặt đất.

@export var size := Vector2(9, 11)
@export var wall_h := 3.6
@export var gate_w := 2.6

var unlocked := false
var _gate: Node3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_build()


func unlock() -> void:
	if unlocked:
		return
	unlocked = true
	if _gate and _gate.has_method("open"):
		_gate.call("open", true)


func is_open() -> bool:
	return unlocked


func _build() -> void:
	for ch in get_children():
		if ch.has_meta("gen"):
			remove_child(ch)
			ch.free()
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.4, 0.42, 0.38)
	var tex := load("res://assets/textures/cliff_rock.png") as Texture2D
	if tex:
		stone.albedo_texture = tex
		stone.uv1_triplanar = true
		stone.uv1_scale = Vector3.ONE * 0.4
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color(0.3, 0.4, 0.22)
	var t := 0.8
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	_wall(Vector3(size.x + t * 2, wall_h, t), Vector3(0, wall_h * 0.5, -hz - t * 0.5), stone)
	_wall(Vector3(t, wall_h, size.y), Vector3(-hx - t * 0.5, wall_h * 0.5, 0), stone)
	_wall(Vector3(t, wall_h, size.y), Vector3(hx + t * 0.5, wall_h * 0.5, 0), stone)
	var side := (size.x + t * 2 - gate_w) * 0.5
	for sx in [-1.0, 1.0]:
		_wall(Vector3(side, wall_h, t), Vector3(sx * (gate_w * 0.5 + side * 0.5), wall_h * 0.5, hz + t * 0.5), stone)
	# rêu bám vạch nước Thấp → Vừa trên tường (nhắc: chỗ này chìm khi nước Vừa)
	_wall(Vector3(size.x + t * 2 + 0.05, 0.25, t + 0.05), Vector3(0, 1.55, -hz - t * 0.5), moss, false)
	# xà đá trên cửa
	_wall(Vector3(gate_w + 1.2, 0.6, t + 0.2), Vector3(0, wall_h + 0.3, hz + t * 0.5), stone)
	_gate = Portcullis.new()
	_gate.set_meta("gen", true)
	_gate.set("width", gate_w)
	_gate.set("height", wall_h)
	_gate.position = Vector3(0, 0, hz + t * 0.5)
	add_child(_gate)


func _wall(sz: Vector3, pos: Vector3, m: Material, col := true) -> void:
	var mi := MeshInstance3D.new()
	mi.set_meta("gen", true)
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	if col:
		var cs := CollisionShape3D.new()
		cs.set_meta("gen", true)
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		cs.position = pos
		add_child(cs)
