extends Node3D

## Scene Controller dùng chung cho 3 màn Mini-Game Đẩy Bóng Qua Ray theo GDD:
## - Quiz 1 (level_index = 1): 10x11, 4 Trạm xám, Ray Tím (TẮT) <-> Ray Cam (BẬT)
## - Quiz 2 (level_index = 2): 10x11, 5 Trạm xám, Ray Hồng (TẮT) <-> Ray Cam (BẬT)
## - Quiz 3 (level_index = 3): 13x12, 8 Trạm xám đối xứng, Ray Hồng (TẮT) <-> Ray Cam (BẬT)

const CELL_SIZE := 4.0
const BALL_SCRIPT := preload("res://levels/desert/rail_puzzle/puzzle_ball.gd")
const RAIL_MGR_SCRIPT := preload("res://levels/desert/rail_puzzle/puzzle_rail_manager.gd")
const TOTEM_SCENE := preload("res://entities/objects/desert/sun_moon_totem.tscn")
const FOXY_SCENE := preload("res://entities/player_3d/foxy_3d.tscn")

@export_range(1, 3) var level_index: int = 1

var rail_manager: RAIL_MGR_SCRIPT
var ball: BALL_SCRIPT
var totem: Node3D
var foxy: CharacterBody3D

var _hud_status_label: Label
var _hud_win_panel: PanelContainer
var _sun_light: DirectionalLight3D
var _world_env: WorldEnvironment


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

	_setup_hud()

	# Khởi tạo trạng thái mặc định là TẮT (is_night = true -> Ray Tím ở Màn 1, Ray Hồng ở Màn 2 & 3)
	var dn: Node = get_node_or_null("/root/DayNight") if is_inside_tree() else null
	if dn != null:
		if not bool(dn.get("is_night")):
			if dn.has_method("toggle"):
				dn.call("toggle")
		if dn.has_signal("time_changed"):
			dn.connect("time_changed", Callable(self, "_on_day_night_changed"))
		_on_day_night_changed(bool(dn.get("is_night")))
	else:
		rail_manager.is_orange_mode = false
		_update_sky_and_light(true)
		_update_hud_status(true)


## Dựng toàn bộ cây Node 3D sẵn vào scene để mở trong Godot Editor nhìn thấy trực tiếp!
func bake_scene_nodes(owner_root: Node) -> void:
	_setup_environment()
	_setup_rail_manager()
	rail_manager.build_for_editor()
	_setup_floor_and_grid()
	_setup_stations()
	_setup_goal_and_totem()
	_setup_ball()
	ball._build_visuals()
	_setup_player()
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
		t.tween_property(_sun_light, "light_energy", 0.55, 0.6)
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
	var width_m := float(gs.x) * CELL_SIZE + 16.0
	var depth_m := float(gs.y) * CELL_SIZE + 16.0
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
	mat.albedo_color = Color(0.92, 0.84, 0.52) # Nền cát vàng theo GDD
	mat.roughness = 0.88
	floor_mesh.material_override = mat
	floor_mesh.position = Vector3(center_x, -0.5, center_z)
	floor_body.add_child(floor_mesh)

	# Kẻ vạch lưới 4m x 4m để người chơi dễ nhìn ô theo bản thiết kế GDD
	var grid_group := Node3D.new()
	grid_group.name = "GridLines"
	add_child(grid_group)
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.68, 0.58, 0.22)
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


func _setup_stations() -> void:
	var stations_group := Node3D.new()
	stations_group.name = "GrayStations"
	add_child(stations_group)

	for st: Vector2i in rail_manager.get_stations():
		var w_pos: Vector3 = rail_manager.grid_to_world(st, 0.05)
		var st_node := Node3D.new()
		st_node.name = "Station_%d_%d" % [st.y, st.x]
		st_node.position = w_pos

		var base := MeshInstance3D.new()
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(3.8, 0.15, 3.8)
		base.mesh = b_mesh
		var b_mat := StandardMaterial3D.new()
		b_mat.albedo_color = Color(0.50, 0.50, 0.54)
		b_mat.metallic = 0.35
		b_mat.roughness = 0.6
		base.material_override = b_mat
		st_node.add_child(base)

		var rim := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.0
		cyl.bottom_radius = 1.1
		cyl.height = 0.18
		rim.mesh = cyl
		var r_mat := StandardMaterial3D.new()
		r_mat.albedo_color = Color(0.32, 0.32, 0.36)
		rim.material_override = r_mat
		rim.position.y = 0.02
		st_node.add_child(rim)

		stations_group.add_child(st_node)


func _setup_goal_and_totem() -> void:
	var goal_pos: Vector3 = rail_manager.grid_to_world(rail_manager.get_goal_cell(), 0.05)

	var goal_node := Node3D.new()
	goal_node.name = "GoalPlatform"
	goal_node.position = goal_pos
	add_child(goal_node)

	var red_base := MeshInstance3D.new()
	var r_mesh := BoxMesh.new()
	r_mesh.size = Vector3(3.8, 0.20, 3.8)
	red_base.mesh = r_mesh
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.92, 0.20, 0.16)
	r_mat.emission_enabled = true
	r_mat.emission = Color(0.85, 0.16, 0.12)
	r_mat.emission_energy_multiplier = 1.15
	red_base.material_override = r_mat
	goal_node.add_child(red_base)

	var cup := MeshInstance3D.new()
	var c_mesh := CylinderMesh.new()
	c_mesh.top_radius = 1.1
	c_mesh.bottom_radius = 1.2
	c_mesh.height = 0.25
	cup.mesh = c_mesh
	var c_mat := StandardMaterial3D.new()
	c_mat.albedo_color = Color(0.68, 0.12, 0.10)
	cup.material_override = c_mat
	cup.position.y = 0.03
	goal_node.add_child(cup)

	totem = TOTEM_SCENE.instantiate()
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


func _setup_player() -> void:
	var foxy_inst := FOXY_SCENE.instantiate()
	foxy = foxy_inst as CharacterBody3D
	foxy.name = "Foxy3D"
	# Đặt Foxy ở phía trên/phải quả bóng (hàng trống 0 hoặc cột trống) để tiếp cận dễ dàng
	var start_w: Vector3 = rail_manager.grid_to_world(rail_manager.get_start_cell())
	var offset: Vector3 = Vector3(0.0, 0.0, -3.4) if level_index == 3 else Vector3(3.2, 0.0, 0.0)
	foxy.position = start_w + offset
	add_child(foxy)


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
	guide.text = "• [WASD / Mũi Tên]: Di chuyển con cáo Foxy\n• [Đứng sau bóng + E hoặc Chuột Trái (Quất Đuôi)]: Đẩy bóng đi\n• [Đứng tại Ô Đỏ + E hoặc Quất Đuôi]: Bật/Tắt Công tắc (Đổi %s / Ray CAM)\n• [Phím R]: Đặt lại bóng về vạch xuất phát" % rail_manager.get_inactive_mode_name()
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
			return "🏜️ QUIZ 1 (MÀN 1): BỐN TRẠM DỪNG & KHÚC CUA TÍM/CAM"
		2:
			return "🏜️ QUIZ 2 (MÀN 2): MẠNG LƯỚI 5 TRẠM & CHUYỂN MẠCH HỒNG/CAM"
		3:
			return "🏜️ QUIZ 3 (MÀN 3): MÊ CUNG ĐỐI XỨNG 8 TRẠM DỪNG"
		_:
			return "🏜️ MINI GAME ĐẨY BÓNG QUA RAY"


func _update_hud_status(is_night: bool) -> void:
	if _hud_status_label == null or rail_manager == null:
		return
	if is_night:
		var inactive_name := rail_manager.get_inactive_mode_name().to_upper()
		_hud_status_label.text = "🌙 CÔNG TẮC TẮT (%s Đang Kích Hoạt)" % inactive_name
		_hud_status_label.add_theme_color_override("font_color", rail_manager.get_inactive_color())
	else:
		_hud_status_label.text = "☀️ CÔNG TẮC BẬT (RAY CAM Đang Kích Hoạt)"
		_hud_status_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.2))


func _on_puzzle_solved() -> void:
	if _hud_win_panel != null:
		_hud_win_panel.visible = true
