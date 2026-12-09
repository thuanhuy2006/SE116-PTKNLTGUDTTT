class_name DesertReflectorBlock
extends DesertStepBlock

## Khối đá Gương Tinh Thể Phản Xạ 90 độ (Area 3 Terrace 3):
## - Kế thừa cơ chế đẩy từng ô (2.0m) của DesertStepBlock.
## - Tích hợp khe dẫn sáng chữ L và tấm gương tinh thể ngọc lam đặt chéo 45° ở cao độ y = 1.25m.
## - Hỗ trợ 4 biến thể hướng gương: "SW", "ES", "NE", "WN".
## - Khi đạn súng (GunBullet) bay vào đúng 1 trong 2 cổng mở, try_reflect_bullet() trả về hướng dội vuông góc 90°.
## - Khi đạn bắn vào mặt lưng đá, trả về Vector3.ZERO (đạn bị chặn).
## - Không bị dịch chuyển khi trúng đạn súng; chỉ trượt 1 ô khi bị đánh cận chiến.

const GLB_REFLECTOR_PATH := "res://assets/models/puzzles/desert/desert_reflector_block.glb"

@export_enum("SW", "ES", "NE", "WN") var mirror_variant: String = "SW":
	set(val):
		mirror_variant = val
		if is_inside_tree():
			_build_visuals()


func _ready() -> void:
	height_cells = 1
	super._ready()
	if not is_in_group(&"desert_reflector_block"):
		add_to_group(&"desert_reflector_block")


## Trả về 2 vector pháp tuyến cổng mở của biến thể gương hiện tại
func get_open_ports() -> Array[Vector3]:
	match mirror_variant:
		"SW":
			# Cổng Nam (+Z) và cổng Tây (-X)
			return [Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0)]
		"ES":
			# Cổng Đông (+X) và cổng Nam (+Z)
			return [Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0)]
		"NE":
			# Cổng Bắc (-Z) và cổng Đông (+X)
			return [Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.0, 0.0)]
		"WN":
			# Cổng Tây (-X) và cổng Bắc (-Z)
			return [Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0)]
		_:
			return [Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0)]


## Kiểm tra và tính hướng dội 90° cho viên đạn bay theo hướng in_dir.
## Trả về Vector3.ZERO nếu đạn đập vào mặt lưng trụ.
func try_reflect_bullet(in_dir: Vector3) -> Vector3:
	var flat_in := Vector3(in_dir.x, 0.0, in_dir.z)
	if flat_in.length_squared() < 0.0001:
		return Vector3.ZERO
	flat_in = flat_in.normalized()

	var ports := get_open_ports()
	var port_a: Vector3 = ports[0]
	var port_b: Vector3 = ports[1]

	if flat_in.dot(port_a) < -0.7:
		return port_b.normalized()
	if flat_in.dot(port_b) < -0.7:
		return port_a.normalized()
	return Vector3.ZERO


## Nhận đòn đánh cận chiến: bỏ qua hoàn toàn đạn súng, chỉ đẩy khối khi người chơi đánh cận chiến
func on_tail_hit(source: Variant = null, from_echo: bool = false) -> void:
	if source is Node:
		var node_src := source as Node
		if node_src is GunBullet or node_src.is_in_group(&"player_bullet") or node_src.name.begins_with("Bullet") or node_src.name.begins_with("GunBullet"):
			return
	super.on_tail_hit(source, from_echo)


## Đảm bảo _target_slide_position luôn hợp lệ khi bị chặn hoặc khi reset
func _shake_bump(dir: Vector3) -> void:
	if _is_moving:
		return
	_target_slide_position = global_position
	super._shake_bump(dir)


func reset_to_spawn() -> void:
	_target_slide_position = spawn_global_position
	super.reset_to_spawn()


## Xây dựng đồ họa trụ đá sa thạch có khe dẫn sáng chữ L và gương tinh thể ngọc lam 45° ở y = 1.25m
func _build_visuals() -> void:
	var vis := get_node_or_null("Visuals") as Node3D
	if vis == null:
		vis = Node3D.new()
		vis.name = "Visuals"
		add_child(vis)
	else:
		for child in vis.get_children():
			child.queue_free()

	var pivot := Node3D.new()
	pivot.name = "MirrorPivot"
	vis.add_child(pivot)

	# Xoay cụm gương theo biến thể (chuẩn gốc là "SW": mở cổng Nam +Z và Tây -X)
	match mirror_variant:
		"SW":
			pivot.rotation.y = 0.0
		"ES":
			pivot.rotation.y = PI * 0.5
		"NE":
			pivot.rotation.y = PI
		"WN":
			pivot.rotation.y = -PI * 0.5

	# 1. Thử nạp mô hình 3D Blender GLB chất lượng cao
	if ResourceLoader.exists(GLB_REFLECTOR_PATH):
		var glb_scene := load(GLB_REFLECTOR_PATH) as PackedScene
		if glb_scene:
			var model_inst := glb_scene.instantiate()
			pivot.add_child(model_inst)
			return

	# 2. Fallback LowPolyKit dự phòng nếu chưa có GLB
	var crystal_mat := _KIT.mat(_KIT.C_RUNE, true)
	crystal_mat.set_shader_parameter("emission_energy", 2.8)

	# 1. Đế trụ sa thạch vững chắc (y = 0.0 .. 0.85m)
	_KIT.add_mesh(pivot, _KIT.box(Vector3(1.92, 0.25, 1.92), _KIT.C_ROCK_DARK, 0.02, 501), Vector3(0.0, 0.125, 0.0))
	_KIT.add_mesh(pivot, _KIT.box(Vector3(1.80, 0.60, 1.80), _KIT.C_ROCK_HIGH, 0.03, 502), Vector3(0.0, 0.55, 0.0))

	# 2. Tầng khe dẫn sáng chữ L ở tầm đạn bay (y = 0.85 .. 1.65m, tâm y = 1.25m):
	# Hai vách lưng đóng kín ở mặt Bắc (-Z) và mặt Đông (+X) cho biến thể gốc SW
	_KIT.add_mesh(pivot, _KIT.box(Vector3(1.80, 0.80, 0.42), _KIT.C_ROCK_MAIN, 0.02, 503), Vector3(0.0, 1.25, -0.69))
	_KIT.add_mesh(pivot, _KIT.box(Vector3(0.42, 0.80, 1.80), _KIT.C_ROCK_MAIN, 0.02, 504), Vector3(0.69, 1.25, 0.0))
	# Trụ góc nhỏ phía Tây-Nam để đỡ mái trụ mà vẫn để hở 2 cổng Nam (+Z) và Tây (-X)
	_KIT.add_mesh(pivot, _KIT.box(Vector3(0.32, 0.80, 0.32), _KIT.C_BRONZE, 0.01, 505), Vector3(-0.74, 1.25, 0.74))

	# 3. Khung đồng và tấm Gương Tinh Thể Ngọc Lam đặt chéo 45° tại y = 1.25m
	_KIT.add_mesh(
		pivot,
		_KIT.box(Vector3(1.32, 0.72, 0.14), _KIT.C_BRONZE, 0.01, 506),
		Vector3(0.08, 1.25, -0.08),
		Vector3(0.0, -PI * 0.25, 0.0)
	)
	_KIT.add_mesh(
		pivot,
		_KIT.box(Vector3(1.16, 0.58, 0.08), _KIT.C_RUNE, 0.0, 507),
		Vector3(0.02, 1.25, -0.02),
		Vector3(0.0, -PI * 0.25, 0.0),
		crystal_mat
	)

	# Rãnh dẫn sáng cổ tự dưới sàn khe chữ L (hướng Nam +Z và hướng Tây -X)
	_KIT.add_mesh(pivot, _KIT.box(Vector3(0.22, 0.04, 0.85), _KIT.C_RUNE, 0.0, 508), Vector3(0.0, 0.87, 0.42), Vector3.ZERO, crystal_mat)
	_KIT.add_mesh(pivot, _KIT.box(Vector3(0.85, 0.04, 0.22), _KIT.C_RUNE, 0.0, 509), Vector3(-0.42, 0.87, 0.0), Vector3.ZERO, crystal_mat)

	# 4. Nắp đỉnh trụ phẳng (y = 1.65 .. 2.0m) để vẫn dùng làm bậc nhảy khi cần
	_KIT.add_mesh(pivot, _KIT.box(Vector3(1.84, 0.20, 1.84), _KIT.C_ROCK_HIGH, 0.02, 510), Vector3(0.0, 1.75, 0.0))
	_KIT.add_mesh(pivot, _KIT.box(Vector3(1.92, 0.15, 1.92), _KIT.C_ROCK_DARK, 0.02, 511), Vector3(0.0, 1.925, 0.0))
