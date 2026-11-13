class_name RailPuzzleController
extends Node3D

## Scene Controller dùng chung cho các màn Mini-Game Đẩy Bóng Qua Ray theo GDD:
## - Quiz 1 (puzzle_level = 1): 10x11, 4 Trạm xám, Ray Tím (TẮT) <-> Ray Cam (BẬT), CELL_SIZE = 2.0m
## - Quiz 2 (puzzle_level = 2): 11x12, 5 Trạm xám, Ray Hồng (TẮT) <-> Ray Cam (BẬT), CELL_SIZE = 2.0m
##
## Chế độ kép (Dual Mode):
## - embedded_mode == false (Standalone / F6): Tạo Environment, SandFloor, DayNightZone, Foxy3D, HUD
## - embedded_mode == true (Nhúng vào desert_region_2.tscn): Bỏ qua các node trùng lặp,
##   chỉ giữ RailManager, bệ ray, bệ đích/trạm/totem, ResetPedestal, bóng, và phát signal puzzle_solved.

signal puzzle_solved

const BALL_SCRIPT := preload("res://levels/desert/rail_puzzle/puzzle_ball.gd")
const RAIL_MGR_SCRIPT := preload("res://levels/desert/rail_puzzle/puzzle_rail_manager.gd")
const TOTEM_SCRIPT := preload("res://components/puzzle/sun_moon_totem.gd")
const FOXY_SCENE := preload("res://entities/player_3d/foxy_3d.tscn")
const DAY_NIGHT_ZONE_SCRIPT := preload("res://components/day_night_zone.gd")

const PAD_START_PATH := "res://assets/models/puzzles/desert/rail_kit/pad_start_blue.glb"
const PAD_STATION_PATH := "res://assets/models/puzzles/desert/rail_kit/pad_station_grey.glb"
const PAD_GOAL_PATH := "res://assets/models/puzzles/desert/rail_kit/pad_goal_red.glb"
const TOTEM_MODEL_PATH := "res://assets/models/puzzles/desert/rail_kit/rail_day_night_totem.glb"
const RESET_PEDESTAL_PATH := "res://assets/models/puzzles/desert/desert_reset_pedestal.glb"

@export var embedded_mode: bool = false
@export var puzzle_level: int = 1:
	get:
		return level_index
	set(v):
		level_index = clampi(v, 1, 3)

@export_range(1, 3) var level_index: int = 1

var is_on: bool = false

var rail_manager: PuzzleRailManager
var ball: PuzzleBall
var totem: Node3D
var foxy: CharacterBody3D

var _hud_status_label: Label
var _hud_win_panel: PanelContainer
var _sun_light: DirectionalLight3D
var _world_env: WorldEnvironment
var _day_night_zone: Area3D


func _ready() -> void:
	if embedded_mode:
		_cleanup_standalone_nodes()

	# Thứ tự chuẩn: Luôn khởi tạo RailManager trước để các cấu hình ô lưới có sẵn
	_setup_rail_manager()

	if not embedded_mode:
		_setup_environment()
		_setup_floor_and_grid()
		_setup_day_night_zone()
		_setup_player()
		_setup_hud()

	_setup_pads_and_totem()
	_setup_reset_pedestal()
	_setup_ball()

	if not embedded_mode:
		_init_standalone_day_night()


func _cleanup_standalone_nodes() -> void:
	for node_name in ["SunLight", "WorldEnvironment", "SandFloor", "GridLines", "DayNightZone", "Foxy3D", "PuzzleHUD"]:
		var n := get_node_or_null(node_name)
		if n != null:
			remove_child(n)
			n.queue_free()

	foxy = null
	_sun_light = null
	_world_env = null
	_day_night_zone = null
	_hud_status_label = null
	_hud_win_panel = null


func _setup_rail_manager() -> void:
	if get_node_or_null("RailManager") != null:
		rail_manager = get_node("RailManager") as PuzzleRailManager
	else:
		rail_manager = RAIL_MGR_SCRIPT.new()
		rail_manager.name = "RailManager"
		add_child(rail_manager)

	rail_manager.puzzle_level = level_index
	rail_manager.cell_size = 2.0
	if not rail_manager.puzzle_solved.is_connected(_on_puzzle_solved):
		rail_manager.puzzle_solved.connect(_on_puzzle_solved)


func _setup_environment() -> void:
	if get_node_or_null("SunLight") != null:
		_sun_light = get_node("SunLight") as DirectionalLight3D
		_world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
		return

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


func _setup_floor_and_grid() -> void:
	if get_node_or_null("SandFloor") != null:
		return

	var gs := rail_manager.get_grid_size() if rail_manager != null else Vector2i(10, 11)
	var cs := rail_manager.get_cell_size() if rail_manager != null else 2.0
	var width_m := float(gs.x) * cs + 8.0
	var depth_m := float(gs.y) * cs + 8.0
	var center_x := float(gs.x - 1) * 0.5 * cs
	var center_z := float(gs.y - 1) * 0.5 * cs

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
	mat.albedo_color = Color(0.88, 0.78, 0.52)
	mat.roughness = 0.92
	floor_mesh.material_override = mat
	floor_mesh.position = Vector3(center_x, -0.5, center_z)
	floor_body.add_child(floor_mesh)


func _setup_day_night_zone() -> void:
	if get_node_or_null("DayNightZone") != null:
		_day_night_zone = get_node("DayNightZone") as Area3D
		return

	var gs := rail_manager.get_grid_size() if rail_manager != null else Vector2i(10, 11)
	var cs := rail_manager.get_cell_size() if rail_manager != null else 2.0
	var width_m := float(gs.x) * cs + 8.0
	var depth_m := float(gs.y) * cs + 8.0
	var center_x := float(gs.x - 1) * 0.5 * cs
	var center_z := float(gs.y - 1) * 0.5 * cs

	_day_night_zone = DAY_NIGHT_ZONE_SCRIPT.new()
	_day_night_zone.name = "DayNightZone"
	_day_night_zone.set("zone_name", "Khu Giải Đố Ray Sa Mạc")
	_day_night_zone.set("start_night", true)

	var col := CollisionShape3D.new()
	col.name = "ZoneCollision"
	var box := BoxShape3D.new()
	box.size = Vector3(width_m, 16.0, depth_m)
	col.shape = box
	col.position = Vector3(center_x, 8.0, center_z)
	_day_night_zone.add_child(col)

	add_child(_day_night_zone)


func _setup_player() -> void:
	if get_node_or_null("Foxy3D") != null:
		foxy = get_node("Foxy3D") as CharacterBody3D
		return

	var foxy_inst := FOXY_SCENE.instantiate()
	foxy = foxy_inst as CharacterBody3D
	foxy.name = "Foxy3D"
	var start_w := rail_manager.grid_to_world(rail_manager.get_start_cell()) if rail_manager != null else Vector3(16, 0, 2)
	foxy.position = start_w + Vector3(1.8, 0.0, 0.0)
	add_child(foxy)


func _setup_hud() -> void:
	if get_node_or_null("PuzzleHUD") != null:
		var existing_hud := get_node("PuzzleHUD")
		_hud_status_label = existing_hud.find_child("StatusLabel", true, false) as Label
		_hud_win_panel = existing_hud.find_child("WinPanel", true, false) as PanelContainer
		return

	var hud := CanvasLayer.new()
	hud.name = "PuzzleHUD"
	add_child(hud)

	var panel := PanelContainer.new()
	panel.name = "TopPanel"
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(24, 24)
	hud.add_child(panel)

	var vb := VBoxContainer.new()
	vb.name = "VBoxContainer"
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var title := Label.new()
	title.name = "TitleLabel"
	title.text = _get_level_title()
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	vb.add_child(title)

	_hud_status_label = Label.new()
	_hud_status_label.name = "StatusLabel"
	_hud_status_label.add_theme_font_size_override("font_size", 14)
	vb.add_child(_hud_status_label)

	var guide := Label.new()
	guide.name = "GuideLabel"
	guide.text = "• T / Chuột trái: Đẩy cầu\n• Q / Trụ giữa: Ngày ↔ Đêm\n• F / Bệ Reset: Đặt lại"
	guide.add_theme_font_size_override("font_size", 13)
	guide.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 0.95))
	vb.add_child(guide)

	_hud_win_panel = PanelContainer.new()
	_hud_win_panel.name = "WinPanel"
	_hud_win_panel.set_anchors_preset(Control.PRESET_CENTER)
	_hud_win_panel.visible = false
	hud.add_child(_hud_win_panel)

	var win_vb := VBoxContainer.new()
	win_vb.name = "WinVBox"
	win_vb.add_theme_constant_override("separation", 10)
	_hud_win_panel.add_child(win_vb)

	var win_lbl := Label.new()
	win_lbl.name = "WinLabel"
	win_lbl.text = "🎉 CHÚC MỪNG! HOÀN THÀNH QUIZ %d! 🎉\nQuả cầu năng lượng đã lăn an toàn về đích!" % level_index
	win_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_lbl.add_theme_font_size_override("font_size", 20)
	win_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
	win_vb.add_child(win_lbl)

	var sub_lbl := Label.new()
	sub_lbl.name = "SubLabel"
	sub_lbl.text = "Bấm phím [F] nếu bạn muốn thử chơi lại."
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 13)
	win_vb.add_child(sub_lbl)


func _setup_pads_and_totem() -> void:
	if rail_manager == null:
		return

	# 1. Bệ Start (pad_start_blue.glb)
	var start_pos := rail_manager.grid_to_world(rail_manager.get_start_cell(), 0.0)
	var start_pad := get_node_or_null("StartPad")
	if start_pad == null:
		start_pad = _create_pad_node("StartPad", PAD_START_PATH, start_pos, Vector3(1.86, 0.12, 1.86))
		add_child(start_pad)
	else:
		start_pad.position = start_pos

	# 2. Bệ Đích (pad_goal_red.glb) - Mặt trên sạch, KHÔNG đặt totem đè lên!
	var goal_pos := rail_manager.grid_to_world(rail_manager.get_goal_cell(), 0.0)
	var goal_pad := get_node_or_null("GoalPad")
	if goal_pad == null:
		goal_pad = get_node_or_null("GoalPlatform")
	if goal_pad == null:
		goal_pad = _create_pad_node("GoalPad", PAD_GOAL_PATH, goal_pos, Vector3(1.88, 0.12, 1.88))
		var aura := OmniLight3D.new()
		aura.name = "GoalAuraLight"
		aura.light_color = Color(0.95, 0.25, 0.2)
		aura.light_energy = 2.0
		aura.omni_range = 3.5
		aura.position = Vector3(0, 0.3, 0)
		goal_pad.add_child(aura)
		add_child(goal_pad)
	else:
		goal_pad.position = goal_pos

	# 3. Các bệ trạm xám (pad_station_grey.glb)
	var stations_group := get_node_or_null("GrayStations")
	if stations_group == null:
		stations_group = Node3D.new()
		stations_group.name = "GrayStations"
		add_child(stations_group)
		for st in rail_manager.get_station_cells():
			var st_pos := rail_manager.grid_to_world(st, 0.0)
			var pad := _create_pad_node("Station_%d_%d" % [st.x, st.y], PAD_STATION_PATH, st_pos, Vector3(1.80, 0.12, 1.80))
			stations_group.add_child(pad)

	# 4. Trụ Nhật Nguyệt (rail_day_night_totem.glb) đặt tại totem_cell giữa sân
	var totem_pos := rail_manager.grid_to_world(rail_manager.get_totem_cell(), 0.0)
	totem = get_node_or_null("SunMoonTotem")
	if totem == null:
		totem = get_node_or_null("MiniSunMoonTotem")
	if totem == null:
		totem = _create_totem_node("SunMoonTotem", totem_pos)
		add_child(totem)
	else:
		totem.position = totem_pos

	if totem != null and totem.has_signal("activated"):
		if not totem.is_connected("activated", Callable(self, "_on_totem_activated")):
			totem.connect("activated", Callable(self, "_on_totem_activated"))


func _create_pad_node(node_name: String, glb_path: String, pos: Vector3, col_size: Vector3) -> StaticBody3D:
	var pad := StaticBody3D.new()
	pad.name = node_name
	pad.position = pos

	if ResourceLoader.exists(glb_path):
		var pck := load(glb_path) as PackedScene
		if pck != null:
			var inst := pck.instantiate()
			inst.name = "Model"
			pad.add_child(inst)

	# Collider mỏng dẹt khớp Y=0 (Review Focus #3: chiều cao bề mặt <= 0.16m)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = col_size
	cs.shape = box
	cs.position = Vector3(0.0, col_size.y * 0.5, 0.0)
	pad.add_child(cs)

	return pad


func _create_totem_node(node_name: String, pos: Vector3) -> StaticBody3D:
	var tot := TOTEM_SCRIPT.new()
	tot.name = node_name
	tot.position = pos

	var vis := Node3D.new()
	vis.name = "Visual"
	tot.add_child(vis)

	if ResourceLoader.exists(TOTEM_MODEL_PATH):
		var pck := load(TOTEM_MODEL_PATH) as PackedScene
		if pck != null:
			var inst := pck.instantiate()
			inst.name = "TotemModel"
			vis.add_child(inst)

	var light := OmniLight3D.new()
	light.name = "OmniLight3D"
	light.position = Vector3(0, 1.8, 0)
	light.light_color = Color(0.32, 0.78, 1.0)
	light.light_energy = 2.0
	light.omni_range = 5.0
	tot.add_child(light)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new()
	cyl.height = 2.4
	cyl.radius = 0.5
	cs.shape = cyl
	cs.position = Vector3(0, 1.2, 0)
	tot.add_child(cs)

	return tot


func _setup_reset_pedestal() -> void:
	var reset_node := get_node_or_null("ResetPedestal")
	if reset_node != null:
		return

	var start_pos := rail_manager.grid_to_world(rail_manager.get_start_cell(), 0.0)
	var pedestal_pos := start_pos + Vector3(2.5, 0.0, 0.0)

	var pedestal := StaticBody3D.new()
	pedestal.name = "ResetPedestal"
	pedestal.position = pedestal_pos
	pedestal.add_to_group("tail_hittable")

	if ResourceLoader.exists(RESET_PEDESTAL_PATH):
		var pck := load(RESET_PEDESTAL_PATH) as PackedScene
		if pck != null:
			var inst := pck.instantiate()
			inst.name = "PedestalModel"
			pedestal.add_child(inst)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.1, 0.9)
	cs.shape = box
	cs.position = Vector3(0, 0.55, 0)
	pedestal.add_child(cs)

	if ResourceLoader.exists("res://levels/desert/rail_puzzle/reset_pedestal.gd"):
		pedestal.set_script(load("res://levels/desert/rail_puzzle/reset_pedestal.gd"))

	add_child(pedestal)


func _setup_ball() -> void:
	if get_node_or_null("PuzzleBall") != null:
		ball = get_node("PuzzleBall") as PuzzleBall
	else:
		ball = BALL_SCRIPT.new()
		ball.name = "PuzzleBall"
		add_child(ball)

	var ball_y := rail_manager.ball_y_offset if rail_manager != null else 0.65
	ball.position = rail_manager.grid_to_world(rail_manager.get_start_cell(), ball_y)
	ball.set_rail_manager(rail_manager)
	if not ball.reached_goal.is_connected(_on_puzzle_solved):
		ball.reached_goal.connect(_on_puzzle_solved)


func _init_standalone_day_night() -> void:
	var dn: Node = get_node_or_null("/root/DayNight") if is_inside_tree() else null
	if dn != null:
		if not bool(dn.get("is_night")):
			if dn.has_method("toggle"):
				dn.call("toggle")
		if dn.has_signal("time_changed"):
			if not dn.is_connected("time_changed", Callable(self, "_on_day_night_changed")):
				dn.connect("time_changed", Callable(self, "_on_day_night_changed"))
		_on_day_night_changed(bool(dn.get("is_night")))
	else:
		if rail_manager != null:
			rail_manager.set_night_state(true, false)
		_update_sky_and_light(true)
		_update_hud_status(true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		reset_ball_position()


func reset_ball_position() -> void:
	if ball != null and rail_manager != null:
		var ball_y := rail_manager.ball_y_offset
		ball.global_position = rail_manager.grid_to_world(rail_manager.get_start_cell(), ball_y)
		ball.is_rolling = false
		ball._update_current_grid()
		if _hud_win_panel != null:
			_hud_win_panel.visible = false


func _on_puzzle_solved() -> void:
	is_on = true
	puzzle_solved.emit()
	if _hud_win_panel != null:
		_hud_win_panel.visible = true

	var goal_node := get_node_or_null("GoalPad")
	if goal_node == null:
		goal_node = get_node_or_null("GoalPlatform")
	if goal_node != null:
		var aura := goal_node.get_node_or_null("GoalAuraLight") as OmniLight3D
		if aura != null:
			aura.light_color = Color(1.0, 0.85, 0.2)
			aura.light_energy = 5.0


func _on_totem_activated(is_night: bool) -> void:
	var dn: Node = get_node_or_null("/root/DayNight") if is_inside_tree() else null
	if dn != null and bool(dn.get("is_switching")):
		return

	if rail_manager != null:
		rail_manager.set_night_state(is_night, true)
	if _day_night_zone != null:
		_day_night_zone.set("zone_night", is_night)

	_update_sky_and_light(is_night)
	_update_hud_status(is_night)


func _on_day_night_changed(is_night: bool) -> void:
	if rail_manager != null:
		rail_manager.set_night_state(is_night, true)
	if _day_night_zone != null:
		_day_night_zone.set("zone_night", is_night)
	_update_sky_and_light(is_night)
	_update_hud_status(is_night)


func _update_sky_and_light(is_night: bool) -> void:
	if _sun_light == null or not is_inside_tree():
		return
	var t := create_tween()
	t.set_parallel(true)
	if is_night:
		t.tween_property(_sun_light, "light_energy", 0.55, 0.5)
		t.tween_property(_sun_light, "light_color", Color(0.55, 0.62, 0.90), 0.5)
		t.tween_property(_sun_light, "rotation_degrees", Vector3(-60, 45, 0), 0.5)
	else:
		t.tween_property(_sun_light, "light_energy", 1.35, 0.5)
		t.tween_property(_sun_light, "light_color", Color(1.0, 0.95, 0.82), 0.5)
		t.tween_property(_sun_light, "rotation_degrees", Vector3(-45, -35, 0), 0.5)


func _update_hud_status(is_night: bool) -> void:
	if _hud_status_label == null or rail_manager == null:
		return
	if is_night:
		var inactive_name := rail_manager.get_inactive_mode_name().to_upper()
		_hud_status_label.text = "🌙 TRẠNG THÁI ĐÊM (%s Đang Kích Hoạt)" % inactive_name
		_hud_status_label.add_theme_color_override("font_color", rail_manager.get_inactive_color())
	else:
		_hud_status_label.text = "☀️ TRẠNG THÁI NGÀY (RAY CAM Đang Kích Hoạt)"
		_hud_status_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.2))


func _get_level_title() -> String:
	match level_index:
		1:
			return "🏜️ QUIZ 1: BỐN TRẠM DỪNG & KHÚC CUA TÍM / CAM"
		2:
			return "🏜️ QUIZ 2: MẠNG LƯỚI 5 TRẠM & CHUYỂN MẠCH HỒNG / CAM"
		3:
			return "🏜️ QUIZ 3: MÊ CUNG ĐỐI XỨNG 8 TRẠM DỪNG"
		_:
			return "🏜️ MINI GAME ĐẨY BÓNG QUA RAY"


## Dựng toàn bộ cây Node 3D hoàn chỉnh cho việc bake PackedScene
func build_scene_nodes(owner_root: Node = self) -> void:
	_setup_rail_manager()
	rail_manager.build_for_editor()
	_setup_environment()
	_setup_floor_and_grid()
	_setup_day_night_zone()
	_setup_player()
	_setup_hud()
	_setup_pads_and_totem()
	_setup_reset_pedestal()
	_setup_ball()
	ball._build_visuals()
	_assign_owner_recursive(self, owner_root)


func _assign_owner_recursive(node: Node, owner_root: Node) -> void:
	for ch: Node in node.get_children():
		ch.owner = owner_root
		# Dừng đệ quy ở biên các scene con (.glb / .tscn) để không làm vỡ liên kết kế thừa
		# và không bị nhồi megabytes ArrayMesh vertex buffers trực tiếp vào file .tscn
		if ch.scene_file_path.is_empty():
			_assign_owner_recursive(ch, owner_root)
