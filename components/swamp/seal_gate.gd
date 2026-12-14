@tool
class_name SealGate
extends StaticBody3D

## Cổng ấn (Đảo Tổ – lối vào màn boss sau này): vòm đá có `seal_count` hốc ấn trên đỉnh và màn sáng tím chắn lối.
## Mỗi ấn trong `seals` (GaugeGear `look` = "seal", có `taken`) được nhặt → hốc tương ứng sáng lên. Đủ hết → màn chắn
## tan, `is_open` + signal `opened`, lia camera. Gốc node ở chân cổng, lối đi theo trục z.

signal opened

@export var seals: Array[NodePath] = []
@export var width := 4.0
@export var seal_count := 3

var is_open := false
var _sockets: Array[StandardMaterial3D] = []
var _barrier: MeshInstance3D
var _block: CollisionShape3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_build()


func taken_count() -> int:
	var n := 0
	for p in seals:
		var s := get_node_or_null(p)
		if s == null or bool(s.get("taken")):
			n += 1
	return n


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or is_open:
		return
	var n := taken_count()
	for i in _sockets.size():
		_sockets[i].emission_energy_multiplier = 2.0 if i < n else 0.15
	if n >= seals.size() and seals.size() > 0:
		is_open = true
		_block.disabled = true
		Sfx.play_3d(&"weapon_unlock", global_position, 0.5, 0.02)
		Sfx.play_3d(&"lever_gate", global_position, 0.5, 0.04, 0.78)
		var tw := create_tween()
		tw.tween_property(_barrier, "scale", Vector3(1, 0.02, 1), 1.0)
		tw.tween_callback(_barrier.hide)
		get_tree().call_group("hud", "flash_message", "Đủ 3 ấn – Cổng Đảo Tổ đã mở!", 2.6)
		CameraFocus.show(self, global_position + Vector3(0, 2, 0), 1.6)
		opened.emit()


func _build() -> void:
	for ch in get_children():
		if ch.has_meta("gen"):
			remove_child(ch)
			ch.free()
	_sockets.clear()
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.45, 0.46, 0.42)
	var tex := load("res://assets/textures/cliff_rock.png") as Texture2D
	if tex:
		stone.albedo_texture = tex
		stone.uv1_triplanar = true
		stone.uv1_scale = Vector3.ONE * 0.4
	for sx in [-1.0, 1.0]:
		_part(Vector3(1.0, 4.2, 1.2), Vector3(sx * (width * 0.5 + 0.5), 2.1, 0), stone, true)
	_part(Vector3(width + 2.4, 0.9, 1.4), Vector3(0, 4.6, 0), stone, true)
	for i in seal_count:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.4, 0.9)
		m.emission_enabled = true
		m.emission = Color(0.7, 0.5, 1.0)
		m.emission_energy_multiplier = 0.15
		_sockets.append(m)
		var s := MeshInstance3D.new()
		s.set_meta("gen", true)
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.56
		s.mesh = sm
		s.material_override = m
		s.position = Vector3((i - (seal_count - 1) * 0.5) * 1.2, 4.6, 0.72)
		add_child(s)
	_barrier = MeshInstance3D.new()
	_barrier.set_meta("gen", true)
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 4.1, 0.1)
	_barrier.mesh = bm
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lm.albedo_color = Color(0.6, 0.4, 1.0, 0.35)
	_barrier.material_override = lm
	_barrier.position.y = 2.05
	add_child(_barrier)
	_block = CollisionShape3D.new()
	_block.set_meta("gen", true)
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, 4.1, 0.6)
	_block.shape = bs
	_block.position.y = 2.05
	add_child(_block)


func _part(sz: Vector3, pos: Vector3, m: Material, col: bool) -> void:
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
