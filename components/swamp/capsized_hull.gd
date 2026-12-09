@tool
class_name CapsizedHull
extends StaticBody3D

## Xác thuyền lớn lật úp trên bãi bùn (khu ẩn cần Búa): thân dài `length` (trục z), rộng `width`, cao `height`; đáy
## thuyền (lườn) quay lên trời, đầu kín ở −z, đầu +z là lỗ thủng bị ván dày bịt (`plank` – WeaponObstacle BOULDER ẩn
## giữ va chạm). Ván vỡ (`is_on`) → ván bay mất, chui vào lòng thuyền. Gốc node ở tâm mặt đất.

@export var length := 10.0:
	set(v):
		length = v
		_rebuild()
@export var width := 4.4:
	set(v):
		width = v
		_rebuild()
@export var height := 2.8:
	set(v):
		height = v
		_rebuild()
@export var plank: NodePath

var _planks: Node3D
var _open := false


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rebuild()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _open or _planks == null:
		return
	var p := get_node_or_null(plank)
	if p and bool(p.get("is_on")):
		_open = true
		var tw := create_tween()
		tw.tween_property(_planks, "position", _planks.position + Vector3(0, 1.0, 2.5), 0.4)
		tw.parallel().tween_property(_planks, "rotation:x", 1.2, 0.4)
		tw.tween_callback(_planks.hide)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for ch in get_children():
		if ch.has_meta("gen"):
			remove_child(ch)
			ch.free()
	var wood := _mat(Color(0.42, 0.33, 0.24))
	var dark := _mat(Color(0.28, 0.22, 0.16))
	var t := 0.3
	# mạn hai bên + lườn trên + đầu kín
	_box(Vector3(t, height, length), Vector3(-width * 0.5 + t * 0.5, height * 0.5, 0), wood, Vector3(0, 0, -0.12))
	_box(Vector3(t, height, length), Vector3(width * 0.5 - t * 0.5, height * 0.5, 0), wood, Vector3(0, 0, 0.12))
	_box(Vector3(width + 0.4, t, length), Vector3(0, height, 0), wood, Vector3.ZERO)
	_box(Vector3(0.5, 0.5, length + 0.6), Vector3(0, height + 0.35, 0), dark, Vector3.ZERO)
	_box(Vector3(width, height, t), Vector3(0, height * 0.5, -length * 0.5), wood, Vector3.ZERO)
	for k in int(length / 1.4):
		_box(Vector3(width + 0.5, 0.12, 0.16), Vector3(0, height + 0.18, -length * 0.5 + 0.7 + k * 1.4), dark, Vector3.ZERO, false)
	# ván bịt lỗ thủng (hình – va chạm do WeaponObstacle giữ)
	_planks = Node3D.new()
	_planks.set_meta("gen", true)
	_planks.position = Vector3(0, 0, length * 0.5)
	add_child(_planks)
	for k in 4:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(width - 0.5, 0.55, 0.22)
		m.mesh = b
		m.material_override = dark if k % 2 else wood
		m.position = Vector3(0, 0.35 + k * 0.62, 0)
		m.rotation.z = 0.05 * (k - 1.5)
		_planks.add_child(m)
	if _open:
		_planks.hide()


func _box(sz: Vector3, pos: Vector3, m: Material, rot: Vector3, col := true) -> void:
	var mi := MeshInstance3D.new()
	mi.set_meta("gen", true)
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	if col:
		var cs := CollisionShape3D.new()
		cs.set_meta("gen", true)
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		cs.position = pos
		cs.rotation = rot
		add_child(cs)


func _mat(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tree_bark_painted.png") as Texture2D
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.5
	m.albedo_color = tint
	m.roughness = 0.95
	return m
