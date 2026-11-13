class_name PuzzleRailManager
extends Node3D

## Quản lý toàn bộ hệ thống đường ray và logic 3 màn Mini-game Đẩy Bóng Qua Ray theo GDD:
## - Màn 1 (quiz_1 / rail_puzzle_demo): Lưới 10x11, 4 Trạm xám, 4 Khúc cua Tím (TẮT) <-> Cam (BẬT)
## - Màn 2 (quiz_2): Lưới 10x11, 5 Trạm xám, 5 Nút chuyển mạch Hồng (TẮT) <-> Cam (BẬT)
## - Màn 3 (quiz_3): Lưới 13x12, 8 Trạm xám đối xứng, 7 Cụm chuyển mạch Hồng (TẮT) <-> Cam (BẬT)

signal mode_changed(is_orange: bool)
signal puzzle_solved

const CELL_SIZE := 4.0

# Legacy constants cho tương thích ngược (Màn 1)
const START_CELL := Vector2i(8, 1)
const GOAL_CELL := Vector2i(5, 5)
const STATIONS: Array[Vector2i] = [
	Vector2i(7, 3),
	Vector2i(1, 4),
	Vector2i(3, 5),
	Vector2i(6, 9),
]

@export_range(1, 3) var level_index: int = 1

@export var is_orange_mode: bool = false:
	set(v):
		is_orange_mode = v
		_update_switches_visual()
		mode_changed.emit(is_orange_mode)

var _fixed_rails_group: Node3D
var _orange_rails_group: Node3D
var _inactive_rails_group: Node3D

var _mat_fixed: StandardMaterial3D
var _mat_orange: StandardMaterial3D
var _mat_inactive: StandardMaterial3D
var _mat_sleeper: StandardMaterial3D

var _fixed_edges := {}
var _orange_edges := {}
var _inactive_edges := {}
var _visuals_built := false


func _ready() -> void:
	_load_level_layout()
	_init_materials()
	if get_node_or_null("FixedRails") != null:
		_fixed_rails_group = get_node("FixedRails") as Node3D
		_orange_rails_group = get_node("OrangeSwitchRails") as Node3D
		_inactive_rails_group = get_node("InactiveSwitchRails") as Node3D
	else:
		_build_rail_visuals()
	_visuals_built = true
	_update_switches_visual()

	var dn: Node = get_node_or_null("/root/DayNight") if is_inside_tree() else null
	if dn != null:
		if dn.has_signal("time_changed"):
			dn.connect("time_changed", Callable(self, "_on_day_night_changed"))
		# TẮT công tắc (Tím/Hồng) ứng với is_night = true; BẬT (Cam) ứng với is_night = false
		is_orange_mode = not bool(dn.get("is_night"))


func build_for_editor() -> void:
	_load_level_layout()
	_init_materials()
	if get_node_or_null("FixedRails") == null:
		_build_rail_visuals()
	_visuals_built = true
	_update_switches_visual()


func configure_level(idx: int) -> void:
	level_index = clampi(idx, 1, 3)
	_load_level_layout()
	if _visuals_built:
		_rebuild_rail_visuals()


func get_grid_size() -> Vector2i:
	match level_index:
		3:
			return Vector2i(13, 12) # 13 cột x 12 hàng
		_:
			return Vector2i(10, 11) # 10 cột x 11 hàng


func get_start_cell() -> Vector2i:
	match level_index:
		3:
			return Vector2i(6, 1)  # (Hàng 1, Cột 6)
		_:
			return Vector2i(8, 1)  # (Hàng 1, Cột 8)


func get_goal_cell() -> Vector2i:
	match level_index:
		1:
			return Vector2i(5, 5)  # (Hàng 5, Cột 5)
		2:
			return Vector2i(4, 5)  # (Hàng 5, Cột 4)
		3:
			return Vector2i(6, 8)  # (Hàng 8, Cột 6)
		_:
			return Vector2i(5, 5)


func get_stations() -> Array[Vector2i]:
	match level_index:
		1:
			return [
				Vector2i(7, 3), # #1 (3, 7)
				Vector2i(1, 4), # #2 (4, 1)
				Vector2i(3, 5), # #3 (5, 3)
				Vector2i(6, 9), # #4 (9, 6)
			]
		2:
			return [
				Vector2i(7, 2), # #1 (2, 7)
				Vector2i(3, 3), # #2 (3, 3)
				Vector2i(5, 3), # #3 (3, 5)
				Vector2i(4, 7), # #4 (7, 4)
				Vector2i(7, 7), # #5 (7, 7)
			]
		3:
			return [
				Vector2i(2, 1),  # Trái đỉnh (1, 2)
				Vector2i(1, 5),  # Trái rìa (5, 1)
				Vector2i(4, 5),  # Trái nội khu (5, 4)
				Vector2i(2, 7),  # Trái đáy (7, 2)
				Vector2i(10, 1), # Phải đỉnh (1, 10)
				Vector2i(8, 5),  # Phải nội khu (5, 8)
				Vector2i(11, 5), # Phải rìa (5, 11)
				Vector2i(10, 7), # Phải đáy (7, 10)
			]
		_:
			return []


func get_inactive_mode_name() -> String:
	return "Ray TÍM" if level_index == 1 else "Ray HỒNG"


func get_inactive_color() -> Color:
	if level_index == 1:
		return Color(0.76, 0.22, 0.96) # Tím
	return Color(0.95, 0.20, 0.64)     # Hồng Magenta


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
	return cell in get_stations()


func is_goal(cell: Vector2i) -> bool:
	return cell == get_goal_cell()


func is_rail_connected(a: Vector2i, b: Vector2i) -> bool:
	var pair := _normalize_edge(a, b)
	if _fixed_edges.has(pair):
		return true
	if is_orange_mode:
		return _orange_edges.has(pair)
	return _inactive_edges.has(pair)


func can_roll(from_cell: Vector2i, push_dir: Vector2i) -> bool:
	return not compute_roll_path(from_cell, push_dir).is_empty()


## Tính toán đường đi của bóng khi đẩy theo hướng `push_dir` từ ô `from_cell`.
func compute_roll_path(from_cell: Vector2i, push_dir: Vector2i) -> Array[Vector3]:
	var next_cell := from_cell + push_dir
	if not is_rail_connected(from_cell, next_cell):
		return []

	var path_cells: Array[Vector2i] = [from_cell]
	var cur := from_cell
	var cur_dir := push_dir

	var max_steps := 80
	while max_steps > 0:
		max_steps -= 1
		cur = cur + cur_dir
		path_cells.append(cur)

		if is_station(cur) or is_goal(cur):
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
		return []

	return _build_smooth_waypoints(path_cells)


## Xử lý các nút gộp hướng một chiều (như nút trung tâm (6, 6) ở Màn 3 khi Hồng)
func _get_forced_direction(cell: Vector2i, in_dir: Vector2i) -> Vector2i:
	if level_index == 3 and not is_orange_mode:
		# Nút (6, 6) trạng thái TẮT (Hồng): gom luồng từ trên (0, 1), phải (-1, 0), trái (1, 0) đi thẳng xuống Đích (6, 8)
		if cell == Vector2i(6, 6) and in_dir != Vector2i(0, -1):
			return Vector2i(0, 1)
	return Vector2i.ZERO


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

		var in_dir := Vector3(float(curr_c.x - prev_c.x), 0, float(curr_c.y - prev_c.y)).normalized()
		var out_dir := Vector3(float(next_c.x - curr_c.x), 0, float(next_c.y - curr_c.y)).normalized()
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


func _normalize_edge(a: Vector2i, b: Vector2i) -> String:
	if a.x < b.x or (a.x == b.x and a.y < b.y):
		return "%d,%d-%d,%d" % [a.x, a.y, b.x, b.y]
	return "%d,%d-%d,%d" % [b.x, b.y, a.x, a.y]


func _add_chain(dict: Dictionary, chain: Array[Vector2i]) -> void:
	for i in range(chain.size() - 1):
		var k := _normalize_edge(chain[i], chain[i + 1])
		dict[k] = true


# =====================================================================
# ĐỊNH NGHĨA DỮ LIỆU ĐƯỜNG RAY CHO CẢ 3 MÀN THEO ĐÚNG GDD
# Lưu ý: Tọa độ Grid (x = Cột, y = Hàng)
# =====================================================================

func _load_level_layout() -> void:
	_fixed_edges.clear()
	_orange_edges.clear()
	_inactive_edges.clear()

	match level_index:
		1:
			_load_level_1()
		2:
			_load_level_2()
		3:
			_load_level_3()


func _load_level_1() -> void:
	# Fixed rails (Màn 1)
	_add_chain(_fixed_edges, [Vector2i(8, 1), Vector2i(7, 1), Vector2i(6, 1), Vector2i(5, 1), Vector2i(4, 1), Vector2i(4, 2)])
	_add_chain(_fixed_edges, [Vector2i(8, 1), Vector2i(8, 2), Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 5)])
	_add_chain(_fixed_edges, [Vector2i(3, 3), Vector2i(2, 3), Vector2i(1, 3), Vector2i(1, 4)])
	_add_chain(_fixed_edges, [Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3)])
	_add_chain(_fixed_edges, [Vector2i(7, 3), Vector2i(7, 4)])
	_add_chain(_fixed_edges, [Vector2i(7, 6), Vector2i(7, 7), Vector2i(7, 8)]) # Nhánh cụt (8, 7)
	_add_chain(_fixed_edges, [Vector2i(1, 4), Vector2i(1, 5), Vector2i(1, 6), Vector2i(1, 7), Vector2i(1, 8)])
	_add_chain(_fixed_edges, [Vector2i(3, 5), Vector2i(2, 5), Vector2i(2, 6), Vector2i(2, 7)])
	_add_chain(_fixed_edges, [Vector2i(3, 5), Vector2i(3, 6), Vector2i(3, 7)])
	_add_chain(_fixed_edges, [Vector2i(3, 9), Vector2i(4, 9), Vector2i(5, 9), Vector2i(6, 9)])
	_add_chain(_fixed_edges, [Vector2i(4, 8), Vector2i(5, 8), Vector2i(5, 7), Vector2i(5, 6), Vector2i(5, 5)])

	# Công tắc TẮT — Ray Tím
	_add_chain(_inactive_edges, [Vector2i(4, 2), Vector2i(4, 3), Vector2i(3, 3)]) # Khúc cua (3, 4) -> rẽ trái sang (4, 1)
	_add_chain(_inactive_edges, [Vector2i(7, 4), Vector2i(7, 5), Vector2i(8, 5)]) # Khúc cua (5, 7) -> vòng lên (1, 8)
	_add_chain(_inactive_edges, [Vector2i(1, 8), Vector2i(2, 8), Vector2i(2, 7)]) # Khúc cua (8, 2) -> vòng lên (5, 3)
	_add_chain(_inactive_edges, [Vector2i(3, 7), Vector2i(3, 8), Vector2i(3, 9)]) # Khúc cua (8, 3) -> thẳng xuống (9, 6)

	# Công tắc BẬT — Ray Cam
	_add_chain(_orange_edges, [Vector2i(4, 2), Vector2i(4, 3), Vector2i(5, 3)])   # Khúc cua (3, 4) -> rẽ phải sang (3, 7)
	_add_chain(_orange_edges, [Vector2i(8, 5), Vector2i(7, 5), Vector2i(7, 6)])   # Khúc cua (5, 7) -> rẽ xuống cụt (8, 7)
	_add_chain(_orange_edges, [Vector2i(1, 8), Vector2i(2, 8), Vector2i(2, 9)])   # Khúc cua (8, 2) -> cụt đáy (9, 2)
	_add_chain(_orange_edges, [Vector2i(3, 9), Vector2i(3, 8), Vector2i(4, 8)])   # Khúc cua (8, 3) -> rẽ phải về Đích Đỏ (5, 5)


func _load_level_2() -> void:
	# Fixed rails (Màn 2)
	_add_chain(_fixed_edges, [
		Vector2i(8, 1), Vector2i(7, 1), Vector2i(6, 1), Vector2i(5, 1), Vector2i(4, 1),
		Vector2i(3, 1), Vector2i(2, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3),
		Vector2i(2, 3), Vector2i(3, 3)
	])
	_add_chain(_fixed_edges, [Vector2i(8, 1), Vector2i(8, 2), Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 5), Vector2i(8, 6), Vector2i(8, 7), Vector2i(7, 7)])
	_add_chain(_fixed_edges, [Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2), Vector2i(7, 2)])
	_add_chain(_fixed_edges, [Vector2i(3, 3), Vector2i(3, 4)])
	_add_chain(_fixed_edges, [Vector2i(5, 3), Vector2i(5, 4), Vector2i(5, 5), Vector2i(5, 6)])
	_add_chain(_fixed_edges, [Vector2i(7, 2), Vector2i(7, 3), Vector2i(7, 4)])
	_add_chain(_fixed_edges, [Vector2i(7, 6), Vector2i(7, 7)])
	_add_chain(_fixed_edges, [Vector2i(7, 7), Vector2i(6, 7)])
	_add_chain(_fixed_edges, [Vector2i(5, 8), Vector2i(5, 9), Vector2i(4, 9), Vector2i(3, 9)]) # Nhánh cụt đáy (9, 3)
	_add_chain(_fixed_edges, [Vector2i(4, 7), Vector2i(3, 7), Vector2i(2, 7), Vector2i(2, 6)])

	# Công tắc TẮT — Ray Hồng
	_add_chain(_inactive_edges, [Vector2i(4, 4), Vector2i(4, 3), Vector2i(5, 3)])                 # (3, 4): xuống dưới nối phải vào (3, 5)
	_add_chain(_inactive_edges, [Vector2i(7, 4), Vector2i(7, 5), Vector2i(7, 6)])                 # (5, 7): nối thông dọc (2, 7) <-> (7, 7)
	_add_chain(_inactive_edges, [Vector2i(6, 7), Vector2i(5, 7), Vector2i(5, 8)])                 # (7, 5): rẽ xuống nhánh cụt đáy (9, 3)
	_add_chain(_inactive_edges, [Vector2i(3, 4), Vector2i(3, 5), Vector2i(2, 5), Vector2i(2, 6)]) # (5, 3)-(5, 2): vòng xuống Trạm (7, 4)

	# Công tắc BẬT — Ray Cam
	_add_chain(_orange_edges, [Vector2i(3, 3), Vector2i(4, 3), Vector2i(4, 2)]) # (3, 4): nối từ Trạm (3, 3) lên hành lang Trạm (2, 7)
	_add_chain(_orange_edges, [Vector2i(7, 6), Vector2i(7, 5), Vector2i(6, 5)]) # (5, 7): ngắt dọc, bẻ sang trái
	_add_chain(_orange_edges, [Vector2i(4, 7), Vector2i(5, 7), Vector2i(5, 6)]) # (7, 5): rẽ lên trục cột 5 tới Trạm (3, 5)
	_add_chain(_orange_edges, [Vector2i(3, 4), Vector2i(3, 5), Vector2i(4, 5)]) # (5, 3): mở lối ngang thẳng vào Đích Đỏ (5, 4)
	_add_chain(_orange_edges, [Vector2i(2, 6), Vector2i(2, 5), Vector2i(1, 5)]) # (5, 2): bẻ sang trái vào ô cụt (5, 1)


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
	_add_chain(_inactive_edges, [Vector2i(6, 2), Vector2i(6, 3), Vector2i(5, 3)])  # Ngã rẽ đỉnh (3, 6) -> cánh Trái
	_add_chain(_inactive_edges, [Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 5)])  # Cánh trên Trái (4, 2) -> dọc thẳng
	_add_chain(_inactive_edges, [Vector2i(10, 3), Vector2i(10, 4), Vector2i(11, 4)]) # Cánh trên Phải (4, 10) -> rẽ rìa phải
	_add_chain(_inactive_edges, [Vector2i(4, 6), Vector2i(4, 7), Vector2i(3, 7)])  # Nội khu Trái -> lên Trạm (5, 4)
	_add_chain(_inactive_edges, [Vector2i(8, 6), Vector2i(8, 7), Vector2i(8, 8)])  # Nội khu Phải -> xuống vòng đáy phải
	_add_chain(_inactive_edges, [Vector2i(5, 6), Vector2i(6, 6), Vector2i(7, 6)])  # Trung tâm (6, 6) ngang nối chữ S
	_add_chain(_inactive_edges, [Vector2i(6, 5), Vector2i(6, 6), Vector2i(6, 7), Vector2i(6, 8)]) # Trung tâm mở thẳng vào Đích Đỏ
	_add_chain(_inactive_edges, [Vector2i(5, 8), Vector2i(5, 9), Vector2i(6, 9)])  # Khúc cua đáy (9, 5) -> lên Đích Đỏ

	# Công tắc BẬT — Ray Cam
	_add_chain(_orange_edges, [Vector2i(6, 2), Vector2i(6, 3), Vector2i(7, 3)])    # Ngã rẽ đỉnh (3, 6) -> cánh Phải
	_add_chain(_orange_edges, [Vector2i(2, 3), Vector2i(2, 4), Vector2i(1, 4)])    # Cánh trên Trái (4, 2) -> rẽ rìa trái
	_add_chain(_orange_edges, [Vector2i(10, 3), Vector2i(10, 4), Vector2i(10, 5)]) # Cánh trên Phải (4, 10) -> dọc thẳng
	_add_chain(_orange_edges, [Vector2i(4, 6), Vector2i(4, 7), Vector2i(4, 8)])    # Nội khu Trái -> xuống vòng đáy trái
	_add_chain(_orange_edges, [Vector2i(8, 6), Vector2i(8, 7), Vector2i(9, 7)])    # Nội khu Phải -> lên Trạm (5, 8)
	_add_chain(_orange_edges, [Vector2i(7, 6), Vector2i(6, 6), Vector2i(6, 7), Vector2i(7, 7)]) # Khóa chữ C đóng kín Đích Đỏ
	_add_chain(_orange_edges, [Vector2i(5, 8), Vector2i(5, 9), Vector2i(5, 10)])   # Khúc cua đáy -> xuống ô cụt (10, 5)


# =====================================================================
# TẠO MÔ HÌNH 3D CHO ĐƯỜNG RAY
# =====================================================================

func _init_materials() -> void:
	_mat_fixed = StandardMaterial3D.new()
	_mat_fixed.albedo_color = Color(0.35, 0.40, 0.32)
	_mat_fixed.metallic = 0.65
	_mat_fixed.roughness = 0.35

	_mat_orange = StandardMaterial3D.new()
	_mat_orange.albedo_color = Color(1.0, 0.58, 0.12)
	_mat_orange.emission_enabled = true
	_mat_orange.emission = Color(1.0, 0.52, 0.08)
	_mat_orange.emission_energy_multiplier = 2.4

	_mat_inactive = StandardMaterial3D.new()
	var ic: Color = get_inactive_color()
	_mat_inactive.albedo_color = ic
	_mat_inactive.emission_enabled = true
	_mat_inactive.emission = ic * 0.92
	_mat_inactive.emission_energy_multiplier = 2.4

	_mat_sleeper = StandardMaterial3D.new()
	_mat_sleeper.albedo_color = Color(0.38, 0.26, 0.18)
	_mat_sleeper.roughness = 0.85


func _build_rail_visuals() -> void:
	_fixed_rails_group = Node3D.new()
	_fixed_rails_group.name = "FixedRails"
	add_child(_fixed_rails_group)

	_orange_rails_group = Node3D.new()
	_orange_rails_group.name = "OrangeSwitchRails"
	add_child(_orange_rails_group)

	_inactive_rails_group = Node3D.new()
	_inactive_rails_group.name = "InactiveSwitchRails"
	add_child(_inactive_rails_group)

	_render_edge_set(_fixed_rails_group, _fixed_edges, _mat_fixed, 0.11)
	_render_edge_set(_orange_rails_group, _orange_edges, _mat_orange, 0.13)
	_render_edge_set(_inactive_rails_group, _inactive_edges, _mat_inactive, 0.13)


func _rebuild_rail_visuals() -> void:
	for grp: Node3D in [_fixed_rails_group, _orange_rails_group, _inactive_rails_group]:
		if grp != null:
			for ch: Node in grp.get_children():
				grp.remove_child(ch)
				ch.queue_free()
	var ic: Color = get_inactive_color()
	_mat_inactive.albedo_color = ic
	_mat_inactive.emission = ic * 0.92
	_render_edge_set(_fixed_rails_group, _fixed_edges, _mat_fixed, 0.11)
	_render_edge_set(_orange_rails_group, _orange_edges, _mat_orange, 0.13)
	_render_edge_set(_inactive_rails_group, _inactive_edges, _mat_inactive, 0.13)
	_update_switches_visual()


func _render_edge_set(parent: Node3D, edges: Dictionary, mat: Material, rail_radius: float) -> void:
	for k: String in edges:
		var parts := k.split("-")
		var pA_str := parts[0].split(",")
		var pB_str := parts[1].split(",")
		var cA := Vector2i(int(pA_str[0]), int(pA_str[1]))
		var cB := Vector2i(int(pB_str[0]), int(pB_str[1]))

		var wA := grid_to_world(cA, 0.15)
		var wB := grid_to_world(cB, 0.15)
		_create_dual_rail_segment(parent, wA, wB, mat, rail_radius)


func _create_dual_rail_segment(parent: Node3D, pA: Vector3, pB: Vector3, mat: Material, r: float) -> void:
	var diff := pB - pA
	var dist := diff.length()
	if dist <= 0.001:
		return

	var mid := (pA + pB) * 0.5
	var dir := diff.normalized()
	var offset_dist := 0.65
	var perp := Vector3(-dir.z, 0, dir.x).normalized() * offset_dist

	for side: float in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = dist
		cyl.radial_segments = 12
		rail.mesh = cyl
		rail.material_override = mat

		var side_mid: Vector3 = mid + perp * side
		rail.position = side_mid

		var up := Vector3.UP
		if absf(dir.dot(up)) < 0.99:
			var axis := up.cross(dir).normalized()
			var angle := acos(clampf(up.dot(dir), -1.0, 1.0))
			rail.transform.basis = Basis(axis, angle)

		parent.add_child(rail)

	for t_off in [-0.25, 0.25]:
		var sleeper := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.8, 0.10, 0.45)
		sleeper.mesh = box
		sleeper.material_override = _mat_sleeper
		sleeper.position = mid + dir * (dist * t_off) + Vector3(0, -0.05, 0)
		if absf(dir.dot(Vector3.UP)) < 0.99:
			sleeper.rotation.y = atan2(-dir.x, -dir.z) + PI * 0.5
		parent.add_child(sleeper)


func _update_switches_visual() -> void:
	if _orange_rails_group == null or _inactive_rails_group == null:
		return

	if not is_inside_tree():
		_orange_rails_group.position.y = 0.0 if is_orange_mode else -0.40
		_inactive_rails_group.position.y = -0.40 if is_orange_mode else 0.0
		_set_group_emission(_orange_rails_group, 2.4 if is_orange_mode else 0.0)
		_set_group_emission(_inactive_rails_group, 0.0 if is_orange_mode else 2.4)
		return

	var t := create_tween()
	t.set_parallel(true)

	if is_orange_mode:
		t.tween_property(_orange_rails_group, "position:y", 0.0, 0.25)
		t.tween_property(_inactive_rails_group, "position:y", -0.40, 0.25)
		_set_group_emission(_orange_rails_group, 2.4)
		_set_group_emission(_inactive_rails_group, 0.0)
	else:
		t.tween_property(_inactive_rails_group, "position:y", 0.0, 0.25)
		t.tween_property(_orange_rails_group, "position:y", -0.40, 0.25)
		_set_group_emission(_inactive_rails_group, 2.4)
		_set_group_emission(_orange_rails_group, 0.0)


func _set_group_emission(grp: Node3D, energy: float) -> void:
	for c in grp.get_children():
		if c is MeshInstance3D and c.material_override is StandardMaterial3D:
			(c.material_override as StandardMaterial3D).emission_energy_multiplier = energy
