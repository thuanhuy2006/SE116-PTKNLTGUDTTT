@tool
class_name WaterTower
extends StaticBody3D

## Tháp điều thủy giữa Làng: cột đá cao có **thước mực nước** – 3 vạch màu theo mức (Thấp nâu bùn · Vừa xanh lá ·
## Cao xanh nước, `LEVEL_COLORS`) và phao sáng chạy lên / xuống theo mặt nước thật (`ctrl.water_y()`), bánh xe gỗ trên
## đỉnh quay khi nước đổi. Hai cần gạt `WaterLever` (▼ hạ / ▲ dâng) đặt hai bên chân tháp (builder đặt riêng).
## Cùng bộ màu với các cọc đo nước `WaterStake` rải trong map. Gốc node ở chân tháp.

const LEVEL_COLORS := [Color(0.62, 0.42, 0.24), Color(0.38, 0.72, 0.32), Color(0.3, 0.62, 0.95)]
const MARK_Y := [1.6, 3.0, 4.4]

@export var ctrl: NodePath
@export var height := 6.0:
	set(v):
		height = v
		_rebuild()

var _float: MeshInstance3D
var _wheel: Node3D
var _last_y := 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rebuild()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var c := get_node_or_null(ctrl)
	if c == null or _float == null:
		return
	var levels: Array = c.get("levels")
	var wy := float(c.call("water_y"))
	# nội suy vị trí phao giữa các vạch theo mực nước thật
	var y := MARK_Y[0]
	for i in range(levels.size() - 1):
		var a := float(levels[i])
		var b := float(levels[i + 1])
		if wy >= a and wy <= b:
			y = lerpf(MARK_Y[i], MARK_Y[i + 1], (wy - a) / maxf(b - a, 0.001))
		elif wy > b:
			y = MARK_Y[i + 1]
	_float.position.y = y
	if _wheel:
		_wheel.rotation.z += (wy - _last_y) * 1.6
	_last_y = wy
	var idx := int(c.get("index"))
	var m := _float.material_override as StandardMaterial3D
	var col: Color = LEVEL_COLORS[clampi(idx, 0, 2)]
	m.albedo_color = col
	m.emission = col


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for ch in get_children():
		if ch.has_meta("gen"):
			remove_child(ch)
			ch.free()
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.5, 0.45)
	var tex := load("res://assets/textures/cliff_rock.png") as Texture2D
	if tex:
		stone.albedo_texture = tex
		stone.uv1_triplanar = true
		stone.uv1_scale = Vector3.ONE * 0.4
	var cs := CollisionShape3D.new()
	cs.set_meta("gen", true)
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.2, height, 1.6)
	cs.shape = bs
	cs.position.y = height * 0.5
	add_child(cs)
	_m(_box(Vector3(2.6, 0.6, 2.0)), Vector3(0, 0.3, 0), stone)
	_m(_box(Vector3(2.0, height - 0.6, 1.4)), Vector3(0, height * 0.5 + 0.3, 0), stone)
	_m(_box(Vector3(2.5, 0.4, 1.9)), Vector3(0, height + 0.2, 0), stone)
	# rãnh thước trên mặt nam + 3 vạch màu
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.15, 0.17, 0.15)
	_m(_box(Vector3(0.5, MARK_Y[2] - MARK_Y[0] + 0.6, 0.06)), Vector3(0, (MARK_Y[0] + MARK_Y[2]) * 0.5, 0.72), dark)
	for i in 3:
		var mm := StandardMaterial3D.new()
		mm.albedo_color = LEVEL_COLORS[i]
		mm.emission_enabled = true
		mm.emission = LEVEL_COLORS[i]
		mm.emission_energy_multiplier = 0.6
		_m(_box(Vector3(1.9, 0.16, 0.1)), Vector3(0, MARK_Y[i], 0.73), mm)
	# phao sáng
	_float = MeshInstance3D.new()
	_float.set_meta("gen", true)
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.5
	_float.mesh = sm
	var fm := StandardMaterial3D.new()
	fm.emission_enabled = true
	fm.emission_energy_multiplier = 1.6
	fm.albedo_color = LEVEL_COLORS[1]
	fm.emission = LEVEL_COLORS[1]
	_float.material_override = fm
	_float.position = Vector3(0, MARK_Y[1], 0.85)
	add_child(_float)
	# bánh xe gỗ trên đỉnh
	_wheel = Node3D.new()
	_wheel.set_meta("gen", true)
	_wheel.position = Vector3(0, height + 1.3, 0)
	add_child(_wheel)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.33, 0.22)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	rim.mesh = tm
	rim.material_override = wood
	rim.rotation.x = PI * 0.5
	_wheel.add_child(rim)
	for k in 6:
		var sp := MeshInstance3D.new()
		sp.mesh = _box(Vector3(0.1, 1.9, 0.1))
		sp.material_override = wood
		sp.rotation.z = k * PI / 6.0
		_wheel.add_child(sp)


func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b


func _m(m: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.set_meta("gen", true)
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi
