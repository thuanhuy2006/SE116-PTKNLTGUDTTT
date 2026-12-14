class_name PyramidQuizGuide
extends Node3D

## Dẫn đường tới 2 câu đố mở cửa Kim Tự Tháp (Quiz 1 / Quiz 2) – chủ yếu bằng hình, không phụ thuộc HUD:
## - 2 hàng đuốc tắt (`trails`, mỗi hàng là 1 node chứa các PyramidTorch xếp từ cửa ra tới miệng hố) nối 2 ổ khóa
##   trên cửa với 2 hố câu đố. Giải xong hố nào thì cả hàng đuốc của hố đó bừng sáng (unlock_sources của đuốc)
##   cùng lúc cầu lửa bay về ổ khóa (DesertV3PyramidGateController).
## - Foxy tới gần cửa (`wave_radius`) khi còn hố chưa giải → một làn lửa chạy dọc hàng đuốc từ cửa ra miệng hố
##   chưa giải (lặp mỗi `wave_interval` s khi còn đứng gần) – "đi theo lửa".
## - Lần đầu Foxy xuống một hố → camera lia tới bệ đích đỏ rồi tới trụ lật ray của hố đó (cho thấy phải đưa bóng
##   tới đâu và cái gì đổi được đường ray), kèm 1 dòng HUD ngắn.

@export var quizzes: Array[NodePath] = []
@export var trails: Array[NodePath] = []
@export var door: NodePath
@export var wave_radius := 14.0
@export var wave_interval := 5.0
## Tâm + nửa kích thước (x, z) mỗi hố – vào trong là tính "đã xuống hố"
@export var pit_centers: Array[Vector3] = []
@export var pit_half_size := Vector2(13.0, 13.0)
@export var pit_messages: Array[String] = []

var _wave_cd := 0.0
var _visited: Array[bool] = []
var _waving: Array[bool] = []


func _ready() -> void:
	_visited.resize(pit_centers.size())
	_visited.fill(false)
	_waving.resize(trails.size())
	_waving.fill(false)


func _quiz(i: int) -> Node:
	return get_node_or_null(quizzes[i]) if i < quizzes.size() else null


func is_solved(i: int) -> bool:
	var q := _quiz(i)
	return q != null and q.get("is_on") == true


func trail_torches(i: int) -> Array[Node]:
	var out: Array[Node] = []
	var t := get_node_or_null(trails[i]) if i < trails.size() else null
	if t:
		for c in t.get_children():
			if c.has_method("set_lit"):
				out.append(c)
	return out


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _physics_process(delta: float) -> void:
	var p := _player()
	if p == null:
		return
	_wave_cd = maxf(_wave_cd - delta, 0.0)
	var d := get_node_or_null(door) as Node3D
	if d and _wave_cd <= 0.0 and p.global_position.distance_to(d.global_position) <= wave_radius:
		var any := false
		for i in trails.size():
			if not is_solved(i):
				_run_wave(i)
				any = true
		if any:
			_wave_cd = wave_interval
	for i in pit_centers.size():
		if _visited[i]:
			continue
		var c := pit_centers[i]
		if absf(p.global_position.x - c.x) <= pit_half_size.x and absf(p.global_position.z - c.z) <= pit_half_size.y \
				and p.global_position.y < c.y + 1.0:
			_visited[i] = true
			_show_pit(i)


## Làn lửa chạy dọc hàng đuốc từ cửa ra miệng hố (đuốc của hố chưa giải bật rồi tắt lần lượt)
func start_wave(i: int) -> void:
	_run_wave(i)


func _run_wave(i: int) -> void:
	if _waving[i]:
		return
	_waving[i] = true
	var torches := trail_torches(i)
	var tw := create_tween()
	for k in torches.size():
		var t: Node = torches[k]
		tw.tween_callback(func() -> void:
			if is_instance_valid(t) and not is_solved(i):
				t.call("set_lit", true))
		tw.tween_interval(0.16)
	tw.tween_interval(0.5)
	for k in torches.size():
		var t: Node = torches[k]
		tw.tween_callback(func() -> void:
			if is_instance_valid(t) and not is_solved(i):
				t.call("set_lit", false))
		tw.tween_interval(0.08)
	tw.tween_callback(func() -> void: _waving[i] = false)


func _show_pit(i: int) -> void:
	if is_solved(i):
		return
	var q := _quiz(i) as Node3D
	if q == null:
		return
	if q.has_method(&"ensure_loaded"):
		var loaded: Variant = q.call(&"ensure_loaded")
		if loaded is Node3D:
			q = loaded
	var goal := q.get_node_or_null("GoalPad") as Node3D
	if goal == null:
		goal = q.get_node_or_null("GoalPlatform") as Node3D
	var sw := q.get_node_or_null("RailSwitch") as Node3D
	if goal:
		CameraFocus.show(self, goal.global_position, 1.6)
	if sw:
		CameraFocus.show(self, sw.global_position, 1.4)
	if i < pit_messages.size() and pit_messages[i] != "":
		get_tree().call_group("hud", "flash_message", pit_messages[i], 3.5)
