@tool
class_name WaterGauge
extends StaticBody3D

## Trụ điều thủy: cột đá cổ cao `height` m (gốc node = chân cột) có thước đo 3 vạch mực nước, phao sáng chỉ mực nước
## hiện tại, bánh xe trên đỉnh. Chuyển mực nước chung (`SwampWaterLevel`) qua lại giữa `level_a` ↔ `level_b`
## (mực hiện tại không thuộc 2 mức đó → về `level_a`). Gạt bằng: chém (group `tail_hittable`, cả thân cột nhận đòn
## nên đứng trên gờ cao chém xuống được) hoặc bắn trúng thân cột (`on_shot`; group `gun_target` – Súng tự nhắm trong
## nón ±30°). Vạch của 2 mức trụ điều khiển sáng xanh lơ, vạch còn lại tối. `locked` (thiếu bánh răng): gạt chỉ nảy
## tia lửa + HUD nhắc; `unlock()` lắp bánh răng.

const LEVEL_COLORS := [Color(0.95, 0.75, 0.35), Color(0.45, 0.85, 1.0), Color(0.6, 1.0, 0.7)]

@export var level_a := 0:
	set(v):
		level_a = v
		_rebuild()
@export var level_b := 1:
	set(v):
		level_b = v
		_rebuild()
@export var locked := false:
	set(v):
		locked = v
		_rebuild()
@export var ctrl: NodePath
@export var height := 9.5
@export var radius := 0.75
## y mặt nước của 3 mức (để vẽ vạch) – builder gán theo SwampLayout.WATER_LEVELS
@export var marks: Array = [0.0, 3.5, 7.0]

var _cool := 0.0
var _float: MeshInstance3D
var _wheel: Node3D
var _gear: Node3D
var _spin := 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	if not Engine.is_editor_hint():
		add_to_group("tail_hittable")
		add_to_group("gun_target")
	_rebuild()


func is_aimable() -> bool:
	return true


func aim_cone() -> float:
	return 30.0


func can_highlight() -> bool:
	return true


func highlight_point(from: Vector3) -> Vector3:
	return Vector3(global_position.x, clampf(from.y + 1.0, global_position.y, global_position.y + height), global_position.z)


func on_tail_hit(_attacker_pos: Vector3, _from_echo := false) -> void:
	_operate()


func on_shot(_impact: Vector3) -> void:
	_operate()


func unlock() -> void:
	locked = false
	if _gear:
		_gear.visible = true
		_gear.scale = Vector3.ONE * 0.2
		create_tween().tween_property(_gear, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _operate() -> void:
	if _cool > 0.0:
		return
	_cool = 1.0
	var c := get_node_or_null(ctrl)
	if c == null:
		return
	if locked:
		_spark(Color(1.0, 0.6, 0.3))
		get_tree().call_group("hud", "flash_message", "Trụ điều thủy thiếu bánh răng – không quay được.", 2.2)
		return
	if bool(c.get("moving")):
		return
	var cur := int(c.get("index"))
	var to := level_b if cur == level_a else level_a
	if c.call("set_level", to):
		_spark(LEVEL_COLORS[to])
		var tw := create_tween()
		tw.tween_property(self, "_spin", _spin + (TAU if to > cur else -TAU), float(c.get("move_time")))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_cool = maxf(_cool - delta, 0.0)
	if _wheel:
		_wheel.rotation.y = _spin
	var c := get_node_or_null(ctrl)
	if _float and c:
		var wy: float = c.call("water_y")
		_float.position.y = clampf(wy - global_position.y, 0.2, height - 0.3)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for ch in get_children():
		if ch.has_meta("gen"):
			remove_child(ch)
			ch.free()
	var cs := CollisionShape3D.new()
	cs.set_meta("gen", true)
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	cs.shape = cyl
	cs.position.y = height * 0.5
	add_child(cs)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.48, 0.5, 0.44)
	stone.roughness = 1.0
	var tex := load("res://assets/textures/cliff_rock.png") as Texture2D
	if tex:
		stone.albedo_texture = tex
		stone.uv1_triplanar = true
		stone.uv1_scale = Vector3.ONE * 0.4
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color(0.3, 0.38, 0.2)
	moss.roughness = 1.0
	# thân cột + đế + chóp
	_cyl(Vector3(0, height * 0.5, 0), radius, radius * 1.08, height, stone)
	_cyl(Vector3(0, 0.3, 0), radius * 1.5, radius * 1.7, 0.6, moss)
	_cyl(Vector3(0, height + 0.15, 0), radius * 1.35, radius * 1.2, 0.3, stone)
	# vạch 3 mức nước (y tuyệt đối → cục bộ)
	for i in marks.size():
		var y := float(marks[i]) - global_position.y
		if y < 0.1 or y > height:
			continue
		var on := i == level_a or i == level_b
		var m := StandardMaterial3D.new()
		m.albedo_color = LEVEL_COLORS[i] if on else Color(0.25, 0.25, 0.22)
		if on:
			m.emission_enabled = true
			m.emission = LEVEL_COLORS[i]
			m.emission_energy_multiplier = 1.2
		_cyl(Vector3(0, y, 0), radius * 1.12, radius * 1.12, 0.16, m)
	# phao chỉ mực nước hiện tại
	_float = MeshInstance3D.new()
	_float.set_meta("gen", true)
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 1.15
	tm.outer_radius = radius * 1.45
	_float.mesh = tm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.85, 0.95, 1.0)
	fm.emission_enabled = true
	fm.emission = Color(0.6, 0.9, 1.0)
	fm.emission_energy_multiplier = 1.5
	_float.material_override = fm
	add_child(_float)
	# bánh xe trên đỉnh (xoay khi đổi mực nước) + ổ bánh răng
	_wheel = Node3D.new()
	_wheel.set_meta("gen", true)
	_wheel.position.y = height + 0.55
	add_child(_wheel)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.2)
	for k in 4:
		var spoke := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(radius * 3.2, 0.14, 0.18)
		spoke.mesh = bm
		spoke.material_override = wood
		spoke.rotation.y = k * PI / 4.0
		_wheel.add_child(spoke)
	_gear = Node3D.new()
	_gear.set_meta("gen", true)
	_gear.position = Vector3(0, height * 0.72, radius * 1.05)
	add_child(_gear)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.75, 0.62, 0.3)
	gm.metallic = 0.6
	gm.roughness = 0.4
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.45
	dm.bottom_radius = 0.45
	dm.height = 0.14
	disc.mesh = dm
	disc.material_override = gm
	disc.rotation.x = PI * 0.5
	_gear.add_child(disc)
	for k in 8:
		var tooth := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.16, 0.18, 0.14)
		tooth.mesh = tb
		tooth.material_override = gm
		var a := k * TAU / 8.0
		tooth.position = Vector3(cos(a) * 0.52, sin(a) * 0.52, 0)
		tooth.rotation.z = a
		_gear.add_child(tooth)
	_gear.visible = not locked
	# ổ trống khi thiếu bánh răng
	if locked:
		var hole := MeshInstance3D.new()
		hole.set_meta("gen", true)
		var hm := CylinderMesh.new()
		hm.top_radius = 0.5
		hm.bottom_radius = 0.5
		hm.height = 0.06
		hole.mesh = hm
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(0.1, 0.08, 0.06)
		hole.material_override = hmat
		hole.rotation.x = PI * 0.5
		hole.position = _gear.position - Vector3(0, 0, 0.02)
		add_child(hole)


func _cyl(pos: Vector3, rt: float, rb: float, h: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.set_meta("gen", true)
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _spark(col: Color) -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 18
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -6, 0)
	var sm := SphereMesh.new()
	sm.radial_segments = 6   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
	sm.rings = 3
	sm.radius = 0.07
	sm.height = 0.14
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	sm.material = m
	p.mesh = sm
	add_child(p)
	p.position = Vector3(0, height * 0.72, radius)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)
