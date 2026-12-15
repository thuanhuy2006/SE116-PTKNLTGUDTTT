class_name LazyQuizSlot
extends Node3D

## Nạp lười scene câu đố đường ray (Quiz1 / Quiz2) trong Sa mạc: lúc vào màn chưa tạo ~200 node ray + bóng + trụ,
## chỉ nạp khi Foxy lại gần hố câu đố (`load_radius`) hoặc khi controller / hướng dẫn cần truy vấn (`ensure_loaded()`).
## Giữ cùng interface với `RailPuzzleController` (`is_on`, `puzzle_solved`) để `PyramidGateController`, `PyramidQuizGuide`
## và `PyramidTorch.unlock_sources` hoạt động không cần biết đã nạp hay chưa.

signal puzzle_solved

@export_file("*.tscn") var quiz_scene_path: String = ""
@export var embedded_mode: bool = true
@export var load_radius: float = 55.0
@export var pit_center_offset: Vector3 = Vector3(9.0, 0.0, 10.0)

var is_on: bool = false:
	set(v):
		is_on = v
		if _quiz != null and is_instance_valid(_quiz) and bool(_quiz.get(&"is_on")) != v:
			_quiz.set(&"is_on", v)
			if v and _quiz.has_signal(&"puzzle_solved"):
				_on_child_solved()

var _quiz: Node3D = null
var _check_t: float = 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		return
	var sm := get_tree().root.get_node_or_null(^"SaveManager")
	if sm != null and bool(sm.call(&"is_cleared", self)):
		is_on = true


func _process(delta: float) -> void:
	if _quiz != null or quiz_scene_path == "":
		set_process(false)
		return
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = 0.3
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p == null or not p.is_inside_tree():
		return
	var center := global_position + pit_center_offset
	if p.global_position.distance_squared_to(center) <= load_radius * load_radius:
		ensure_loaded()


func ensure_loaded() -> Node3D:
	if _quiz != null and is_instance_valid(_quiz):
		return _quiz
	if quiz_scene_path == "" or not ResourceLoader.exists(quiz_scene_path):
		return null
	var pck := load(quiz_scene_path) as PackedScene
	if pck == null:
		return null
	var inst := pck.instantiate() as Node3D
	if inst == null:
		return null
	inst.name = "QuizRoot"
	inst.set(&"embedded_mode", embedded_mode)
	add_child(inst)
	_quiz = inst
	set_process(false)
	if inst.has_signal(&"puzzle_solved"):
		inst.connect(&"puzzle_solved", _on_child_solved)
	if is_on:
		inst.set(&"is_on", true)
	return _quiz


## Truy vấn node con bên trong scene câu đố đã nạp lười (vd. RailManager, PuzzleBall dưới `QuizRoot`).
func get_inner_node(rel_path: NodePath) -> Node:
	if _quiz == null or not is_instance_valid(_quiz):
		return null
	return _quiz.get_node_or_null(rel_path)


func _on_child_solved() -> void:
	var already := is_on
	is_on = true
	if not Engine.is_editor_hint() and is_inside_tree():
		var sm := get_tree().root.get_node_or_null(^"SaveManager")
		if sm != null:
			sm.call(&"mark_cleared", self)
	if not already:
		puzzle_solved.emit()
