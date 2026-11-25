@tool
class_name ChimePuzzle
extends Node3D

## Câu đố chuông gió trên hiên nhà sàn: 3 cột chuông cao thấp khác nhau, mỗi chuông một màu mực nước (nâu bùn · xanh
## lá · xanh nước – `WaterTower.LEVEL_COLORS`). Gõ (chém / bắn) đúng thứ tự **thấp → cao** như thước nước trên Tháp
## điều thủy (cột thấp nhất = mực Thấp) → `is_on` + signal `solved` (mở cửa chòi). Sai thứ tự → cả 3 chuông tắt, kêu
## rè, làm lại. Thứ tự đặt các cột trên hiên bị xáo (`layout` – vị trí x cục bộ theo thứ tự màu) để phải nhìn độ cao.

signal solved

@export var layout: Array = [1.6, -1.6, 0.0]:
	set(v):
		layout = v
		_rebuild()
@export var spacing_z := 0.0

const POST_H := [0.9, 1.5, 2.1]

var is_on := false
var _next := 0
var _bells: Array = []


class ChimeBody extends StaticBody3D:
	var puzzle: Node
	var idx := 0

	func _ready() -> void:
		if not Engine.is_editor_hint():
			add_to_group("tail_hittable")
			add_to_group("gun_target")

	func is_aimable() -> bool:
		return puzzle != null and not bool(puzzle.get("is_on"))

	func aim_cone() -> float:
		return 30.0

	func can_highlight() -> bool:
		return is_aimable()

	func on_tail_hit(_from: Vector3, _e := false) -> void:
		puzzle.call("strike", idx)

	func on_shot(_impact: Vector3) -> void:
		puzzle.call("strike", idx)


func _ready() -> void:
	_rebuild()


func strike(i: int) -> void:
	if is_on:
		return
	var b: Dictionary = _bells[i]
	if b["lit"]:
		return
	_swing(b["bell"])
	if i == _next:
		b["lit"] = true
		_set_lit(b, true)
		_next += 1
		if _next >= _bells.size():
			is_on = true
			get_tree().call_group("hud", "flash_message", "Chuông ngân đúng thứ tự – cửa chòi mở!", 2.2)
			solved.emit()
	else:
		_next = 0
		for bb in _bells:
			bb["lit"] = false
			_set_lit(bb, false)
		get_tree().call_group("hud", "flash_message", "Chuông kêu rè… sai thứ tự.", 1.6)


func _swing(n: Node3D) -> void:
	var tw := n.create_tween()
	tw.tween_property(n, "rotation:z", 0.5, 0.1)
	tw.tween_property(n, "rotation:z", -0.35, 0.18)
	tw.tween_property(n, "rotation:z", 0.0, 0.25)


func _set_lit(b: Dictionary, on: bool) -> void:
	var m := b["mat"] as StandardMaterial3D
	m.emission_energy_multiplier = 2.2 if on else 0.25


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for ch in get_children():
		ch.free()
	_bells.clear()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.31, 0.21)
	for i in 3:
		var body := ChimeBody.new()
		body.puzzle = self
		body.idx = i
		body.position = Vector3(float(layout[i]), 0, spacing_z * i)
		add_child(body)
		var h: float = POST_H[i]
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.7, h + 1.0, 0.7)
		cs.shape = bs
		cs.position.y = (h + 1.0) * 0.5
		body.add_child(cs)
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.16, h, 0.16)
		post.mesh = pm
		post.material_override = wood
		post.position.y = h * 0.5
		body.add_child(post)
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.6, 0.1, 0.1)
		arm.mesh = am
		arm.material_override = wood
		arm.position = Vector3(0.2, h, 0)
		body.add_child(arm)
		var pivot := Node3D.new()
		pivot.position = Vector3(0.42, h - 0.05, 0)
		body.add_child(pivot)
		var col: Color = WaterTower.LEVEL_COLORS[i]
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.metallic = 0.4
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.25
		var bell := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.1
		cm.bottom_radius = 0.24
		cm.height = 0.36
		bell.mesh = cm
		bell.material_override = m
		bell.position.y = -0.25
		pivot.add_child(bell)
		_bells.append({"bell": pivot, "mat": m, "lit": false})
