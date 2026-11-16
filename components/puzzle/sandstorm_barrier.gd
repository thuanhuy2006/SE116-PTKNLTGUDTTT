class_name SandstormBarrier
extends Node3D

## Bức màn bão cát cổ đại bao quanh chân Kim Tự Tháp (chống đi vòng qua 2 bên Đại Cổng).
## Dựng 5 đoạn tường bão cát (cánh Tây-Bắc, cánh Tây-Nam của Đại Cổng, mặt Bắc, mặt Nam, mặt Đông)
## với va chạm vật lý kín 100% ở tầm đất & nhảy, tự tan biến khi `open()` được gọi.

@export var wall_height: float = 16.0
@export var blocked_hint := "Bão cát cổ đại phong ấn Kim Tự Tháp! Hãy giải Quiz 1 (Bắc) và Quiz 2 (Nam)."

var is_open := false
var _walls: Node3D
var _body: StaticBody3D
var _cols: Array[CollisionShape3D] = []
var _hint_cd := 0.0


func _ready() -> void:
	_walls = get_node_or_null("Walls") as Node3D
	_body = get_node_or_null("Body") as StaticBody3D
	if _body != null:
		for c in _body.get_children():
			if c is CollisionShape3D:
				_cols.append(c as CollisionShape3D)
	var warn_area := get_node_or_null("WarnArea") as Area3D
	if warn_area != null:
		warn_area.body_entered.connect(_on_warn_entered)


func _physics_process(delta: float) -> void:
	_hint_cd = maxf(_hint_cd - delta, 0.0)


func build_perimeter(rects: Array) -> void:
	# rects: mảng các Rect2(cx, cz, size_x, size_z) tính theo tọa độ cục bộ của barrier
	if _walls != null:
		_walls.free()
	if _body != null:
		_body.free()
	var old_warn := get_node_or_null("WarnArea")
	if old_warn != null:
		old_warn.free()
	_cols.clear()

	_walls = Node3D.new()
	_walls.name = "Walls"
	add_child(_walls)

	_body = StaticBody3D.new()
	_body.name = "Body"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)

	var warn_area := Area3D.new()
	warn_area.name = "WarnArea"
	warn_area.collision_layer = 0
	warn_area.collision_mask = 1 | 2
	warn_area.monitorable = false
	add_child(warn_area)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.72, 0.36, 0.28)
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.68, 0.28)
	mat.emission_energy_multiplier = 0.65
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.85

	for idx in range(rects.size()):
		var r: Rect2 = rects[idx]
		var cx := r.position.x
		var cz := r.position.y
		var sx := r.size.x
		var sz := r.size.y

		var cs := CollisionShape3D.new()
		cs.name = "Col_%d" % idx
		var box := BoxShape3D.new()
		box.size = Vector3(sx, wall_height, sz)
		cs.shape = box
		cs.position = Vector3(cx, wall_height * 0.5, cz)
		_body.add_child(cs)
		_cols.append(cs)

		var wcs := CollisionShape3D.new()
		wcs.name = "WarnCol_%d" % idx
		var wbox := BoxShape3D.new()
		wbox.size = Vector3(sx + 1.2, 6.0, sz + 1.2)
		wcs.shape = wbox
		wcs.position = Vector3(cx, 3.0, cz)
		warn_area.add_child(wcs)

		var mi := MeshInstance3D.new()
		mi.name = "Veil_%d" % idx
		var bm := BoxMesh.new()
		bm.size = Vector3(maxf(sx, 0.35), 4.6, maxf(sz, 0.35))
		mi.mesh = bm
		mi.position = Vector3(cx, 2.3, cz)
		mi.material_override = mat
		_walls.add_child(mi)


func _on_warn_entered(b: Node3D) -> void:
	if is_open or _hint_cd > 0.0:
		return
	if b.is_in_group("player") or b.name == "Player":
		_hint_cd = 2.5
		get_tree().call_group("hud", "flash_message", blocked_hint, 2.5)


func open(_announce: bool = false) -> void:
	if is_open:
		return
	is_open = true
	for cs in _cols:
		cs.set_deferred("disabled", true)
	var warn_area := get_node_or_null("WarnArea") as Area3D
	if warn_area != null:
		warn_area.set_deferred("monitoring", false)
	if _walls != null:
		if is_inside_tree():
			var tw := create_tween().set_parallel(true)
			tw.tween_property(_walls, "position:y", -5.0, 0.65).set_trans(Tween.TRANS_QUAD)
			tw.tween_callback(func():
				if is_instance_valid(_walls):
					_walls.visible = false
			).set_delay(0.65)
		else:
			_walls.visible = false
