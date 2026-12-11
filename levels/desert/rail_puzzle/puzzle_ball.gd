class_name PuzzleBall
extends AnimatableBody3D

## Quả bóng màu xanh ngọc lăn dọc đường ray theo điều khiển đẩy của Foxy:
## - Foxy đứng sau lưng quả bóng và quất đuôi (J / Chuột trái) hoặc bấm phím tương tác (T)
## - Bóng sẽ lăn theo đường ray về hướng đối diện đến trạm dừng tiếp theo hoặc về đích.

signal reached_station(station_cell: Vector2i)
signal reached_goal

@export var roll_speed: float = 8.0 # Tốc độ lăn mượt mà 8.0 m/s
@export var ball_radius: float = 0.55 # Bán kính 0.55m khớp mô hình puzzle_ball_orb.glb
var interact_range: float = 3.2

const PuzzleRailManagerClass = preload("res://levels/desert/rail_puzzle/puzzle_rail_manager.gd")
const ORB_MODEL_PATH := "res://assets/models/puzzles/desert/rail_kit/puzzle_ball_orb.glb"

var rail_manager: PuzzleRailManagerClass
var is_rolling: bool = false
var current_grid: Vector2i = Vector2i(8, 1)

var _visual: Node3D
var _hint_arrow: Node3D
var _player: Node3D
var _roll_tween: Tween
var _rot_tween: Tween
var _reject_tween: Tween
var _goal_light: OmniLight3D
var _solved: bool = false


func _ready() -> void:
	add_to_group("tail_hittable")
	add_to_group("puzzle_ball")
	sync_to_physics = false

	_build_visuals()
	_update_current_grid()


func set_rail_manager(mgr: PuzzleRailManagerClass) -> void:
	rail_manager = mgr
	_update_current_grid()


func _update_current_grid() -> void:
	if rail_manager != null:
		if is_inside_tree() and rail_manager.is_inside_tree():
			current_grid = rail_manager.global_to_grid(global_position)
		else:
			current_grid = rail_manager.world_to_grid(position)


func _process(_delta: float) -> void:
	if is_rolling or _solved:
		if _hint_arrow != null:
			_hint_arrow.visible = false
		return

	_find_player()
	_update_push_hint()


func _unhandled_input(event: InputEvent) -> void:
	if is_rolling or _solved:
		return
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		if _player != null and _is_player_near():
			try_push_from_player(_player.global_position)


## Được gọi khi Foxy quất đuôi trúng quả bóng (Review Focus #1: bỏ qua nếu đang rolling)
func on_tail_hit(attacker_pos: Vector3, _from_echo: bool = false) -> void:
	if is_rolling or _solved:
		return
	try_push_from_player(attacker_pos)


func _to_rail_local_offset(world_offset: Vector3) -> Vector3:
	if rail_manager != null and is_inside_tree() and rail_manager.is_inside_tree():
		return rail_manager.global_transform.basis.inverse() * world_offset
	return world_offset


func _snap_cardinal_dir(local_diff: Vector3) -> Vector2i:
	if absf(local_diff.x) > absf(local_diff.z):
		return Vector2i(1, 0) if local_diff.x > 0.0 else Vector2i(-1, 0)
	return Vector2i(0, 1) if local_diff.z > 0.0 else Vector2i(0, -1)


## Tính hướng đẩy từ vị trí Player ra xa quả bóng và lăn nếu có ray
func try_push_from_player(player_pos: Vector3) -> bool:
	if is_rolling or _solved or rail_manager == null:
		return false

	var diff := _to_rail_local_offset(global_position - player_pos)
	diff.y = 0.0
	if diff.length_squared() < 0.01:
		return false

	var push_dir := _snap_cardinal_dir(diff)

	_update_current_grid()
	var waypoints: Array[Vector3] = rail_manager.compute_roll_waypoints(current_grid, push_dir)
	if waypoints.is_empty():
		_shake_reject(Vector3(float(push_dir.x), 0.0, float(push_dir.y)))
		return false

	_start_roll(waypoints)
	return true


func reset_to_start() -> void:
	if _roll_tween != null and _roll_tween.is_valid():
		_roll_tween.kill()
	if _rot_tween != null and _rot_tween.is_valid():
		_rot_tween.kill()
	if _reject_tween != null and _reject_tween.is_valid():
		_reject_tween.kill()
	is_rolling = false
	_solved = false
	if _goal_light != null and is_instance_valid(_goal_light):
		_goal_light.queue_free()
		_goal_light = null
	if rail_manager != null:
		if is_inside_tree() and rail_manager.is_inside_tree():
			global_position = rail_manager.grid_to_global(rail_manager.get_start_cell(), rail_manager.ball_y_offset)
		else:
			position = rail_manager.grid_to_world(rail_manager.get_start_cell(), rail_manager.ball_y_offset)
	_update_current_grid()


## Câu đố đã giải từ trước (nạp lại màn / chết ở boss rồi quay lại): đặt bóng nằm sẵn trên ô đích, sáng vàng, không đẩy được nữa.
func set_solved_at_goal() -> void:
	_solved = true
	is_rolling = false
	if rail_manager != null:
		position = rail_manager.grid_to_world(rail_manager.get_goal_cell(), rail_manager.ball_y_offset) + Vector3(0.0, 0.8, 0.0)
	_update_current_grid()
	if _goal_light == null or not is_instance_valid(_goal_light):
		_goal_light = OmniLight3D.new()
		_goal_light.light_color = Color(1.0, 0.85, 0.2)
		_goal_light.light_energy = 3.5
		_goal_light.omni_range = 6.0
		add_child(_goal_light)


func reset_ball_position() -> void:
	reset_to_start()


func _start_roll(waypoints: Array[Vector3]) -> void:
	var world_pts: Array[Vector3] = []
	for w in waypoints:
		world_pts.append(rail_manager.to_global(w) if (rail_manager != null and rail_manager.is_inside_tree()) else w)

	if world_pts.size() <= 1:
		is_rolling = false
		return

	# Tính tổng chiều dài quãng đường trong không gian thế giới để tạo thời gian lăn đều vận tốc
	var total_dist := 0.0
	for i in range(world_pts.size() - 1):
		total_dist += world_pts[i].distance_to(world_pts[i + 1])

	if total_dist <= 0.001:
		is_rolling = false
		return

	if _roll_tween != null and _roll_tween.is_valid():
		_roll_tween.kill()
	if _rot_tween != null and _rot_tween.is_valid():
		_rot_tween.kill()
	if _reject_tween != null and _reject_tween.is_valid():
		_reject_tween.kill()

	is_rolling = true
	if _hint_arrow != null:
		_hint_arrow.visible = false

	var duration := maxf(total_dist / roll_speed, 0.3)
	_roll_tween = create_tween()
	_roll_tween.set_trans(Tween.TRANS_SINE)
	_roll_tween.set_ease(Tween.EASE_IN_OUT)

	# Lăn lần lượt qua các waypoints trong không gian thế giới
	var added_step := false
	for i in range(1, world_pts.size()):
		var seg_dist := world_pts[i - 1].distance_to(world_pts[i])
		if seg_dist <= 0.0001:
			continue
		var seg_dur := (seg_dist / total_dist) * duration
		_roll_tween.tween_property(self, "global_position", world_pts[i], seg_dur)
		added_step = true

	if not added_step:
		is_rolling = false
		return

	# Hiệu ứng xoay tròn quả bóng quanh tâm đối xứng (0,0,0) trong lúc lăn
	var final_vec := world_pts[-1] - world_pts[0]
	final_vec.y = 0.0
	if final_vec.length_squared() > 0.001 and _visual != null:
		var final_dir := final_vec.normalized()
		var rot_axis := Vector3(-final_dir.z, 0.0, final_dir.x).normalized()
		var rot_angle := (total_dist / ball_radius)
		_rot_tween = create_tween()
		_rot_tween.tween_property(_visual, "rotation", _visual.rotation + rot_axis * rot_angle, duration)

	_roll_tween.finished.connect(_on_roll_finished)


func _on_roll_finished() -> void:
	is_rolling = false
	_update_current_grid()

	if rail_manager != null:
		if rail_manager.is_goal(current_grid):
			reached_goal.emit()
			_celebrate_goal()
		elif rail_manager.is_station(current_grid):
			reached_station.emit(current_grid)
			_station_feedback()


func _shake_reject(dir: Vector3) -> void:
	if _reject_tween != null and _reject_tween.is_valid():
		_reject_tween.kill()
	var orig := rail_manager.grid_to_world(current_grid, rail_manager.ball_y_offset) if rail_manager != null else position
	position = orig
	_reject_tween = create_tween()
	_reject_tween.tween_property(self, "position", orig + dir * 0.25, 0.06)
	_reject_tween.tween_property(self, "position", orig - dir * 0.15, 0.06)
	_reject_tween.tween_property(self, "position", orig, 0.08)


func _station_feedback() -> void:
	# Nhún nhẹ khi đáp xuống trạm dừng
	if _visual != null:
		var t := create_tween()
		t.tween_property(_visual, "scale", Vector3(1.12, 0.88, 1.12), 0.1)
		t.tween_property(_visual, "scale", Vector3.ONE, 0.15)


func _celebrate_goal() -> void:
	# Bay lên và tỏa hào quang chiến thắng
	_solved = true
	var t := create_tween()
	t.tween_property(self, "position:y", position.y + 0.8, 0.45).set_trans(Tween.TRANS_BACK)
	if _goal_light == null or not is_instance_valid(_goal_light):
		_goal_light = OmniLight3D.new()
		_goal_light.light_color = Color(1.0, 0.85, 0.2)
		_goal_light.light_energy = 3.5
		_goal_light.omni_range = 6.0
		add_child(_goal_light)


func _is_player_near() -> bool:
	if _player == null:
		return false
	return global_position.distance_to(_player.global_position) <= 3.2


func _find_player() -> void:
	if _player != null and is_instance_valid(_player):
		return
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		_player = players[0] as Node3D


func _update_push_hint() -> void:
	if _hint_arrow == null:
		return
	if not _is_player_near() or rail_manager == null:
		_hint_arrow.visible = false
		return

	var diff := _to_rail_local_offset(global_position - _player.global_position)
	diff.y = 0.0
	if diff.length_squared() < 0.01:
		_hint_arrow.visible = false
		return
	var push_dir := _snap_cardinal_dir(diff)

	if rail_manager.can_roll(current_grid, push_dir):
		_hint_arrow.visible = true
		var target_w := Vector3(float(push_dir.x), 0.0, float(push_dir.y))
		_hint_arrow.rotation.y = atan2(-target_w.x, -target_w.z)
	else:
		_hint_arrow.visible = false


func _build_visuals() -> void:
	var existing_vis := get_node_or_null("Visual") as Node3D
	if existing_vis != null:
		_visual = existing_vis
		_hint_arrow = get_node_or_null("HintArrow") as Node3D
		return

	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	# Nạp mô hình puzzle_ball_orb.glb đối xứng r = 0.55m
	var orb_pck := load(ORB_MODEL_PATH) as PackedScene
	if orb_pck != null:
		var orb_inst := orb_pck.instantiate()
		orb_inst.name = "OrbModel"
		_visual.add_child(orb_inst)
	else:
		# Fallback nếu thiếu file .glb
		var mesh_inst := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = ball_radius
		sph.height = ball_radius * 2.0
		sph.radial_segments = 24
		sph.rings = 16
		mesh_inst.mesh = sph
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.12, 0.75, 0.95)
		mat.roughness = 0.25
		mat.metallic = 0.5
		mat.emission_enabled = true
		mat.emission = Color(0.10, 0.65, 0.90)
		mat.emission_energy_multiplier = 1.2
		mesh_inst.material_override = mat
		_visual.add_child(mesh_inst)

	# Mũi tên chỉ hướng đẩy phía trên quả bóng
	if get_node_or_null("HintArrow") == null:
		_hint_arrow = Node3D.new()
		_hint_arrow.name = "HintArrow"
		_hint_arrow.position = Vector3(0, ball_radius + 0.45, 0)
		_hint_arrow.visible = false
		add_child(_hint_arrow)

		var arrow_mesh := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.22
		cone.height = 0.5
		arrow_mesh.mesh = cone
		arrow_mesh.rotation.x = -PI * 0.5 # Hướng ra trước
		var amat := StandardMaterial3D.new()
		amat.albedo_color = Color(1.0, 0.9, 0.2)
		amat.emission_enabled = true
		amat.emission = Color(1.0, 0.8, 0.1)
		amat.emission_energy_multiplier = 2.0
		arrow_mesh.material_override = amat
		_hint_arrow.add_child(arrow_mesh)

	# Collision shape cho bóng
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var col_sph := SphereShape3D.new()
		col_sph.radius = ball_radius
		cs.shape = col_sph
		add_child(cs)
