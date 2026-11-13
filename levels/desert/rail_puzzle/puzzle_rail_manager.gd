class_name PuzzleRailManager
extends Node3D

## Quản lý toàn bộ hệ thống đường ray và logic 3 màn Mini-game Đẩy Bóng Qua Ray:
## - Đối chiếu 100% theo bố cục, tọa độ (r, c) và hướng PIPE_TRANSITIONS của bản web chuẩn.
## - Dùng bộ asset 3 loại trong res://levels/desert/rail_puzzle/assets/:
##     1. Loại Cố Định (FixedRails)
##     2. Loại Đêm / TẮT (NightSwitchRails - Tím ở Màn 1, Hồng ở Màn 2 & 3)
##     3. Loại Ngày / BẬT (DaySwitchRails - Cam)

signal mode_changed(is_orange: bool)
signal puzzle_solved

const CELL_SIZE := 4.0
const ASSETS_DIR := "res://levels/desert/rail_puzzle/assets"

# Quy ước hướng trùng khớp với HTML/GDD:
# UP    = Vector2i(0, -1)  (dr = -1, dc =  0)
# DOWN  = Vector2i(0,  1)  (dr = +1, dc =  0)
# LEFT  = Vector2i(-1, 0)  (dr =  0, dc = -1)
# RIGHT = Vector2i(1,  0)  (dr =  0, dc = +1)
const DIR_UP := Vector2i(0, -1)
const DIR_DOWN := Vector2i(0, 1)
const DIR_LEFT := Vector2i(-1, 0)
const DIR_RIGHT := Vector2i(1, 0)

# Bảng chuyển hướng bóng chuẩn xác theo PIPE_TRANSITIONS trong bản thiết kế web
const PIPE_TRANSITIONS := {
	"NS":     { DIR_DOWN: DIR_DOWN,  DIR_UP: DIR_UP },
	"WE":     { DIR_RIGHT: DIR_RIGHT, DIR_LEFT: DIR_LEFT },
	"NW":     { DIR_DOWN: DIR_LEFT,  DIR_RIGHT: DIR_UP },
	"NE":     { DIR_DOWN: DIR_RIGHT, DIR_LEFT: DIR_UP },
	"SW":     { DIR_UP: DIR_LEFT,    DIR_RIGHT: DIR_DOWN },
	"SE":     { DIR_UP: DIR_RIGHT,   DIR_LEFT: DIR_DOWN },
	"DEAD_S": { DIR_DOWN: Vector2i.ZERO },
	"DEAD_W": { DIR_LEFT: Vector2i.ZERO },
}

@export_range(1, 3) var level_index: int = 1

@export var is_orange_mode: bool = false:
	set(v):
		is_orange_mode = v
		_update_switches_visual()
		mode_changed.emit(is_orange_mode)

var _rows: int = 11
var _cols: int = 10
var _start_cell: Vector2i = Vector2i(8, 1)
var _player_start_cell: Vector2i = Vector2i(4, 5)
var _goal_cell: Vector2i = Vector2i(5, 5)
var _stations: Array[Vector2i] = []
var _tracks: Dictionary = {}   # Vector2i(c, r) -> String (pipe)
var _switches: Dictionary = {} # Vector2i(c, r) -> { "off": String, "on": String }

var _fixed_rails_group: Node3D
var _night_rails_group: Node3D
var _day_rails_group: Node3D
var _visuals_built := false


func _ready() -> void:
	_load_level_layout()
	if get_node_or_null("FixedRails") != null:
		_fixed_rails_group = get_node("FixedRails") as Node3D
		_night_rails_group = get_node("NightSwitchRails") as Node3D
		_day_rails_group = get_node("DaySwitchRails") as Node3D
	else:
		_build_rail_visuals(null)
	_visuals_built = true
	_update_switches_visual()

	var dn: Node = get_node_or_null("/root/DayNight") if is_inside_tree() else null
	if dn != null:
		if dn.has_signal("time_changed"):
			dn.connect("time_changed", Callable(self, "_on_day_night_changed"))
		is_orange_mode = not bool(dn.get("is_night"))


func build_for_editor(owner_root: Node) -> void:
	_load_level_layout()
	if get_node_or_null("FixedRails") == null:
		_build_rail_visuals(owner_root)
	_visuals_built = true
	_update_switches_visual()


func get_grid_size() -> Vector2i:
	return Vector2i(_cols, _rows)


func get_start_cell() -> Vector2i:
	return _start_cell


func get_player_start_cell() -> Vector2i:
	return _player_start_cell


func get_goal_cell() -> Vector2i:
	return _goal_cell


func get_stations() -> Array[Vector2i]:
	return _stations


func get_inactive_mode_name() -> String:
	return "Ray TÍM" if level_index == 1 else "Ray HỒNG"


func get_inactive_color() -> Color:
	if level_index == 1:
		return Color(0.55, 0.16, 0.85)
	return Color(0.93, 0.28, 0.60)


func _on_day_night_changed(is_night: bool) -> void:
	is_orange_mode = not is_night


func grid_to_world(cell: Vector2i, y: float = 0.22) -> Vector3:
	return Vector3(float(cell.x) * CELL_SIZE, y, float(cell.y) * CELL_SIZE)


func world_to_grid(world_pos: Vector3) -> Vector2i:
	return Vector2i(
		int(round(world_pos.x / CELL_SIZE)),
		int(round(world_pos.z / CELL_SIZE))
	)


func is_station(cell: Vector2i) -> bool:
	return cell in _stations


func is_goal(cell: Vector2i) -> bool:
	return cell == _goal_cell


func get_active_pipe_at(cell: Vector2i) -> String:
	if _switches.has(cell):
		var sw: Dictionary = _switches[cell]
		return str(sw["on"]) if is_orange_mode else str(sw["off"])
	if _tracks.has(cell):
		return str(_tracks[cell])
	return ""


func can_ball_enter_cell(cell: Vector2i, move_dir: Vector2i) -> bool:
	if cell.x < 0 or cell.x >= _cols or cell.y < 0 or cell.y >= _rows:
		return false
	if is_goal(cell) or is_station(cell):
		return true
	var pipe := get_active_pipe_at(cell)
	if pipe.is_empty():
		return false
	var trans: Dictionary = PIPE_TRANSITIONS.get(pipe, {})
	return trans.has(move_dir)


func can_roll(from_cell: Vector2i, push_dir: Vector2i) -> bool:
	return not compute_roll_path(from_cell, push_dir).is_empty()


## Tính toán đường đi của bóng khớp 100% thuật toán `pushBall` trong bản thiết kế web
func compute_roll_path(from_cell: Vector2i, push_dir: Vector2i) -> Array[Vector3]:
	var next_cell := from_cell + push_dir
	if not can_ball_enter_cell(next_cell, push_dir):
		return []

	var path_cells: Array[Vector2i] = [from_cell]
	var cur := from_cell
	var cur_dir := push_dir

	for _step in range(60):
		var nr_cell := cur + cur_dir
		if not can_ball_enter_cell(nr_cell, cur_dir):
			break

		cur = nr_cell
		path_cells.append(cur)

		if is_goal(cur) or is_station(cur):
			break

		var pipe := get_active_pipe_at(cur)
		if pipe.is_empty():
			break
		var trans: Dictionary = PIPE_TRANSITIONS.get(pipe, {})
		if not trans.has(cur_dir):
			break
		var next_dir: Vector2i = trans[cur_dir]
		if next_dir == Vector2i.ZERO: # DEAD_S / DEAD_W -> STOP tại chính ô đó
			break
		cur_dir = next_dir

	if path_cells.size() <= 1:
		return []

	return _build_smooth_waypoints(path_cells)


func _build_smooth_waypoints(cells: Array[Vector2i]) -> Array[Vector3]:
	if cells.size() <= 1:
		return []
	if cells.size() == 2:
		return [grid_to_world(cells[0], 0.75), grid_to_world(cells[1], 0.75)]

	var pts: Array[Vector3] = []
	pts.append(grid_to_world(cells[0], 0.75))

	for i in range(1, cells.size() - 1):
		var prev_c := cells[i - 1]
		var curr_c := cells[i]
		var next_c := cells[i + 1]

		var in_dir := Vector3(float(curr_c.x - prev_c.x), 0.0, float(curr_c.y - prev_c.y)).normalized()
		var out_dir := Vector3(float(next_c.x - curr_c.x), 0.0, float(next_c.y - curr_c.y)).normalized()
		var center := grid_to_world(curr_c, 0.75)

		if in_dir.dot(out_dir) > 0.95:
			pts.append(center)
		else:
			var p_enter := center - in_dir * (CELL_SIZE * 0.35)
			var p_exit := center + out_dir * (CELL_SIZE * 0.35)
			for step in range(5):
				var t := float(step) / 4.0
				var q0 := p_enter.lerp(center, t)
				var q1 := center.lerp(p_exit, t)
				pts.append(q0.lerp(q1, t))

	pts.append(grid_to_world(cells[-1], 0.75))
	return pts


# =====================================================================
# DỮ LIỆU CHÍNH XÁC TỪNG Ô (r, c) -> Vector2i(c, r) TỪ BẢN WEB CHUẨN
# =====================================================================

func _load_level_layout() -> void:
	_stations.clear()
	_tracks.clear()
	_switches.clear()

	match level_index:
		1:
			_load_level_1()
		2:
			_load_level_2()
		3:
			_load_level_3()


func _tr(r: int, c: int, pipe: String) -> void:
	_tracks[Vector2i(c, r)] = pipe


func _sw(r: int, c: int, off_pipe: String, on_pipe: String) -> void:
	_switches[Vector2i(c, r)] = { "off": off_pipe, "on": on_pipe }


func _st(r: int, c: int) -> void:
	_stations.append(Vector2i(c, r))


func _load_level_1() -> void:
	_rows = 11
	_cols = 10
	_start_cell = Vector2i(8, 1)         # (r=1, c=8)
	_player_start_cell = Vector2i(4, 5)  # (r=5, c=4)
	_goal_cell = Vector2i(5, 5)          # (r=5, c=5)

	# 4 Trạm xám
	_st(3, 7); _st(4, 1); _st(5, 3); _st(9, 6)

	# Đường ray cố định
	_tr(3, 1, "SE"); _tr(3, 2, "WE"); _tr(3, 3, "WE")
	_tr(2, 4, "NS"); _tr(1, 4, "SE"); _tr(1, 5, "WE"); _tr(1, 6, "WE"); _tr(1, 7, "WE")
	_tr(3, 5, "WE"); _tr(3, 6, "WE")
	_tr(4, 7, "NS")
	_tr(5, 8, "NW"); _tr(4, 8, "NS"); _tr(3, 8, "NS"); _tr(2, 8, "NS")
	_tr(6, 7, "NS"); _tr(7, 7, "NS"); _tr(8, 7, "DEAD_S")
	_tr(8, 6, "NS"); _tr(7, 6, "NS"); _tr(6, 6, "NS"); _tr(5, 6, "SE")
	_tr(5, 1, "NS"); _tr(6, 1, "NS"); _tr(7, 1, "NS"); _tr(8, 1, "NE")
	_tr(7, 2, "NS"); _tr(6, 2, "NS"); _tr(5, 2, "SE")
	_tr(9, 2, "DEAD_S")
	_tr(6, 3, "NS"); _tr(7, 3, "NS")
	_tr(9, 3, "NE"); _tr(9, 4, "WE"); _tr(9, 5, "WE")
	_tr(8, 4, "WE"); _tr(8, 5, "NW"); _tr(7, 5, "NS"); _tr(6, 5, "NS")

	# 4 Khúc cua chuyển mạch Tím (OFF) / Cam (ON)
	_sw(3, 4, "NW", "NE")
	_sw(5, 7, "NW", "NE")
	_sw(8, 2, "NW", "SW")
	_sw(8, 3, "NS", "SE")


func _load_level_2() -> void:
	_rows = 11
	_cols = 10
	_start_cell = Vector2i(8, 1)         # (r=1, c=8)
	_player_start_cell = Vector2i(5, 5)  # (r=5, c=5)
	_goal_cell = Vector2i(4, 5)          # (r=5, c=4)

	# 5 Trạm xám
	_st(2, 7); _st(3, 3); _st(3, 5); _st(7, 4); _st(7, 7)

	# Đường ray cố định
	_tr(1, 7, "WE"); _tr(1, 6, "WE"); _tr(1, 5, "WE"); _tr(1, 4, "WE")
	_tr(1, 3, "WE"); _tr(1, 2, "WE"); _tr(1, 1, "SE"); _tr(2, 1, "NS")
	_tr(3, 1, "NE"); _tr(3, 2, "WE")
	_tr(2, 4, "SE"); _tr(2, 5, "WE"); _tr(2, 6, "WE")
	_tr(7, 8, "NW"); _tr(6, 8, "NS"); _tr(5, 8, "NS"); _tr(4, 8, "NS"); _tr(3, 8, "NS"); _tr(2, 8, "NS")
	_tr(3, 7, "NS"); _tr(4, 7, "NS"); _tr(6, 7, "NS")
	_tr(4, 5, "NS"); _tr(5, 5, "NS"); _tr(6, 5, "NS")
	_tr(7, 6, "WE")
	_tr(4, 3, "NS")
	_tr(4, 4, "NS")
	_tr(6, 2, "NS"); _tr(7, 2, "NE"); _tr(7, 3, "WE")
	_tr(5, 1, "DEAD_W")
	_tr(8, 5, "NW"); _tr(8, 4, "WE"); _tr(8, 3, "DEAD_W")

	# 5 Khúc cua chuyển mạch Hồng (OFF) / Cam (ON)
	_sw(3, 4, "SE", "NW")
	_sw(5, 7, "NS", "SW")
	_sw(7, 5, "SE", "NW")
	_sw(5, 2, "SE", "SW")
	_sw(5, 3, "NW", "WE")


func _load_level_3() -> void:
	_rows = 12
	_cols = 13
	_start_cell = Vector2i(6, 1)         # (r=1, c=6)
	_player_start_cell = Vector2i(7, 8)  # (r=8, c=7)
	_goal_cell = Vector2i(6, 8)          # (r=8, c=6)

	# 8 Trạm xám đối xứng
	_st(1, 2); _st(5, 1); _st(5, 4); _st(7, 2)
	_st(1, 10); _st(5, 8); _st(5, 11); _st(7, 10)

	# Đường ray cố định
	_tr(2, 6, "NS")
	_tr(3, 5, "WE"); _tr(3, 4, "NE"); _tr(2, 4, "NS"); _tr(1, 4, "SW"); _tr(1, 3, "WE")
	_tr(3, 7, "WE"); _tr(3, 8, "NW"); _tr(2, 8, "NS"); _tr(1, 8, "SE"); _tr(1, 9, "WE")
	_tr(2, 2, "NS"); _tr(3, 2, "NS"); _tr(5, 2, "NS"); _tr(6, 2, "NS"); _tr(4, 1, "SE")
	_tr(2, 10, "NS"); _tr(3, 10, "NS"); _tr(5, 10, "NS"); _tr(6, 10, "NS"); _tr(4, 11, "SW")
	_tr(6, 1, "NS"); _tr(7, 1, "NS"); _tr(8, 1, "NE"); _tr(8, 2, "WE"); _tr(8, 3, "WE"); _tr(8, 4, "NW"); _tr(7, 3, "WE")
	_tr(6, 11, "NS"); _tr(7, 11, "NS"); _tr(8, 11, "NW"); _tr(8, 10, "WE"); _tr(8, 9, "WE"); _tr(8, 8, "NE"); _tr(7, 9, "WE")
	_tr(5, 5, "WE"); _tr(5, 6, "SW"); _tr(5, 7, "SE"); _tr(6, 7, "NW")
	_tr(6, 5, "SE"); _tr(7, 5, "NS"); _tr(8, 5, "NS")
	_tr(9, 6, "NW"); _tr(10, 5, "DEAD_S")

	# 10 ô Công tắc Hồng (OFF) / Cam (ON)
	_sw(3, 6, "NW", "NE")
	_sw(4, 2, "NS", "NW")
	_sw(4, 10, "NE", "NS")
	_sw(6, 4, "SW", "NS")
	_sw(7, 4, "NW", "NS")
	_sw(6, 8, "NS", "NS")
	_sw(7, 8, "NE", "NS")
	_sw(6, 6, "WE", "NS")
	_sw(7, 6, "NS", "NE")
	_sw(9, 5, "NE", "NS")


# =====================================================================
# SPAWN CÁC PREFAB ĐƯỜNG RAY TỪ THƯ MỤC ASSETS (NHẸ & SẠCH)
# =====================================================================

func _build_rail_visuals(owner_root: Node) -> void:
	_fixed_rails_group = Node3D.new()
	_fixed_rails_group.name = "FixedRails"
	add_child(_fixed_rails_group)
	if owner_root != null:
		_fixed_rails_group.owner = owner_root

	_night_rails_group = Node3D.new()
	_night_rails_group.name = "NightSwitchRails"
	add_child(_night_rails_group)
	if owner_root != null:
		_night_rails_group.owner = owner_root

	_day_rails_group = Node3D.new()
	_day_rails_group.name = "DaySwitchRails"
	add_child(_day_rails_group)
	if owner_root != null:
		_day_rails_group.owner = owner_root

	var sc_fixed_str: PackedScene = load(ASSETS_DIR + "/rail_fixed_straight.tscn")
	var sc_fixed_crv: PackedScene = load(ASSETS_DIR + "/rail_fixed_curve.tscn")
	var sc_fixed_dead: PackedScene = load(ASSETS_DIR + "/rail_fixed_dead_end.tscn")

	var night_prefix := "/rail_night_purple_" if level_index == 1 else "/rail_night_pink_"
	var sc_night_str: PackedScene = load(ASSETS_DIR + night_prefix + "straight.tscn")
	var sc_night_crv: PackedScene = load(ASSETS_DIR + night_prefix + "curve.tscn")

	var sc_day_str: PackedScene = load(ASSETS_DIR + "/rail_day_straight.tscn")
	var sc_day_crv: PackedScene = load(ASSETS_DIR + "/rail_day_curve.tscn")

	for cell: Vector2i in _tracks:
		var pipe: String = str(_tracks[cell])
		_spawn_rail_prefab(_fixed_rails_group, cell, pipe, sc_fixed_str, sc_fixed_crv, sc_fixed_dead, "Fix", owner_root)

	for cell: Vector2i in _switches:
		var sw: Dictionary = _switches[cell]
		_spawn_rail_prefab(_night_rails_group, cell, str(sw["off"]), sc_night_str, sc_night_crv, null, "Night", owner_root)
		_spawn_rail_prefab(_day_rails_group, cell, str(sw["on"]), sc_day_str, sc_day_crv, null, "Day", owner_root)


func _spawn_rail_prefab(parent: Node3D, cell: Vector2i, pipe: String,
		sc_str: PackedScene, sc_crv: PackedScene, sc_dead: PackedScene,
		tag: String, owner_root: Node) -> void:
	var ps: PackedScene = null
	var rot_y := 0.0

	match pipe:
		"NS":
			ps = sc_str; rot_y = 0.0
		"WE":
			ps = sc_str; rot_y = PI * 0.5
		"NW":
			ps = sc_crv; rot_y = 0.0
		"NE":
			ps = sc_crv; rot_y = -PI * 0.5
		"SE":
			ps = sc_crv; rot_y = PI
		"SW":
			ps = sc_crv; rot_y = PI * 0.5
		"DEAD_S":
			ps = sc_dead; rot_y = 0.0
		"DEAD_W":
			ps = sc_dead; rot_y = -PI * 0.5

	if ps == null:
		return

	var inst: Node3D = ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE if owner_root != null else PackedScene.GEN_EDIT_STATE_DISABLED) as Node3D
	inst.name = "%s_r%d_c%d_%s" % [tag, cell.y, cell.x, pipe]
	inst.position = grid_to_world(cell, 0.15)
	inst.rotation.y = rot_y
	parent.add_child(inst)
	if owner_root != null:
		inst.owner = owner_root


func _update_switches_visual() -> void:
	if _day_rails_group == null or _night_rails_group == null:
		return

	var mat_day: StandardMaterial3D = ResourceLoader.load(ASSETS_DIR + "/mat_rail_day_orange.tres") as StandardMaterial3D
	var night_mat_path := ASSETS_DIR + ("/mat_rail_night_purple.tres" if level_index == 1 else "/mat_rail_night_pink.tres")
	var mat_night: StandardMaterial3D = ResourceLoader.load(night_mat_path) as StandardMaterial3D

	if not is_inside_tree():
		_day_rails_group.position.y = 0.0 if is_orange_mode else -0.45
		_night_rails_group.position.y = -0.45 if is_orange_mode else 0.0
		if mat_day != null:
			mat_day.emission_energy_multiplier = 0.85 if is_orange_mode else 0.0
		if mat_night != null:
			mat_night.emission_energy_multiplier = 0.0 if is_orange_mode else 0.85
		return

	var t := create_tween()
	t.set_parallel(true)

	if is_orange_mode:
		t.tween_property(_day_rails_group, "position:y", 0.0, 0.25)
		t.tween_property(_night_rails_group, "position:y", -0.45, 0.25)
		if mat_day != null:
			mat_day.emission_energy_multiplier = 0.85
		if mat_night != null:
			mat_night.emission_energy_multiplier = 0.0
	else:
		t.tween_property(_night_rails_group, "position:y", 0.0, 0.25)
		t.tween_property(_day_rails_group, "position:y", -0.45, 0.25)
		if mat_night != null:
			mat_night.emission_energy_multiplier = 0.85
		if mat_day != null:
			mat_day.emission_energy_multiplier = 0.0
