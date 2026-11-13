extends Node3D

## Scene Controller dùng chung cho 3 màn Mini-Game Đẩy Bóng Qua Ray theo đúng thiết kế Web/GDD:
## - Quiz 1 (level_index = 1): 10x11, 4 Trạm xám, 4 Công tắc Đêm (Tím) <-> Ngày (Cam)
## - Quiz 2 (level_index = 2): 10x11, 5 Trạm xám, 5 Công tắc Đêm (Hồng) <-> Ngày (Cam)
## - Quiz 3 (level_index = 3): 13x12, 8 Trạm xám, 10 Công tắc Đêm (Hồng) <-> Ngày (Cam)

const CELL_SIZE := 4.0
const ASSETS_DIR := "res://levels/desert/rail_puzzle/assets"
const BALL_SCRIPT := preload("res://levels/desert/rail_puzzle/puzzle_ball.gd")
const RAIL_MGR_SCRIPT := preload("res://levels/desert/rail_puzzle/puzzle_rail_manager.gd")
const TOTEM_SCENE := preload("res://entities/objects/desert/sun_moon_totem.tscn")
const FOXY_SCENE := preload("res://entities/player_3d/foxy_3d.tscn")

@export_range(1, 3) var level_index: int = 1

var rail_manager: RAIL_MGR_SCRIPT
var ball: BALL_SCRIPT
var totem: Node3D
var foxy: CharacterBody3D
var puzzle_camera: Camera3D
var camera_zone: Area3D

var _hud_status_label: Label
var _hud_win_panel: PanelContainer
var _sun_light: DirectionalLight3D
var _world_env: WorldEnvironment
var _puzzle_cam_rest_transform: Transform3D
var _cam_tween: Tween
var _in_puzzle_camera_mode: bool = false


func _ready() -> void:
	if get_node_or_null("SunLight") != null:
		_sun_light = get_node("SunLight") as DirectionalLight3D
		_world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	else:
		_setup_environment()

	if get_node_or_null("RailManager") != null:
		rail_manager = get_node("RailManager") as RAIL_MGR_SCRIPT
		rail_manager.level_index = level_index
		if not rail_manager.puzzle_solved.is_connected(_on_puzzle_solved):
			rail_manager.puzzle_solved.connect(_on_puzzle_solved)
	else:
		_setup_rail_manager()

	if get_node_or_null("SandFloor") == null:
		_setup_floor_and_grid()
	if get_node_or_null("GrayStations") == null:
		_setup_stations()

	if get_node_or_null("GoalPlatform") != null:
		totem = get_node_or_null("MiniSunMoonTotem") as Node3D
		if totem != null and totem.has_signal("activated") and not totem.is_connected("activated", Callable(self, "_on_totem_activated")):
			totem.connect("activated", Callable(self, "_on_totem_activated"))
	else:
		_setup_goal_and_totem()

	if get_node_or_null("PuzzleBall") != null:
		ball = get_node("PuzzleBall") as BALL_SCRIPT
		ball.set_rail_manager(rail_manager)
		if not ball.reached_goal.is_connected(_on_puzzle_solved):
			ball.reached_goal.connect(_on_puzzle_solved)
	else:
		_setup_ball()

	if get_node_or_null("Foxy3D") != null:
		foxy = get_node("Foxy3D") as CharacterBody3D
	else:
		_setup_player()

	if get_node_or_null("PuzzleCamera") != null:
		puzzle_camera = get_node("PuzzleCamera") as Camera3D
		_puzzle_cam_rest_transform = puzzle_camera.transform
	else:
		_setup_puzzle_camera()

	if get_node_or_null("PuzzleCameraZone") != null:
		camera_zone = get_node("PuzzleCameraZone") as Area3D
	else:
		_setup_camera_zone()
	_connect_camera_zone()

	_activate_puzzle_camera(true)
	call_deferred("_ensure_puzzle_camera_current")

	_setup_hud()

	# Trạng thái mặc định: Công tắc TẮT (is_night = true -> Đêm: Tím / Hồng)
	var dn: Node = get_node_or_null("/root/DayNight") if is_inside_tree() else null
	if dn != null:
		if not bool(dn.get("is_night")):
			dn.set("is_night", true)
			if dn.has_signal("time_changed"):
				dn.emit_signal("time_changed", true)
		if dn.has_signal("time_changed") and not dn.is_connected("time_changed", Callable(self, "_on_day_night_changed")):
			dn.connect("time_changed", Callable(self, "_on_day_night_changed"))
		_on_day_night_changed(bool(dn.get("is_night")))
	else:
		rail_manager.is_orange_mode = false
		_update_sky_and_light(true)
		_update_hud_status(true)


## Dựng sẵn toàn bộ cây Node 3D vào file .tscn (spam từ thư mục assets nên rất nhẹ)
func bake_scene_nodes(owner_root: Node) -> void:
	_setup_environment()
	_setup_rail_manager()
	rail_manager.build_for_editor(owner_root)
	_setup_floor_and_grid()
	_setup_stations(owner_root)
	_setup_goal_and_totem(owner_root)
	_setup_ball()
	ball._build_visuals()
	_setup_player(owner_root)
	_setup_puzzle_camera()
	_setup_camera_zone()
	_assign_owner_recursive(self, owner_root)


func _assign_owner_recursive(node: Node, owner_root: Node) -> void:
	for ch: Node in node.get_children():
		ch.owner = owner_root
		if ch.scene_file_path.is_empty():
			_assign_owner_recursive(ch, owner_root)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		reset_ball_position()


func reset_ball_position() -> void:
	if ball != null and rail_manager != null:
		ball.global_position = rail_manager.grid_to_world(rail_manager.get_start_cell(), 0.75)
		ball.is_rolling = false
		ball._update_current_grid()
		if _hud_win_panel != null:
			_hud_win_panel.visible = false


func _setup_environment() -> void:
	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "SunLight"
	_sun_light.rotation_degrees = Vector3(-45, -35, 0)
	_sun_light.shadow_enabled = true
	_sun_light.light_energy = 1.25
	_sun_light.light_color = Color(1.0, 0.95, 0.82)
	add_child(_sun_light)

	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.38, 0.65, 0.95)
	sky_mat.sky_horizon_color = Color(0.85, 0.78, 0.65)
	sky_mat.ground_bottom_color = Color(0.65, 0.48, 0.28)
	sky_mat.ground_horizon_color = Color(0.85, 0.78, 0.65)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_world_env.environment = env
	add_child(_world_env)


func _on_day_night_changed(is_night: bool) -> void:
	if rail_manager != null:
		rail_manager.is_orange_mode = not is_night
	_update_sky_and_light(is_night)
	_update_hud_status(is_night)


func _update_sky_and_light(is_night: bool) -> void:
	if _sun_light == null or not is_inside_tree():
		return
	var t := create_tween()
	t.set_parallel(true)
	if is_night:
		t.tween_property(_sun_light, "light_energy", 0.58, 0.6)
		t.tween_property(_sun_light, "light_color", Color(0.55, 0.62, 0.90), 0.6)
		t.tween_property(_sun_light, "rotation_degrees", Vector3(-60, 45, 0), 0.6)
	else:
		t.tween_property(_sun_light, "light_energy", 1.35, 0.6)
		t.tween_property(_sun_light, "light_color", Color(1.0, 0.95, 0.82), 0.6)
		t.tween_property(_sun_light, "rotation_degrees", Vector3(-45, -35, 0), 0.6)


func _setup_rail_manager() -> void:
	rail_manager = RAIL_MGR_SCRIPT.new()
	rail_manager.name = "RailManager"
	rail_manager.level_index = level_index
	add_child(rail_manager)
	rail_manager.puzzle_solved.connect(_on_puzzle_solved)


func _setup_floor_and_grid() -> void:
	var gs: Vector2i = rail_manager.get_grid_size()
	var width_m := float(gs.x) * CELL_SIZE + 12.0
	var depth_m := float(gs.y) * CELL_SIZE + 12.0
	var center_x := float(gs.x - 1) * 0.5 * CELL_SIZE
	var center_z := float(gs.y - 1) * 0.5 * CELL_SIZE

	var floor_body := StaticBody3D.new()
	floor_body.name = "SandFloor"
	add_child(floor_body)

	var floor_col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(width_m, 1.0, depth_m)
	floor_col.shape = box_shape
	floor_col.position = Vector3(center_x, -0.5, center_z)
	floor_body.add_child(floor_col)

	var floor_mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(width_m, 1.0, depth_m)
	floor_mesh.mesh = box_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.88, 0.54)
	mat.roughness = 0.88
	floor_mesh.material_override = mat
	floor_mesh.position = Vector3(center_x, -0.5, center_z)
	floor_body.add_child(floor_mesh)

	var grid_group := Node3D.new()
	grid_group.name = "GridLines"
	add_child(grid_group)
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.75, 0.58, 0.14)
	line_mat.roughness = 0.9

	var grid_w := float(gs.x) * CELL_SIZE
	var grid_d := float(gs.y) * CELL_SIZE
	for cx in range(gs.x + 1):
		var x_pos := (float(cx) - 0.5) * CELL_SIZE
		var line := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.02, grid_d)
		line.mesh = bm
		line.material_override = line_mat
		line.position = Vector3(x_pos, 0.01, center_z)
		grid_group.add_child(line)

	for cz in range(gs.y + 1):
		var z_pos := (float(cz) - 0.5) * CELL_SIZE
		var line := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(grid_w, 0.02, 0.06)
		line.mesh = bm
		line.material_override = line_mat
		line.position = Vector3(center_x, 0.01, z_pos)
		grid_group.add_child(line)


func _setup_stations(owner_root: Node = null) -> void:
	var stations_group := Node3D.new()
	stations_group.name = "GrayStations"
	add_child(stations_group)

	var st_scene: PackedScene = load(ASSETS_DIR + "/gray_station.tscn")
	var mode := PackedScene.GEN_EDIT_STATE_INSTANCE if owner_root != null else PackedScene.GEN_EDIT_STATE_DISABLED

	for st: Vector2i in rail_manager.get_stations():
		var st_node: Node3D = st_scene.instantiate(mode) as Node3D
		st_node.name = "Station_r%d_c%d" % [st.y, st.x]
		st_node.position = rail_manager.grid_to_world(st, 0.06)
		stations_group.add_child(st_node)


func _setup_goal_and_totem(owner_root: Node = null) -> void:
	var goal_pos: Vector3 = rail_manager.grid_to_world(rail_manager.get_goal_cell(), 0.06)
	var mode := PackedScene.GEN_EDIT_STATE_INSTANCE if owner_root != null else PackedScene.GEN_EDIT_STATE_DISABLED

	var goal_scene: PackedScene = load(ASSETS_DIR + "/goal_platform.tscn")
	var goal_node: Node3D = goal_scene.instantiate(mode) as Node3D
	goal_node.name = "GoalPlatform"
	goal_node.position = goal_pos
	add_child(goal_node)

	totem = TOTEM_SCENE.instantiate(mode) as Node3D
	totem.name = "MiniSunMoonTotem"
	totem.position = goal_pos + Vector3(1.3, 0.1, -1.3)
	totem.scale = Vector3(0.5, 0.5, 0.5)
	add_child(totem)
	if totem.has_signal("activated"):
		totem.connect("activated", Callable(self, "_on_totem_activated"))


func _on_totem_activated(is_night: bool) -> void:
	if rail_manager != null:
		rail_manager.is_orange_mode = not is_night
	_update_sky_and_light(is_night)
	_update_hud_status(is_night)


func _setup_ball() -> void:
	ball = BALL_SCRIPT.new()
	ball.name = "PuzzleBall"
	ball.position = rail_manager.grid_to_world(rail_manager.get_start_cell(), 0.75)
	add_child(ball)
	ball.set_rail_manager(rail_manager)
	ball.reached_goal.connect(_on_puzzle_solved)


func _setup_player(owner_root: Node = null) -> void:
	var mode := PackedScene.GEN_EDIT_STATE_INSTANCE if owner_root != null else PackedScene.GEN_EDIT_STATE_DISABLED
	var foxy_inst: Node = FOXY_SCENE.instantiate(mode)
	foxy = foxy_inst as CharacterBody3D
	foxy.name = "Foxy3D"
	foxy.position = rail_manager.grid_to_world(rail_manager.get_player_start_cell(), 0.0)
	add_child(foxy)


## Tính vị trí camera bao quát toàn bộ màn chơi puzzle đặt ở trung tâm, hơi nghiêng & khóa cứng
func _compute_puzzle_camera_transform() -> Transform3D:
	var gs: Vector2i = rail_manager.get_grid_size()
	var center_x := float(gs.x - 1) * 0.5 * CELL_SIZE
	var center_z := float(gs.y - 1) * 0.5 * CELL_SIZE
	var board_center := Vector3(center_x, 0.0, center_z)

	var grid_w := float(gs.x) * CELL_SIZE
	var grid_d := float(gs.y) * CELL_SIZE
	var tan_half_v := tan(deg_to_rad(22.5)) # Tương ứng FOV 45°
	var dist := maxf(grid_d * 0.65, grid_w * 0.45) / tan_half_v

	var tilt_rad := deg_to_rad(20.0) # Góc hơi nghiêng 20° so với phương thẳng đứng (nhìn xuống ~70°)
	var cam_pos := board_center + Vector3(0.0, dist * cos(tilt_rad), dist * sin(tilt_rad))
	var look_dir := (board_center - cam_pos).normalized()
	return Transform3D(Basis.looking_at(look_dir, Vector3.UP), cam_pos)


func _setup_puzzle_camera() -> void:
	puzzle_camera = Camera3D.new()
	puzzle_camera.name = "PuzzleCamera"
	puzzle_camera.fov = 45.0
	puzzle_camera.near = 0.5
	puzzle_camera.far = 250.0
	_puzzle_cam_rest_transform = _compute_puzzle_camera_transform()
	puzzle_camera.transform = _puzzle_cam_rest_transform
	puzzle_camera.current = true
	add_child(puzzle_camera)


func _setup_camera_zone() -> void:
	var gs: Vector2i = rail_manager.get_grid_size()
	var center_x := float(gs.x - 1) * 0.5 * CELL_SIZE
	var center_z := float(gs.y - 1) * 0.5 * CELL_SIZE
	var grid_w := float(gs.x) * CELL_SIZE
	var grid_d := float(gs.y) * CELL_SIZE

	camera_zone = Area3D.new()
	camera_zone.name = "PuzzleCameraZone"
	camera_zone.monitoring = true
	camera_zone.monitorable = false
	camera_zone.position = Vector3(center_x, 4.0, center_z)
	add_child(camera_zone)

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(grid_w + 14.0, 14.0, grid_d + 14.0)
	col.shape = shape
	camera_zone.add_child(col)


func _connect_camera_zone() -> void:
	if camera_zone == null:
		return
	if not camera_zone.body_entered.is_connected(_on_camera_zone_entered):
		camera_zone.body_entered.connect(_on_camera_zone_entered)
	if not camera_zone.body_exited.is_connected(_on_camera_zone_exited):
		camera_zone.body_exited.connect(_on_camera_zone_exited)


func _is_player_body(body: Node) -> bool:
	return body != null and (body == foxy or body.is_in_group("player"))


func _on_camera_zone_entered(body: Node) -> void:
	if _is_player_body(body) and not _in_puzzle_camera_mode:
		_activate_puzzle_camera(false)


func _on_camera_zone_exited(body: Node) -> void:
	if _is_player_body(body):
		_restore_player_camera(body)


func _get_player_camera(player_node: Node = null) -> Camera3D:
	var p := player_node if player_node != null else foxy
	if p == null:
		return null
	return p.get_node_or_null("CameraPivot/Camera3D") as Camera3D


func _activate_puzzle_camera(immediate: bool = false) -> void:
	if puzzle_camera == null:
		return
	_in_puzzle_camera_mode = true

	var player_cam := _get_player_camera()
	var start_xform := player_cam.global_transform if (player_cam != null and player_cam.is_inside_tree()) else puzzle_camera.global_transform

	if player_cam != null:
		player_cam.current = false
	puzzle_camera.make_current()

	if _cam_tween != null and _cam_tween.is_valid():
		_cam_tween.kill()

	var target_global := global_transform * _puzzle_cam_rest_transform
	if immediate or not is_inside_tree():
		puzzle_camera.transform = _puzzle_cam_rest_transform
		return

	puzzle_camera.global_transform = start_xform
	_cam_tween = create_tween()
	_cam_tween.set_trans(Tween.TRANS_CUBIC)
	_cam_tween.set_ease(Tween.EASE_OUT)
	_cam_tween.tween_property(puzzle_camera, "global_transform", target_global, 0.55)


func _ensure_puzzle_camera_current() -> void:
	if _in_puzzle_camera_mode and puzzle_camera != null:
		var player_cam := _get_player_camera()
		if player_cam != null:
			player_cam.current = false
		puzzle_camera.make_current()


func _restore_player_camera(player_node: Node = null) -> void:
	_in_puzzle_camera_mode = false
	if _cam_tween != null and _cam_tween.is_valid():
		_cam_tween.kill()
	if puzzle_camera != null:
		puzzle_camera.current = false
	var player_cam := _get_player_camera(player_node)
	if player_cam != null:
		player_cam.make_current()


func _setup_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "PuzzleHUD"
	add_child(hud)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(20, 20)
	hud.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var title := Label.new()
	title.text = _get_level_title()
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	vb.add_child(title)

	_hud_status_label = Label.new()
	_hud_status_label.add_theme_font_size_override("font_size", 14)
	vb.add_child(_hud_status_label)

	var guide := Label.new()
	guide.text = "• [WASD / Mũi Tên]: Di chuyển con cáo Foxy\n• [Đứng sau bóng + E hoặc Chuột Trái (Quất Đuôi)]: Đẩy bóng đi\n• [Đứng tại Ô Đỏ + E hoặc Quất Đuôi]: Bật/Tắt Công tắc (Đêm %s / Ngày Cam)\n• [Phím R]: Đặt lại bóng về vạch xuất phát" % rail_manager.get_inactive_mode_name()
	guide.add_theme_font_size_override("font_size", 12)
	guide.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 0.9))
	vb.add_child(guide)

	_hud_win_panel = PanelContainer.new()
	_hud_win_panel.set_anchors_preset(Control.PRESET_CENTER)
	_hud_win_panel.visible = false
	hud.add_child(_hud_win_panel)

	var win_vb := VBoxContainer.new()
	win_vb.add_theme_constant_override("separation", 10)
	_hud_win_panel.add_child(win_vb)

	var win_lbl := Label.new()
	win_lbl.text = "🎉 CHÚC MỪNG! HOÀN THÀNH QUIZ %d! 🎉\nQuả bóng đã lăn an toàn về đích Ô Đỏ!" % level_index
	win_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_lbl.add_theme_font_size_override("font_size", 20)
	win_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
	win_vb.add_child(win_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Bấm phím [R] nếu bạn muốn thử chơi lại."
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 13)
	win_vb.add_child(sub_lbl)


func _get_level_title() -> String:
	match level_index:
		1:
			return "🏜️ QUIZ 1 (MÀN 1): 4 TRẠM XÁM & 4 KHÚC CUA TÍM/CAM"
		2:
			return "🏜️ QUIZ 2 (MÀN 2): 5 TRẠM XÁM & 5 KHÚC CUA HỒNG/CAM"
		3:
			return "🏜️ QUIZ 3 (MÀN 3): MÊ CUNG ĐỐI XỨNG 8 TRẠM XÁM"
		_:
			return "🏜️ MINI GAME ĐẨY BÓNG QUA RAY"


func _update_hud_status(is_night: bool) -> void:
	if _hud_status_label == null or rail_manager == null:
		return
	if is_night:
		var inactive_name := rail_manager.get_inactive_mode_name().to_upper()
		_hud_status_label.text = "🌙 ĐÊM - CÔNG TẮC TẮT (%s Đang Kích Hoạt)" % inactive_name
		_hud_status_label.add_theme_color_override("font_color", rail_manager.get_inactive_color())
	else:
		_hud_status_label.text = "☀️ NGÀY - CÔNG TẮC BẬT (RAY CAM Đang Kích Hoạt)"
		_hud_status_label.add_theme_color_override("font_color", Color(0.98, 0.55, 0.14))


func _on_puzzle_solved() -> void:
	if _hud_win_panel != null:
		_hud_win_panel.visible = true
