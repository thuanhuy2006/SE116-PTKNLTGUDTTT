class_name StoneDoorGate
extends StaticBody3D

## Cửa đá hang ổ (màn boss Đầm lầy): phiến đá khắc rãnh + ấn tròn giữa, kẹp giữa 2 trụ đá. `close()` – phiến đá trồi lên
## khỏi nền (rung + bụi + tiếng đá), `open()` – chìm xuống đất (hết va chạm). Cùng giao diện với HedgeGate
## (BossArena / ArenaEncounter gọi open / close). Gốc node ở tâm mặt đất; cửa chạy theo trục X cục bộ.

signal opened

@export var width := 12.0
@export var height := 4.6
@export var thickness := 1.3
@export var start_open := false

var is_open := false
var _slab: Node3D
var _shape: CollisionShape3D
var _seal_mat: StandardMaterial3D
var _tween: Tween


func _ready() -> void:
	add_to_group("gate")
	collision_layer = 1
	var rock := StandardMaterial3D.new()
	rock.albedo_texture = load("res://assets/textures/swamp/swamp_rock.jpg")
	rock.albedo_color = Color(0.5, 0.48, 0.44)
	rock.uv1_triplanar = true
	rock.uv1_scale = Vector3.ONE * 0.4
	rock.roughness = 0.95
	var groove := StandardMaterial3D.new()
	groove.albedo_color = Color(0.12, 0.11, 0.1)
	_seal_mat = StandardMaterial3D.new()
	_seal_mat.albedo_color = Color(0.35, 0.42, 0.38)
	_seal_mat.emission_enabled = true
	_seal_mat.emission = Color(0.35, 0.85, 0.7)
	_seal_mat.emission_energy_multiplier = 0.0
	# 2 trụ đá hai bên (đứng yên)
	for sx in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(1.6, height + 1.6, thickness + 0.8)
		post.mesh = pm
		post.material_override = rock
		post.position = Vector3(sx * (width * 0.5 + 0.7), (height + 1.6) * 0.5 - 0.2, 0)
		post.rotation.y = sx * 0.04
		add_child(post)
		var cap := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(2.0, 0.5, thickness + 1.2)
		cap.mesh = cm
		cap.material_override = rock
		cap.position = post.position + Vector3(0, (height + 1.6) * 0.5 + 0.2, 0)
		add_child(cap)
	# phiến cửa (trượt lên / xuống)
	_slab = Node3D.new()
	_slab.name = "Slab"
	add_child(_slab)
	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(width, height, thickness)
	door.mesh = dm
	door.material_override = rock
	door.position.y = height * 0.5
	_slab.add_child(door)
	for side in [-1.0, 1.0]:
		# rãnh ngang khắc ở mặt trước / sau
		for gy in [0.8, height - 0.8]:
			var g := MeshInstance3D.new()
			var gm := BoxMesh.new()
			gm.size = Vector3(width - 0.8, 0.14, 0.06)
			g.mesh = gm
			g.material_override = groove
			g.position = Vector3(0, gy, side * (thickness * 0.5 + 0.01))
			_slab.add_child(g)
		# ấn tròn giữa cửa
		var seal := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 1.1
		sm.bottom_radius = 1.1
		sm.height = 0.12
		sm.radial_segments = 24
		seal.mesh = sm
		seal.material_override = _seal_mat
		seal.rotation.x = PI * 0.5
		seal.position = Vector3(0, height * 0.55, side * (thickness * 0.5 + 0.04))
		_slab.add_child(seal)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.2
		tm.outer_radius = 1.45
		ring.mesh = tm
		ring.material_override = groove
		ring.rotation.x = PI * 0.5
		ring.position = seal.position
		_slab.add_child(ring)
	_shape = CollisionShape3D.new()
	_shape.name = "Shape"
	var b := BoxShape3D.new()
	b.size = Vector3(width, height + 3.0, thickness)
	_shape.shape = b
	_shape.position.y = (height + 3.0) * 0.5
	add_child(_shape)
	_set_open(start_open, true)


func open(_announce := true) -> void:
	_set_open(true, false)


func close() -> void:
	_set_open(false, false)


func _set_open(o: bool, instant: bool) -> void:
	if o == is_open and not instant:
		return
	is_open = o
	_shape.set_deferred("disabled", o)
	var y := -(height + 0.3) if o else 0.0
	if _tween:
		_tween.kill()
	if instant:
		_slab.position.y = y
		_seal_mat.emission_energy_multiplier = 0.0 if o else 1.2
		return
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_slab, "position:y", y, 1.1)
	_tween.parallel().tween_property(_seal_mat, "emission_energy_multiplier", 0.0 if o else 1.2, 1.1)
	Sfx.play_3d(&"stone_break", global_position, 0.0, 0.05, 0.55)
	_dust()
	if o:
		opened.emit()


func _dust() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.5
	p.amount = 36
	p.lifetime = 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(width * 0.5, 0.1, thickness)
	p.direction = Vector3.UP
	p.spread = 40.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.5
	p.gravity = Vector3(0, -1.0, 0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.2
	var sm := SphereMesh.new()
	sm.radial_segments = 12   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
	sm.rings = 6
	sm.radius = 0.3
	sm.height = 0.6
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.4, 0.33, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = m
	p.mesh = sm
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)
