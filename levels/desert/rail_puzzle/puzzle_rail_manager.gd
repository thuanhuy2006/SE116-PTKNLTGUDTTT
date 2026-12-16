class_name PuzzleRailManager
extends Node3D

## Quản lý toàn bộ hệ thống đường ray và logic Mini-game Đẩy Bóng Qua Ray theo GDD:
## - Màn 1 (Quiz 1): Lưới 10x11, 4 Trạm xám, 4 Cụm công tắc Cam (Ngày) <-> Tím (Đêm), CELL_SIZE = 2.0m
## - Màn 2 (Quiz 2): Lưới 11x12, 5 Trạm xám, 4 Cụm công tắc Cam (Ngày) <-> Hồng/Tím (Đêm), CELL_SIZE = 2.0m
## - Màn 3 (Quiz 3): Lưới 13x12, 8 Trạm xám đối xứng, CELL_SIZE = 2.0m

signal mode_changed(is_orange: bool)
signal puzzle_solved

const CELL_SIZE := 2.0

# Legacy constants cho tương thích ngược
const START_CELL := Vector2i(8, 1)
const GOAL_CELL := Vector2i(5, 5)
const STATIONS: Array[Vector2i] = [
	Vector2i(7, 3),
	Vector2i(1, 4),
	Vector2i(3, 5),
	Vector2i(6, 9),
]

const RAIL_KIT_DIR := "res://assets/models/puzzles/desert/rail_kit/"

@export var cell_size: float = 2.0
@export var ball_y_offset: float = 0.65

var _level_index: int = 1

@export var puzzle_level: int = 1:
	get:
		return _level_index
	set(v):
		configure_level(v)

@export_range(1, 3) var level_index: int = 1:
	get:
		return _level_index
	set(v):
		configure_level(v)

var _is_orange_mode: bool = false

## Bố cục đọc từ dữ liệu (12/2026 – các bàn ray map Sa mạc). Trống = 3 bàn cũ theo `level_index`.
@export var layout: RailLayout:
	set(v):
		layout = v
		_load_level_layout()
		if _visuals_built:
			_rebuild_rail_visuals()

@export var is_orange_mode: bool = false:
	get:
		return _is_orange_mode
	set(v):
		_is_orange_mode = v
		_update_switches_visual(false)
		mode_changed.emit(_is_orange_mode)

var _fixed_rails_group: Node3D
var _orange_rails_group: Node3D
var _inactive_rails_group: Node3D
var _switch_tween: Tween

var _fixed_edges := {}
var _orange_edges := {}
var _inactive_edges := {}

## Trụ xoay thứ 2 (RailLayout.totem2_cell): cụm ray + chế độ + nhóm hiển thị riêng
var _is_orange2 := true
var _orange2_edges := {}
var _inactive2_edges := {}
var _orange2_rails_group: Node3D
var _inactive2_rails_group: Node3D
var _switch_tween2: Tween
var _visuals_built := false
var _piece_scenes := {}


func _init() -> void:
	_load_level_layout()


func _ready() -> void:
	_load_level_layout()
	if get_node_or_null("FixedRails") != null:
		_fixed_rails_group = get_node("FixedRails") as Node3D
		_orange_rails_group = get_node("OrangeSwitchRails") as Node3D
		_inactive_rails_group = get_node("InactiveSwitchRails") as Node3D
		_orange2_rails_group = get_node_or_null("OrangeSwitchRails2") as Node3D
		_inactive2_rails_group = get_node_or_null("InactiveSwitchRails2") as Node3D
	else:
		_build_rail_visuals()
	_visuals_built = true
	_update_switches_visual(false)


func build_for_editor() -> void:
	_load_level_layout()
	if get_node_or_null("FixedRails") == null:
		_build_rail_visuals()
	else:
		_fixed_rails_group = get_node("FixedRails") as Node3D
		_orange_rails_group = get_node("OrangeSwitchRails") as Node3D
		_inactive_rails_group = get_node("InactiveSwitchRails") as Node3D
		_orange2_rails_group = get_node_or_null("OrangeSwitchRails2") as Node3D
		_inactive2_rails_group = get_node_or_null("InactiveSwitchRails2") as Node3D
	_visuals_built = true
	_update_switches_visual()


func configure_level(idx: int) -> void:
	_level_index = clampi(idx, 1, 3)
	_load_level_layout()
	if _visuals_built:
		_rebuild_rail_visuals()


func get_cell_size() -> float:
	return cell_size


func get_grid_size() -> Vector2i:
	if layout != null:
		return layout.grid_size
	match _level_index:
		1:
			return Vector2i(10, 11) # 10 cột x 11 hàng
		2:
			return Vector2i(11, 12) # 11 cột x 12 hàng
		3:
			return Vector2i(13, 12) # 13 cột x 12 hàng
		_:
			return Vector2i(10, 11)


func get_start_cell() -> Vector2i:
	if layout != null:
		return layout.start_cell
	match _level_index:
		1:
			return Vector2i(8, 1)  # Quiz 1 Start (Xanh)
		2:
			return Vector2i(9, 1)  # Quiz 2 Start (Xanh)
		3:
			return Vector2i(6, 1)  # Quiz 3 Start
		_:
			return Vector2i(8, 1)


func get_goal_cell() -> Vector2i:
	if layout != null:
		return layout.goal_cell
	match _level_index:
		1:
			return Vector2i(5, 5)  # Quiz 1 Goal (Đỏ)
		2:
			return Vector2i(4, 6)  # Quiz 2 Goal (Đỏ)
		3:
			return Vector2i(6, 8)  # Quiz 3 Goal (Đỏ)
		_:
			return Vector2i(5, 5)


## (-1, -1) = bàn không có trụ xoay (`has_totem()`)
func get_totem_cell() -> Vector2i:
	if layout != null:
		return layout.totem_cell
	match _level_index:
		1:
			return Vector2i(4, 4)  # Trụ Nhật Nguyệt Quiz 1 (khoảng trống trung tâm)
		2:
			return Vector2i(5, 5)  # Trụ Nhật Nguyệt Quiz 2 (vùng trống 2x2 giữa bàn)
		3:
			return Vector2i(6, 4)
		_:
			return Vector2i(4, 4)


func has_totem() -> bool:
	return layout == null or layout.has_totem()


func has_totem2() -> bool:
	return layout != null and layout.has_totem2()


func get_totem2_cell() -> Vector2i:
	return layout.totem2_cell if layout != null else Vector2i(-1, -1)


## Chế độ ray của trụ `idx` (0 = trụ 1, 1 = trụ 2)
func get_mode(idx: int = 0) -> bool:
	return _is_orange2 if idx == 1 else _is_orange_mode


func set_rail_mode_idx(idx: int, orange: bool, animate: bool = false) -> void:
	if idx != 1:
		set_rail_mode(orange, animate)
		return
	_is_orange2 = orange
	_update_switches_visual(animate, 1)


func toggle_rail_mode_idx(idx: int, animate: bool = true) -> bool:
	set_rail_mode_idx(idx, not get_mode(idx), animate)
	return get_mode(idx)


func get_side_goals() -> Array[Vector2i]:
	if layout != null:
		return layout.side_goals
	return []


func is_side_goal(cell: Vector2i) -> bool:
	return cell in get_side_goals()


## Đích chính giữ cầu lại (bàn cũ). Bàn có đích phụ: cầu đẩy đi tiếp được từ mọi đích.
func goal_holds_ball() -> bool:
	return get_side_goals().is_empty()


func get_station_cells() -> Array[Vector2i]:
	if layout != null:
		return layout.stations
	match _level_index:
		1:
			return [
				Vector2i(7, 3), # Trạm #1
				Vector2i(1, 4), # Trạm #2
				Vector2i(3, 5), # Trạm #3
				Vector2i(6, 9), # Trạm #4
			]
		2:
			return [
				Vector2i(8, 2), # Trạm #1
				Vector2i(3, 3), # Trạm #2
				Vector2i(6, 3), # Trạm #3
				Vector2i(4, 8), # Trạm #4
				Vector2i(8, 8), # Trạm #5
			]
		3:
			return [
				Vector2i(2, 1),
				Vector2i(1, 5),
				Vector2i(4, 5),
				Vector2i(2, 7),
				Vector2i(10, 1),
				Vector2i(8, 5),
				Vector2i(11, 5),
				Vector2i(10, 7),
			]
		_:
			return []


func get_stations() -> Array[Vector2i]:
	return get_station_cells()


func get_inactive_mode_name() -> String:
	return "Ray TÍM" if (layout != null or _level_index == 1) else "Ray HỒNG"


func get_inactive_color() -> Color:
	if layout != null:
		return layout.inactive_color
	if _level_index == 1:
		return Color(0.76, 0.22, 0.96) # Tím
	return Color(0.95, 0.20, 0.64)     # Hồng Magenta


func set_rail_mode(orange: bool, animate: bool = false) -> void:
	_is_orange_mode = orange
	_update_switches_visual(animate, 0)
	mode_changed.emit(_is_orange_mode)


func toggle_rail_mode(animate: bool = true) -> bool:
	set_rail_mode(not _is_orange_mode, animate)
	return _is_orange_mode


func set_night_state(night: bool, animate: bool = false) -> void:
	set_rail_mode(not night, animate)


func grid_to_world(cell: Vector2i, y: float = 0.0) -> Vector3:
	return Vector3(float(cell.x) * cell_size, y, float(cell.y) * cell_size)


func world_to_grid(world_pos: Vector3) -> Vector2i:
	return Vector2i(
		int(round(world_pos.x / cell_size)),
		int(round(world_pos.z / cell_size))
	)


func grid_to_global(cell: Vector2i, y: float = 0.0) -> Vector3:
	var local_pos := grid_to_world(cell, y)
	return to_global(local_pos) if is_inside_tree() else local_pos


func global_to_grid(world_pos: Vector3) -> Vector2i:
	var local_pos := to_local(world_pos) if is_inside_tree() else world_pos
	return world_to_grid(local_pos)


func cell_to_world(cell: Vector2i, y: float = 0.0) -> Vector3:
	return grid_to_world(cell, y)


func world_to_cell(world_pos: Vector3) -> Vector2i:
	return world_to_grid(world_pos)


func is_station(cell: Vector2i) -> bool:
	return cell in get_station_cells()


func is_goal(cell: Vector2i) -> bool:
	return cell == get_goal_cell()


func is_rail_connected(a: Vector2i, b: Vector2i) -> bool:
	var pair := _normalize_edge(a, b)
	if _fixed_edges.has(pair):
		return true
	if (_orange_edges if is_orange_mode else _inactive_edges).has(pair):
		return true
	return (_orange2_edges if _is_orange2 else _inactive2_edges).has(pair)


func can_roll(from_cell: Vector2i, push_dir: Vector2i) -> bool:
	return not compute_roll_path(from_cell, push_dir).is_empty()


## Tính toán chuyển động lăn của quả bóng theo hướng push_dir từ ô start_cell.
## Trả về Dictionary đầy đủ kết quả để test logic và controller bóng sử dụng.
func compute_roll_path(start_cell: Vector2i, push_dir: Vector2i) -> Dictionary:
	var next_cell := start_cell + push_dir
	if not is_rail_connected(start_cell, next_cell):
		return {}

	var path_cells: Array[Vector2i] = [start_cell]
	var cur := start_cell
	var cur_dir := push_dir

	var max_steps := 120
	while max_steps > 0:
		max_steps -= 1
		cur = cur + cur_dir
		path_cells.append(cur)

		if is_station(cur) or is_goal(cur) or is_side_goal(cur):
			break

		var forced_dir := _get_forced_direction(cur, cur_dir)
		if forced_dir != Vector2i.ZERO:
			var forced_next := cur + forced_dir
			if is_rail_connected(cur, forced_next):
				cur_dir = forced_dir
				continue
			else:
				break

		var possible_next: Array[Vector2i] = []
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if d == -cur_dir:
				continue
			var candidate: Vector2i = cur + d
			if is_rail_connected(cur, candidate):
				possible_next.append(d)

		if possible_next.size() == 1:
			cur_dir = possible_next[0]
		else:
			break

	if path_cells.size() <= 1:
		return {}

	return {
		"success": true,
		"cells": path_cells,
		"waypoints": _build_smooth_waypoints(path_cells),
		"end_cell": cur,
		"hit_goal": is_goal(cur),
		"hit_station": is_station(cur),
		"hit_side_goal": is_side_goal(cur),
	}


## Helper lấy danh sách tọa độ thế giới (waypoints) cho PuzzleBall
func compute_roll_waypoints(start_cell: Vector2i, push_dir: Vector2i) -> Array[Vector3]:
	var res := compute_roll_path(start_cell, push_dir)
	var waypoints: Array[Vector3] = []
	if res.has("waypoints"):
		var raw: Array = res["waypoints"]
		for pt in raw:
			waypoints.append(pt as Vector3)
	return waypoints


## Xử lý các nút gộp hướng một chiều (như nút trung tâm (6, 6) ở Màn 3 khi Hồng)
func _get_forced_direction(cell: Vector2i, in_dir: Vector2i) -> Vector2i:
	if layout == null and _level_index == 3 and not is_orange_mode:
		if cell == Vector2i(6, 6) and in_dir != Vector2i(0, -1):
			return Vector2i(0, 1)
	return Vector2i.ZERO


func _build_smooth_waypoints(cells: Array[Vector2i]) -> Array[Vector3]:
	if cells.size() <= 1:
		return []
	if cells.size() == 2:
		return [grid_to_world(cells[0], ball_y_offset), grid_to_world(cells[1], ball_y_offset)]

	var pts: Array[Vector3] = []
	pts.append(grid_to_world(cells[0], ball_y_offset))

	for i in range(1, cells.size() - 1):
		var prev_c := cells[i - 1]
		var curr_c := cells[i]
		var next_c := cells[i + 1]

		var in_dir := Vector3(float(curr_c.x - prev_c.x), 0, float(curr_c.y - prev_c.y)).normalized()
		var out_dir := Vector3(float(next_c.x - curr_c.x), 0, float(next_c.y - curr_c.y)).normalized()
		var center := grid_to_world(curr_c, ball_y_offset)

		if in_dir.dot(out_dir) > 0.95:
			pts.append(center)
		else:
			var p_enter := center - in_dir * (cell_size * 0.35)
			var p_exit := center + out_dir * (cell_size * 0.35)
			for step in range(5):
				var t := float(step) / 4.0
				var q0 := p_enter.lerp(center, t)
				var q1 := center.lerp(p_exit, t)
				pts.append(q0.lerp(q1, t))

	pts.append(grid_to_world(cells[-1], ball_y_offset))
	return pts


func _normalize_edge(a: Vector2i, b: Vector2i) -> String:
	if a.x < b.x or (a.x == b.x and a.y < b.y):
		return "%d,%d-%d,%d" % [a.x, a.y, b.x, b.y]
	return "%d,%d-%d,%d" % [b.x, b.y, a.x, a.y]


func _add_chain(dict: Dictionary, chain: Array[Vector2i]) -> void:
	for i in range(chain.size() - 1):
		var k := _normalize_edge(chain[i], chain[i + 1])
		dict[k] = true


# =====================================================================
# ĐỊNH NGHĨA DỮ LIỆU ĐƯỜNG RAY CHO CÁC MÀN THEO ĐÚNG SPEC
# =====================================================================

func _load_level_layout() -> void:
	_fixed_edges.clear()
	_orange_edges.clear()
	_inactive_edges.clear()
	_orange2_edges.clear()
	_inactive2_edges.clear()

	if layout != null:
		for c in layout.fixed_chains:
			_add_chain(_fixed_edges, RailLayout.expand_chain(c))
		for c in layout.orange_chains:
			_add_chain(_orange_edges, RailLayout.expand_chain(c))
		for c in layout.purple_chains:
			_add_chain(_inactive_edges, RailLayout.expand_chain(c))
		for c in layout.orange2_chains:
			_add_chain(_orange2_edges, RailLayout.expand_chain(c))
		for c in layout.purple2_chains:
			_add_chain(_inactive2_edges, RailLayout.expand_chain(c))
		_is_orange2 = layout.start_orange2
		return

	match _level_index:
		1:
			_load_level_1()
		2:
			_load_level_2()
		3:
			_load_level_3()


func _load_level_1() -> void:
	# Đường ray cố định (Quiz 1: 10x11, cell 2.0m)
	_add_chain(_fixed_edges, [Vector2i(8, 1), Vector2i(7, 1), Vector2i(6, 1), Vector2i(5, 1), Vector2i(4, 1), Vector2i(4, 2), Vector2i(4, 3)])
	_add_chain(_fixed_edges, [Vector2i(8, 1), Vector2i(8, 2), Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 5)])
	_add_chain(_fixed_edges, [Vector2i(1, 4), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3)])
	_add_chain(_fixed_edges, [Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3)])
	_add_chain(_fixed_edges, [Vector2i(7, 3), Vector2i(7, 4)])
	_add_chain(_fixed_edges, [Vector2i(7, 6), Vector2i(7, 7), Vector2i(7, 8)]) # Ngõ cụt (7, 8)
	_add_chain(_fixed_edges, [Vector2i(6, 5), Vector2i(6, 6), Vector2i(6, 7), Vector2i(6, 8), Vector2i(6, 9)]) # Cột x=6
	_add_chain(_fixed_edges, [Vector2i(4, 8), Vector2i(5, 8), Vector2i(5, 7), Vector2i(5, 6), Vector2i(5, 5)]) # Về Đích (5, 5)
	_add_chain(_fixed_edges, [Vector2i(3, 5), Vector2i(3, 6), Vector2i(3, 7)])
	_add_chain(_fixed_edges, [Vector2i(2, 5), Vector2i(3, 5)])
	_add_chain(_fixed_edges, [Vector2i(1, 4), Vector2i(1, 5), Vector2i(1, 6), Vector2i(1, 7), Vector2i(1, 8), Vector2i(2, 8)])
	_add_chain(_fixed_edges, [Vector2i(2, 5), Vector2i(2, 6), Vector2i(2, 7)])
	_add_chain(_fixed_edges, [Vector2i(3, 8), Vector2i(3, 9), Vector2i(4, 9), Vector2i(5, 9), Vector2i(6, 9)])

	# Công tắc Ngày (Cam)
	_add_chain(_orange_edges, [Vector2i(4, 3), Vector2i(5, 3)])
	_add_chain(_orange_edges, [Vector2i(8, 5), Vector2i(7, 5), Vector2i(7, 6)])
	_add_chain(_orange_edges, [Vector2i(2, 8), Vector2i(2, 9)])
	_add_chain(_orange_edges, [Vector2i(3, 8), Vector2i(4, 8)])

	# Công tắc Đêm (Tím)
	_add_chain(_inactive_edges, [Vector2i(4, 3), Vector2i(3, 3)])
	_add_chain(_inactive_edges, [Vector2i(7, 4), Vector2i(7, 5), Vector2i(6, 5)])
	_add_chain(_inactive_edges, [Vector2i(2, 8), Vector2i(2, 7)])
	_add_chain(_inactive_edges, [Vector2i(3, 8), Vector2i(3, 7)])


func _load_level_2() -> void:
	# Đường ray cố định (Quiz 2: 11x12, cell 2.0m)
	_add_chain(_fixed_edges, [
		Vector2i(9, 1), Vector2i(8, 1), Vector2i(7, 1), Vector2i(6, 1), Vector2i(5, 1),
		Vector2i(4, 1), Vector2i(3, 1), Vector2i(2, 1), Vector2i(1, 1), Vector2i(1, 2),
		Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3)
	])
	_add_chain(_fixed_edges, [
		Vector2i(9, 1), Vector2i(9, 2), Vector2i(9, 3), Vector2i(9, 4), Vector2i(9, 5),
		Vector2i(9, 6), Vector2i(9, 7), Vector2i(9, 8), Vector2i(8, 8)
	])
	_add_chain(_fixed_edges, [Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2), Vector2i(7, 2), Vector2i(8, 2)])
	_add_chain(_fixed_edges, [Vector2i(5, 3), Vector2i(6, 3)])
	_add_chain(_fixed_edges, [Vector2i(3, 3), Vector2i(3, 4), Vector2i(3, 5)])
	_add_chain(_fixed_edges, [Vector2i(4, 4), Vector2i(4, 5), Vector2i(4, 6)])
	_add_chain(_fixed_edges, [Vector2i(6, 3), Vector2i(6, 4), Vector2i(6, 5), Vector2i(6, 6), Vector2i(6, 7)])
	_add_chain(_fixed_edges, [Vector2i(8, 2), Vector2i(8, 3), Vector2i(8, 4)])
	_add_chain(_fixed_edges, [Vector2i(8, 6), Vector2i(8, 7), Vector2i(8, 8)])
	_add_chain(_fixed_edges, [Vector2i(7, 8), Vector2i(8, 8)])
	_add_chain(_fixed_edges, [Vector2i(4, 8), Vector2i(5, 8)])
	_add_chain(_fixed_edges, [Vector2i(2, 6), Vector2i(2, 7), Vector2i(2, 8), Vector2i(3, 8), Vector2i(4, 8)])
	_add_chain(_fixed_edges, [Vector2i(6, 9), Vector2i(6, 10), Vector2i(5, 10), Vector2i(4, 10), Vector2i(3, 10)])

	# Công tắc Ngày (Cam)
	_add_chain(_orange_edges, [Vector2i(3, 3), Vector2i(4, 3), Vector2i(4, 2)])
	_add_chain(_orange_edges, [Vector2i(2, 6), Vector2i(1, 6)])
	_add_chain(_orange_edges, [Vector2i(5, 8), Vector2i(6, 8), Vector2i(6, 7)])
	# Ngã (8, 5) bị chặn hai đầu khi Ban ngày (không nối)

	# Công tắc Đêm (Hồng / Tím)
	_add_chain(_inactive_edges, [Vector2i(5, 3), Vector2i(4, 3), Vector2i(4, 4)])
	_add_chain(_inactive_edges, [Vector2i(2, 6), Vector2i(3, 6), Vector2i(3, 5)])
	_add_chain(_inactive_edges, [Vector2i(7, 8), Vector2i(6, 8), Vector2i(6, 9)])
	_add_chain(_inactive_edges, [Vector2i(8, 4), Vector2i(8, 5), Vector2i(8, 6)])


func _load_level_3() -> void:
	# Fixed rails (Màn 3 đối xứng 13x12)
	_add_chain(_fixed_edges, [Vector2i(6, 1), Vector2i(6, 2)])
	_add_chain(_fixed_edges, [Vector2i(5, 3), Vector2i(4, 3), Vector2i(4, 2), Vector2i(4, 1), Vector2i(3, 1), Vector2i(2, 1)])
	_add_chain(_fixed_edges, [Vector2i(7, 3), Vector2i(8, 3), Vector2i(8, 2), Vector2i(8, 1), Vector2i(9, 1), Vector2i(10, 1)])
	_add_chain(_fixed_edges, [Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 3)])
	_add_chain(_fixed_edges, [Vector2i(2, 5), Vector2i(2, 6), Vector2i(2, 7)])
	_add_chain(_fixed_edges, [Vector2i(10, 1), Vector2i(10, 2), Vector2i(10, 3)])
	_add_chain(_fixed_edges, [Vector2i(10, 5), Vector2i(10, 6), Vector2i(10, 7)])
	_add_chain(_fixed_edges, [Vector2i(1, 4), Vector2i(1, 5)])
	_add_chain(_fixed_edges, [Vector2i(1, 5), Vector2i(1, 6), Vector2i(1, 7), Vector2i(1, 8), Vector2i(2, 8), Vector2i(3, 8), Vector2i(4, 8)])
	_add_chain(_fixed_edges, [Vector2i(11, 4), Vector2i(11, 5)])
	_add_chain(_fixed_edges, [Vector2i(11, 5), Vector2i(11, 6), Vector2i(11, 7), Vector2i(11, 8), Vector2i(10, 8), Vector2i(9, 8), Vector2i(8, 8)])
	_add_chain(_fixed_edges, [Vector2i(2, 7), Vector2i(3, 7)])
	_add_chain(_fixed_edges, [Vector2i(10, 7), Vector2i(9, 7)])
	_add_chain(_fixed_edges, [Vector2i(4, 5), Vector2i(4, 6)])
	_add_chain(_fixed_edges, [Vector2i(8, 5), Vector2i(8, 6)])
	_add_chain(_fixed_edges, [Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5)])
	_add_chain(_fixed_edges, [Vector2i(8, 5), Vector2i(7, 5), Vector2i(7, 6)])
	_add_chain(_fixed_edges, [Vector2i(5, 6), Vector2i(5, 7), Vector2i(5, 8)])
	_add_chain(_fixed_edges, [Vector2i(6, 9), Vector2i(6, 8)])

	# Công tắc TẮT — Ray Hồng
	_add_chain(_inactive_edges, [Vector2i(6, 2), Vector2i(6, 3), Vector2i(5, 3)])
	_add_chain(_inactive_edges, [Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 5)])
	_add_chain(_inactive_edges, [Vector2i(10, 3), Vector2i(10, 4), Vector2i(11, 4)])
	_add_chain(_inactive_edges, [Vector2i(4, 6), Vector2i(4, 7), Vector2i(3, 7)])
	_add_chain(_inactive_edges, [Vector2i(8, 6), Vector2i(8, 7), Vector2i(8, 8)])
	_add_chain(_inactive_edges, [Vector2i(5, 6), Vector2i(6, 6), Vector2i(7, 6)])
	_add_chain(_inactive_edges, [Vector2i(6, 5), Vector2i(6, 6), Vector2i(6, 7), Vector2i(6, 8)])
	_add_chain(_inactive_edges, [Vector2i(5, 8), Vector2i(5, 9), Vector2i(6, 9)])

	# Công tắc BẬT — Ray Cam
	_add_chain(_orange_edges, [Vector2i(6, 2), Vector2i(6, 3), Vector2i(7, 3)])
	_add_chain(_orange_edges, [Vector2i(2, 3), Vector2i(2, 4), Vector2i(1, 4)])
	_add_chain(_orange_edges, [Vector2i(10, 3), Vector2i(10, 4), Vector2i(10, 5)])
	_add_chain(_orange_edges, [Vector2i(4, 6), Vector2i(4, 7), Vector2i(4, 8)])
	_add_chain(_orange_edges, [Vector2i(8, 6), Vector2i(8, 7), Vector2i(9, 7)])
	_add_chain(_orange_edges, [Vector2i(7, 6), Vector2i(6, 6), Vector2i(6, 7), Vector2i(7, 7)])
	_add_chain(_orange_edges, [Vector2i(5, 8), Vector2i(5, 9), Vector2i(5, 10)])


# =====================================================================
# LẮP GHÉP MÔ HÌNH MODULAR .GLB CHO ĐƯỜNG RAY
# =====================================================================

func _load_piece_scene(kit_prefix: String, piece_type: String) -> PackedScene:
	var key := kit_prefix + piece_type
	if not _piece_scenes.has(key):
		var path := "%s%s%s.glb" % [RAIL_KIT_DIR, kit_prefix, piece_type]
		if ResourceLoader.exists(path):
			_piece_scenes[key] = load(path)
		else:
			push_warning("PuzzleRailManager: Rail kit model không tìm thấy: " + path)
			_piece_scenes[key] = null
	return _piece_scenes[key]


func _collect_cell_dirs(edges: Dictionary) -> Dictionary:
	var cell_dirs: Dictionary = {}
	for k: String in edges:
		var parts := k.split("-")
		var pA := parts[0].split(",")
		var pB := parts[1].split(",")
		var cA := Vector2i(int(pA[0]), int(pA[1]))
		var cB := Vector2i(int(pB[0]), int(pB[1]))

		var dirA := cB - cA
		var dirB := cA - cB

		if not cell_dirs.has(cA):
			cell_dirs[cA] = []
		var arrA: Array = cell_dirs[cA]
		if not dirA in arrA:
			arrA.append(dirA)

		if not cell_dirs.has(cB):
			cell_dirs[cB] = []
		var arrB: Array = cell_dirs[cB]
		if not dirB in arrB:
			arrB.append(dirB)
	return cell_dirs


func _dirs_equal(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for d in a:
		if not d in b:
			return false
	return true


func _union_dirs(a: Array, b: Array) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	for d in a:
		var vd := d as Vector2i
		if not vd in res:
			res.append(vd)
	for d in b:
		var vd := d as Vector2i
		if not vd in res:
			res.append(vd)
	return res


func get_visual_cell_dirs(group_name: String, cell: Vector2i) -> Array[Vector2i]:
	var fixed_cell_dirs := _collect_cell_dirs(_fixed_edges)
	var orange_cell_dirs := _collect_cell_dirs(_orange_edges)
	var inactive_cell_dirs := _collect_cell_dirs(_inactive_edges)

	var dirs_f: Array[Vector2i] = []
	for d in fixed_cell_dirs.get(cell, []):
		dirs_f.append(d as Vector2i)

	var dirs_o: Array[Vector2i] = []
	for d in orange_cell_dirs.get(cell, []):
		var vd := d as Vector2i
		if not vd in dirs_f:
			dirs_o.append(vd)

	var dirs_i: Array[Vector2i] = []
	for d in inactive_cell_dirs.get(cell, []):
		var vd := d as Vector2i
		if not vd in dirs_f:
			dirs_i.append(vd)

	var is_switch: bool = (not dirs_o.is_empty() and not dirs_i.is_empty() and not _dirs_equal(dirs_o, dirs_i)) or (dirs_f.is_empty() and (dirs_o.size() >= 2 or dirs_i.size() >= 2))

	match group_name:
		"FixedRails":
			if is_switch:
				return []
			return _union_dirs(dirs_f, _union_dirs(dirs_o, dirs_i))
		"OrangeSwitchRails":
			if is_switch and not dirs_o.is_empty():
				return _union_dirs(dirs_f, dirs_o)
			return []
		"InactiveSwitchRails":
			if is_switch and not dirs_i.is_empty():
				return _union_dirs(dirs_f, dirs_i)
			return []
	return []


func _build_rail_visuals() -> void:
	if _fixed_rails_group == null:
		_fixed_rails_group = Node3D.new()
		_fixed_rails_group.name = "FixedRails"
		add_child(_fixed_rails_group)

	if _orange_rails_group == null:
		_orange_rails_group = Node3D.new()
		_orange_rails_group.name = "OrangeSwitchRails"
		add_child(_orange_rails_group)

	if _inactive_rails_group == null:
		_inactive_rails_group = Node3D.new()
		_inactive_rails_group.name = "InactiveSwitchRails"
		add_child(_inactive_rails_group)

	_build_all_rail_visuals()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_cleanup_material_overrides()


func _exit_tree() -> void:
	_cleanup_material_overrides()


func _cleanup_material_overrides() -> void:
	for grp: Node3D in [_orange_rails_group, _inactive_rails_group, _orange2_rails_group, _inactive2_rails_group]:
		if grp != null and is_instance_valid(grp):
			for child in grp.find_children("*", "MeshInstance3D", true, false):
				var mi := child as MeshInstance3D
				if mi != null and mi.mesh != null:
					for s in range(mi.mesh.get_surface_count()):
						mi.set_surface_override_material(s, null)


func _rebuild_rail_visuals() -> void:
	_cleanup_material_overrides()
	for grp: Node3D in [_fixed_rails_group, _orange_rails_group, _inactive_rails_group, _orange2_rails_group, _inactive2_rails_group]:
		if grp != null:
			for ch: Node in grp.get_children():
				grp.remove_child(ch)
				ch.queue_free()

	_build_all_rail_visuals()
	_update_switches_visual()


func _build_all_rail_visuals() -> void:
	if has_totem2():
		if _orange2_rails_group == null:
			_orange2_rails_group = Node3D.new()
			_orange2_rails_group.name = "OrangeSwitchRails2"
			add_child(_orange2_rails_group)
		if _inactive2_rails_group == null:
			_inactive2_rails_group = Node3D.new()
			_inactive2_rails_group.name = "InactiveSwitchRails2"
			add_child(_inactive2_rails_group)
	var fixed_cell_dirs := _collect_cell_dirs(_fixed_edges)
	# Mỗi cụm chuyển mạch (trụ 1, trụ 2): [ray cam, ray tím, nhóm cam, nhóm tím]
	var sets: Array = [[_collect_cell_dirs(_orange_edges), _collect_cell_dirs(_inactive_edges), _orange_rails_group, _inactive_rails_group]]
	if _orange2_rails_group != null and _inactive2_rails_group != null:
		sets.append([_collect_cell_dirs(_orange2_edges), _collect_cell_dirs(_inactive2_edges), _orange2_rails_group, _inactive2_rails_group])

	var all_cells_dict: Dictionary = {}
	for c: Vector2i in fixed_cell_dirs:
		all_cells_dict[c] = true
	for st: Array in sets:
		for c: Vector2i in st[0]:
			all_cells_dict[c] = true
		for c: Vector2i in st[1]:
			all_cells_dict[c] = true

	for c: Vector2i in all_cells_dict:
		var dirs_f: Array[Vector2i] = []
		for d in fixed_cell_dirs.get(c, []):
			dirs_f.append(d as Vector2i)

		var all_dirs: Array[Vector2i] = dirs_f.duplicate()
		var built_switch := false
		for st: Array in sets:
			var dirs_o: Array[Vector2i] = []
			for d in (st[0] as Dictionary).get(c, []):
				var vd := d as Vector2i
				if not vd in dirs_f:
					dirs_o.append(vd)
			var dirs_i: Array[Vector2i] = []
			for d in (st[1] as Dictionary).get(c, []):
				var vd := d as Vector2i
				if not vd in dirs_f:
					dirs_i.append(vd)
			all_dirs = _union_dirs(all_dirs, _union_dirs(dirs_o, dirs_i))
			var is_switch: bool = (not dirs_o.is_empty() and not dirs_i.is_empty() and not _dirs_equal(dirs_o, dirs_i)) or (dirs_f.is_empty() and (dirs_o.size() >= 2 or dirs_i.size() >= 2))
			if is_switch and not built_switch:
				built_switch = true
				# Ô chuyển mạch: không dựng ray cố định
				if not dirs_o.is_empty():
					_build_cell_track_piece(st[2], c, _union_dirs(dirs_f, dirs_o), "rail_switch_day_")
				if not dirs_i.is_empty():
					_build_cell_track_piece(st[3], c, _union_dirs(dirs_f, dirs_i), "rail_switch_night_")
		if not built_switch:
			# Ray cố định thuần, mép cố định <-> chuyển mạch, hoặc đầu cụt
			_build_cell_track_piece(_fixed_rails_group, c, all_dirs, "rail_fixed_")


## Chọn module .glb chuẩn (straight, corner, half) và xoay theo tập hướng kết nối {N, S, E, W}
## Lưu ý hệ Godot 3D right-handed (+Y up, -Z North, +X East):
## - Xoay +90° quanh Y: -Z -> -X (West), +X -> -Z (North)
## - Xoay +180° quanh Y: -Z -> +Z (South), +X -> -X (West)
## - Xoay +270° quanh Y: -Z -> +X (East), +X -> +Z (South)
func _build_cell_track_piece(parent: Node3D, cell: Vector2i, dirs: Array[Vector2i], kit_prefix: String) -> void:
	var has_n := Vector2i(0, -1) in dirs
	var has_s := Vector2i(0, 1) in dirs
	var has_e := Vector2i(1, 0) in dirs
	var has_w := Vector2i(-1, 0) in dirs

	match dirs.size():
		1:
			# Đầu cụt: dùng half.glb với đệm hãm tại tâm ô, đầu ray hướng về láng giềng
			if has_n:
				_instantiate_piece(parent, kit_prefix, "half", cell, 0.0)
			elif has_w:
				_instantiate_piece(parent, kit_prefix, "half", cell, 90.0)
			elif has_s:
				_instantiate_piece(parent, kit_prefix, "half", cell, 180.0)
			elif has_e:
				_instantiate_piece(parent, kit_prefix, "half", cell, 270.0)
		2:
			if has_n and has_s:
				_instantiate_piece(parent, kit_prefix, "straight", cell, 0.0)
			elif has_e and has_w:
				_instantiate_piece(parent, kit_prefix, "straight", cell, 90.0)
			elif has_n and has_e:
				_instantiate_piece(parent, kit_prefix, "corner", cell, 0.0)
			elif has_w and has_n:
				_instantiate_piece(parent, kit_prefix, "corner", cell, 90.0)
			elif has_s and has_w:
				_instantiate_piece(parent, kit_prefix, "corner", cell, 180.0)
			elif has_e and has_s:
				_instantiate_piece(parent, kit_prefix, "corner", cell, 270.0)
		3:
			# Ngã 3 (T): 1 đoạn thẳng + 1 đoạn half nhánh rẽ
			if has_n and has_s:
				_instantiate_piece(parent, kit_prefix, "straight", cell, 0.0)
				if has_w:
					_instantiate_piece(parent, kit_prefix, "half", cell, 90.0)
				elif has_e:
					_instantiate_piece(parent, kit_prefix, "half", cell, 270.0)
			elif has_e and has_w:
				_instantiate_piece(parent, kit_prefix, "straight", cell, 90.0)
				if has_n:
					_instantiate_piece(parent, kit_prefix, "half", cell, 0.0)
				elif has_s:
					_instantiate_piece(parent, kit_prefix, "half", cell, 180.0)
		4:
			# Ngã 4: 2 thanh straight trực giao
			_instantiate_piece(parent, kit_prefix, "straight", cell, 0.0)
			_instantiate_piece(parent, kit_prefix, "straight", cell, 90.0)


func _instantiate_piece(parent: Node3D, kit_prefix: String, piece_type: String, cell: Vector2i, rot_y_deg: float) -> Node3D:
	var scene := _load_piece_scene(kit_prefix, piece_type)
	if scene == null:
		return null

	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null

	inst.position = cell_to_world(cell, 0.0)
	inst.rotation_degrees.y = rot_y_deg
	inst.set_meta("piece_type", piece_type)
	inst.set_meta("cell", cell)
	inst.set_meta("kit_prefix", kit_prefix)
	parent.add_child(inst)
	return inst


func _get_piece_base_rot_y(node: Node3D) -> float:
	if not node.has_meta(&"base_rot_y"):
		node.set_meta(&"base_rot_y", node.rotation_degrees.y)
	return float(node.get_meta(&"base_rot_y"))


## `only` = -1: cập nhật mọi cụm; 0 / 1: chỉ cụm của trụ đó (để xoay trụ này không làm ray của trụ kia nhún theo)
func _update_switches_visual(animate: bool = false, only: int = -1) -> void:
	if only != 1:
		_switch_tween = _update_set_visual(_orange_rails_group, _inactive_rails_group, _is_orange_mode, animate, _switch_tween)
	if only != 0:
		_switch_tween2 = _update_set_visual(_orange2_rails_group, _inactive2_rails_group, _is_orange2, animate, _switch_tween2)


func _update_set_visual(orange_grp: Node3D, inactive_grp: Node3D, orange: bool, animate: bool, tw: Tween) -> Tween:
	if orange_grp == null or inactive_grp == null:
		return tw

	if tw != null and tw.is_valid():
		tw.kill()
	tw = null

	var orange_target_y: float = 0.0 if orange else -0.085
	var inactive_target_y: float = -0.085 if orange else 0.0

	if animate and is_inside_tree():
		tw = create_tween().set_parallel(true)
		tw.tween_property(orange_grp, "position:y", orange_target_y, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(inactive_grp, "position:y", inactive_target_y, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var active_grp := orange_grp if orange else inactive_grp
		var passive_grp := inactive_grp if orange else orange_grp
		for ch in active_grp.get_children():
			if ch is Node3D:
				var node := ch as Node3D
				var base_y := _get_piece_base_rot_y(node)
				node.rotation_degrees.y = base_y - 90.0
				tw.tween_property(node, "rotation_degrees:y", base_y, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for ch in passive_grp.get_children():
			if ch is Node3D:
				var node := ch as Node3D
				node.rotation_degrees.y = _get_piece_base_rot_y(node)
	else:
		orange_grp.position.y = orange_target_y
		inactive_grp.position.y = inactive_target_y
		for grp: Node3D in [orange_grp, inactive_grp]:
			for ch in grp.get_children():
				if ch is Node3D:
					var node := ch as Node3D
					node.rotation_degrees.y = _get_piece_base_rot_y(node)

	_update_group_opacity(orange_grp, orange)
	_update_group_opacity(inactive_grp, not orange)
	return tw


func _update_group_opacity(grp: Node3D, is_active: bool) -> void:
	if grp == null:
		return

	for child in grp.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var surface_count := mi.mesh.get_surface_count()
		for s in range(surface_count):
			var mat: Material = mi.get_surface_override_material(s)
			if mat == null:
				var orig := mi.mesh.surface_get_material(s)
				if orig != null:
					mat = orig.duplicate()
					mi.set_surface_override_material(s, mat)
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				sm.emission_enabled = true
				if is_active:
					sm.emission_energy_multiplier = 2.4
					sm.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					sm.albedo_color.a = 1.0
				else:
					sm.emission_energy_multiplier = 0.18
					sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					sm.albedo_color.a = 0.35
