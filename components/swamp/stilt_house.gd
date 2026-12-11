@tool
class_name StiltHouse
extends StaticBody3D

## Nhà sàn đầm lầy: sàn gỗ `size` (x, z) có mặt sàn ở gốc node (y = 0), dựng trên hàng cột cắm sâu `post_depth` m.
## `hut` = true: chòi mái lá trên nửa đông của sàn (vách + mái, có va chạm); nửa tây là hiên trống đi lại được.
## Mép sàn không có lan can (cập bè / nhảy lên từ mọi phía). Dựng lúc `_ready` (cả trong editor).
## Chòi: vách nam thấp (camera nhìn được vào trong), mái một mái dốc về bắc; cửa ở vách tây – `door_source` (node có
## `is_on`, ví dụ `ChimePuzzle`) thì cửa đóng tới khi nguồn bật (cánh cửa kéo lên), không có thì để trống.
## `marks`: vòng màu mực nước quấn quanh các cột (y thế giới – như `WaterStake`).
## `model` (nhà sàn tre – map Đầm lầy dùng): thay hình gỗ bằng model, giữ va chạm sàn + chòi.

@export var size := Vector2(10, 8):
	set(v):
		size = v
		_rebuild()
@export var post_depth := 7.0:
	set(v):
		post_depth = v
		_rebuild()
@export var hut := true:
	set(v):
		hut = v
		_rebuild()
@export var door_source: NodePath
## Hình nhà sàn tre (tools/swamp_props_builder.gd, gốc = mặt sàn, sàn khớp `size`): có thì thay toàn bộ hình gỗ / mái cũ,
## chỉ giữ va chạm – sàn + khối chòi ở phần bắc sâu `room_depth` m (hiên phía nam đi lại được). `door_source` bỏ qua.
@export var model: PackedScene:
	set(v):
		model = v
		_rebuild()
## Sàn lát ván gỗ mục (gói ván – components/swamp/swamp_plank_kit.gd) thay sàn hộp + nan cũ (gờ gỗ hố lũ ③, cầu tàu)
@export var plank_deck := false:
	set(v):
		plank_deck = v
		_rebuild()
@export var room_depth := 3.3:
	set(v):
		room_depth = v
		_rebuild()
@export var marks: Array = []

var _door: Node3D
var _door_shape: CollisionShape3D
var _door_open := false


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rebuild()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _door_open or _door == null or door_source.is_empty():
		return
	var src := get_node_or_null(door_source)
	if src and bool(src.get("is_on")):
		_door_open = true
		_door_shape.disabled = true
		var tw := create_tween()
		tw.tween_property(_door, "position:y", _door.position.y + 2.0, 0.8).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(_door.hide)


func is_door_open() -> bool:
	return _door_open or door_source.is_empty()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for ch in get_children():
		if ch.has_meta("gen"):
			remove_child(ch)
			ch.free()
	if model:
		_build_model()
		return
	var wood := _mat(Color(0.55, 0.42, 0.29))
	var dark := _mat(Color(0.36, 0.27, 0.18))
	var thatch := StandardMaterial3D.new()
	thatch.albedo_color = Color(0.6, 0.52, 0.32)
	thatch.roughness = 1.0
	# sàn
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(position.x * 13.0 + position.z * 7.0))
	var holder := Node3D.new()
	holder.set_meta("gen", true)
	add_child(holder)
	if plank_deck and SwampPlankKit.deck(holder, Vector3(size.x, 0.3, size.y), size.x > size.y, rng):
		_shape(Vector3(size.x, 0.3, size.y), Vector3(0, -0.15, 0))
		# dầm đỡ ván
		for z in [-size.y * 0.35, size.y * 0.35]:
			_box(Vector3(size.x + 0.2, 0.18, 0.2), Vector3(0, -0.3, z), dark, false)
	else:
		_box(Vector3(size.x, 0.3, size.y), Vector3(0, -0.15, 0), wood, true)
		for k in int(size.y / 0.9):
			_box(Vector3(size.x, 0.03, 0.06), Vector3(0, 0.01, -size.y * 0.5 + 0.45 + k * 0.9), dark, false)
	# cột
	var nx := maxi(2, int(size.x / 3.0) + 1)
	var nz := maxi(2, int(size.y / 3.0) + 1)
	for i in nx:
		for j in nz:
			var x := lerpf(-size.x * 0.5 + 0.3, size.x * 0.5 - 0.3, float(i) / (nx - 1))
			var z := lerpf(-size.y * 0.5 + 0.3, size.y * 0.5 - 0.3, float(j) / (nz - 1))
			var edge := i == 0 or i == nx - 1 or j == 0 or j == nz - 1
			if plank_deck and SwampPlankKit.material():
				SwampPlankKit.post(holder, Vector3(x, -0.15, z), post_depth + 0.2, 0.17, rng, Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04)))
				if edge:
					var cs := CollisionShape3D.new()
					cs.set_meta("gen", true)
					var c := CylinderShape3D.new()
					c.radius = 0.16
					c.height = post_depth
					cs.shape = c
					cs.position = Vector3(x, -post_depth * 0.5 - 0.3, z)
					add_child(cs)
			else:
				_cyl(0.16, post_depth, Vector3(x, -post_depth * 0.5 - 0.3, z), dark, edge)
			if i == 0 or j == nz - 1:
				for k in marks.size():
					var col: Color = WaterTower.LEVEL_COLORS[clampi(k, 0, 2)]
					var rm := StandardMaterial3D.new()
					rm.albedo_color = col
					rm.emission_enabled = true
					rm.emission = col
					rm.emission_energy_multiplier = 0.45
					var ry := float(marks[k]) - global_position.y + 0.05
					if ry < -0.4:
						_cyl(0.2, 0.16, Vector3(x, ry, z), rm, false)
	if not hut:
		return
	# chòi trên nửa đông: vách bắc + đông cao, vách nam thấp (nhìn được vào trong), vách tây có cửa
	var hw := size.x * 0.5
	var hx := size.x * 0.25
	var wall_h := 2.2
	var depth := size.y - 1.0
	_box(Vector3(hw - 0.2, wall_h, 0.15), Vector3(hx, wall_h * 0.5, -depth * 0.5), wood, true)
	_box(Vector3(hw - 0.2, 0.9, 0.15), Vector3(hx, 0.45, depth * 0.5), wood, true)
	_box(Vector3(0.15, wall_h, depth), Vector3(size.x * 0.5 - 0.3, wall_h * 0.5, 0), wood, true)
	var door_w := 1.6
	var seg := (depth - door_w) * 0.5
	for sz in [-1.0, 1.0]:
		_box(Vector3(0.15, wall_h, seg), Vector3(0.2, wall_h * 0.5, sz * (door_w * 0.5 + seg * 0.5)), wood, true)
	_box(Vector3(0.15, 0.5, door_w), Vector3(0.2, wall_h - 0.25, 0), wood, false)
	if not door_source.is_empty():
		_door = Node3D.new()
		_door.set_meta("gen", true)
		_door.position = Vector3(0.2, 0, 0)
		add_child(_door)
		var dm := MeshInstance3D.new()
		var db := BoxMesh.new()
		db.size = Vector3(0.12, wall_h - 0.5, door_w)
		dm.mesh = db
		dm.material_override = dark
		dm.position.y = (wall_h - 0.5) * 0.5
		_door.add_child(dm)
		_door_shape = CollisionShape3D.new()
		_door_shape.set_meta("gen", true)
		var ds := BoxShape3D.new()
		ds.size = Vector3(0.3, wall_h - 0.5, door_w)
		_door_shape.shape = ds
		_door_shape.position = Vector3(0.2, (wall_h - 0.5) * 0.5, 0)
		add_child(_door_shape)
	# mái một mái dốc về bắc (chỉ che nửa bắc chòi)
	var roof := MeshInstance3D.new()
	roof.set_meta("gen", true)
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3(hw + 0.6, 0.18, depth * 0.55)
	roof.mesh = rmesh
	roof.material_override = thatch
	roof.position = Vector3(hx, wall_h + 0.45, -depth * 0.25)
	roof.rotation.x = 0.45
	add_child(roof)
	# đèn lồng hiên
	var lamp := MeshInstance3D.new()
	lamp.set_meta("gen", true)
	var lb := BoxMesh.new()
	lb.size = Vector3(0.28, 0.36, 0.28)
	lamp.mesh = lb
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(1.0, 0.8, 0.45)
	lm.emission_enabled = true
	lm.emission = Color(1.0, 0.62, 0.28)
	lm.emission_energy_multiplier = 1.8
	lamp.material_override = lm
	lamp.position = Vector3(0.0, 1.9, -depth * 0.5)
	add_child(lamp)


func _build_model() -> void:
	var m := model.instantiate() as Node3D
	m.set_meta("gen", true)
	add_child(m)
	_shape(Vector3(size.x, 0.3, size.y), Vector3(0, -0.15, 0))
	if hut:
		_shape(Vector3(size.x - 0.1, 2.6, room_depth), Vector3(0, 1.3, -size.y * 0.5 + room_depth * 0.5))


func _shape(sz: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.set_meta("gen", true)
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = pos
	add_child(cs)


func _box(sz: Vector3, pos: Vector3, m: Material, col: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.set_meta("gen", true)
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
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


func _cyl(r: float, h: float, pos: Vector3, m: Material, col: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.set_meta("gen", true)
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r * 1.1
	cm.height = h
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	if col:
		var cs := CollisionShape3D.new()
		cs.set_meta("gen", true)
		var c := CylinderShape3D.new()
		c.radius = r
		c.height = h
		cs.shape = c
		cs.position = pos
		add_child(cs)


func _mat(tint: Color) -> StandardMaterial3D:
	if ResourceLoader.exists(SwampPlankKit.DIR + "planks_wood_tile.png"):
		return SwampPlankKit.wood_material(tint)
	var m := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tree_bark_painted.png") as Texture2D
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.5
	m.albedo_color = tint
	m.roughness = 0.95
	return m
