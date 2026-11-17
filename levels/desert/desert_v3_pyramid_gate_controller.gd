class_name DesertV3PyramidGateController
extends Node3D

## Bộ điều khiển đại cổng Kim Tự Tháp Desert V3:
## Theo dõi trạng thái giải đố của Quiz 1 và Quiz 2.
## Khi 1 trong 2 được giải: Thắp sáng đuốc brazier tương ứng và báo HUD (1/2).
## Khi cả 2 được giải: Thắp sáng cả 2 đuốc, hạ cổng PyramidApproachBarrier và báo HUD (2/2).

signal gate_opened

@export var quiz1_path: NodePath
@export var quiz2_path: NodePath
@export var gate_path: NodePath
@export var sandstorm_path: NodePath
@export var brazier1_path: NodePath
@export var brazier2_path: NodePath

var quiz1_solved: bool = false
var quiz2_solved: bool = false
var gate_unlocked: bool = false
var is_on: bool = false

var _quiz1: Node
var _quiz2: Node
var _gate: Node
var _sandstorm: Node
var _brazier1: Node
var _brazier2: Node


func _ready() -> void:
	if not quiz1_path.is_empty():
		_quiz1 = get_node_or_null(quiz1_path)
	if not quiz2_path.is_empty():
		_quiz2 = get_node_or_null(quiz2_path)
	if not gate_path.is_empty():
		_gate = get_node_or_null(gate_path)
	if not sandstorm_path.is_empty():
		_sandstorm = get_node_or_null(sandstorm_path)
	if not brazier1_path.is_empty():
		_brazier1 = get_node_or_null(brazier1_path)
	if not brazier2_path.is_empty():
		_brazier2 = get_node_or_null(brazier2_path)

	_set_brazier_lit(_brazier1, false)
	_set_brazier_lit(_brazier2, false)

	if _quiz1 != null:
		if _quiz1.has_signal("puzzle_solved"):
			if not _quiz1.is_connected("puzzle_solved", _on_quiz1_solved):
				_quiz1.connect("puzzle_solved", _on_quiz1_solved)
		if bool(_quiz1.get("is_on")):
			_on_quiz_solved(1)

	if _quiz2 != null:
		if _quiz2.has_signal("puzzle_solved"):
			if not _quiz2.is_connected("puzzle_solved", _on_quiz2_solved):
				_quiz2.connect("puzzle_solved", _on_quiz2_solved)
		if bool(_quiz2.get("is_on")):
			_on_quiz_solved(2)


func _on_quiz1_solved() -> void:
	_on_quiz_solved(1)


func _on_quiz2_solved() -> void:
	_on_quiz_solved(2)


func _on_quiz_solved(idx: int) -> void:
	if idx == 1:
		if quiz1_solved:
			return
		quiz1_solved = true
		_set_brazier_lit(_brazier1, true)
	elif idx == 2:
		if quiz2_solved:
			return
		quiz2_solved = true
		_set_brazier_lit(_brazier2, true)

	if quiz1_solved and quiz2_solved:
		if not gate_unlocked:
			gate_unlocked = true
			is_on = true
			if _gate != null and _gate.has_method("open"):
				_gate.call("open")
			if _sandstorm != null and _sandstorm.has_method("open"):
				_sandstorm.call("open")
			gate_opened.emit()
			get_tree().call_group("hud", "flash_message", "Cả 2 Quiz đã hoàn thành — Đại Cổng Kim Tự Tháp đã mở!", 3.0)
	else:
		get_tree().call_group("hud", "flash_message", "Đã giải Quiz %d (1/2) — Ngọn đuốc Kim Tự Tháp đã thắp sáng!" % idx, 2.5)


func _set_brazier_lit(brazier: Node, lit: bool) -> void:
	if brazier == null:
		return
	var flame := brazier.get_node_or_null("Flame")
	if flame != null:
		flame.visible = lit
	var light := brazier.get_node_or_null("OmniLight3D")
	if light == null:
		light = brazier.get_node_or_null("Light")
	if light is OmniLight3D:
		var o := light as OmniLight3D
		o.visible = lit
		o.light_energy = 2.5 if lit else 0.0
