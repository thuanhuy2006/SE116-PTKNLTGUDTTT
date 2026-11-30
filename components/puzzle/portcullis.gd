@tool
class_name Portcullis
extends Node3D

## Cửa song sắt (khu ẩn H2 – chân tháp canh): lưới song sắt chắn ô cửa rộng `width`, cao `height` (gốc node = giữa
## chân cửa, mặt cửa vuông góc trục Z cục bộ). `open(announce)` → kéo lưới lên `height` trong `open_time` giây
## (xích cuốn lên trên đầu cửa), tắt va chạm khi lưới qua đầu Foxy; `announce` thì lia camera tới cửa.
## `is_open` cho test / câu đố khác. Hình dựng lúc `_ready` (không lưu vào scene).

@export var width := 2.2
@export var height := 3.0
@export var open_time := 1.3

var is_open := false
var _grid: Node3D
var _body: StaticBody3D
var _shape: CollisionShape3D
var _chains: Array[MeshInstance3D] = []


func _ready() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_chains.clear()
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.22, 0.22, 0.25)
	iron.metallic = 0.7
	iron.roughness = 0.45
	var rust := StandardMaterial3D.new()
	rust.albedo_color = Color(0.36, 0.24, 0.17)
	rust.metallic = 0.4
	_grid = Node3D.new()
	_grid.name = "Grid"
	add_child(_grid)
	# song đứng (đầu nhọn chạm đất) + 3 thanh ngang
	var n := int(round(width / 0.32))
	for i in n + 1:
		var x := -width * 0.5 + width * float(i) / n
		var bar := _box(Vector3(0.09, height, 0.09), iron)
		bar.position = Vector3(x, height * 0.5 + 0.12, 0)
		_grid.add_child(bar)
		var tip := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.14, 0.2, 0.09)
		tip.mesh = pm
		tip.material_override = iron
		tip.rotation.z = PI
		tip.position = Vector3(x, 0.05, 0)
		_grid.add_child(tip)
	for y in [0.55, height * 0.5 + 0.1, height - 0.15]:
		var cross := _box(Vector3(width + 0.12, 0.12, 0.14), rust)
		cross.position = Vector3(0, y, 0)
		_grid.add_child(cross)
	# xích hai bên (thu ngắn khi lưới kéo lên)
	for s in [-1, 1]:
		var ch := _box(Vector3(0.06, 1.0, 0.06), iron)
		add_child(ch)
		_chains.append(ch)
	_body = StaticBody3D.new()
	_body.name = "Body"
	add_child(_body)
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, height, 0.4)
	_shape.shape = bs
	_shape.position = Vector3(0, height * 0.5, 0)
	_body.add_child(_shape)
	_apply(1.0 if is_open else 0.0)


func open(announce := false) -> void:
	if is_open:
		return
	is_open = true
	if Engine.is_editor_hint() or not is_inside_tree():
		_apply(1.0)
		return
	Sfx.play_3d(&"lever_gate", global_position, -0.5, 0.05)
	if announce:
		CameraFocus.show(self, global_position + Vector3(0, 1.2, 0), 1.6)
	var tw := create_tween()
	tw.tween_method(_apply, 0.0, 1.0, open_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## k: 0 đóng → 1 mở hẳn
func _apply(k: float) -> void:
	if _grid == null:
		return
	_grid.position.y = height * k
	var top := height + 0.6
	for i in _chains.size():
		var c := _chains[i]
		var x := (i * 2 - 1) * (width * 0.5 - 0.05)
		var bottom := height - 0.15 + height * k
		var len := maxf(0.05, top + 0.8 - bottom)
		c.position = Vector3(x, bottom + len * 0.5, -0.12)
		c.scale = Vector3(1, len, 1)
		c.visible = len > 0.1
	# lưới qua khỏi đầu Foxy (~2 m) thì không chắn nữa
	if _shape:
		_shape.disabled = k > 0.6


static func _box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	return mi
