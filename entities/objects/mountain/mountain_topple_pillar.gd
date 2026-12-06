class_name MountainTopplePillar
extends Node3D

## Cột Đá Cổ Đổ Làm Cầu (Mountain Topple Pillar):
## - Chân cột (`CrackedBase`) nứt phát sáng; đập Búa vào chân cột sẽ làm thân cột 6.2m đổ rạp về phía -Z cục bộ,
##   tạo thành cây cầu đá vững chắc bắc qua khe vực hoặc khe dung nham.

signal toppled

const CurtainScript := preload("res://components/puzzle/chasm_curtain.gd")

@export var required_weapon: StringName = &"Hammer"
@export var topple_angle_deg: float = -90.0
@export var topple_duration: float = 0.65
@export var announce_camera: bool = false
@export var chasm_blocker_width: float = 0.0
@export var hint_text: String = "Chân cột đã nứt – dùng Búa đập để đổ làm cầu!"
## Màu màn chắn khe (cam = dung nham, xanh lơ = nước / vực) và dòng HUD khi Foxy bị hất lại
@export var curtain_color := Color(0.45, 0.85, 1.0)
@export var curtain_hint: String = "Màn chắn phong ấn khe – đổ cột làm cầu để qua!"

var is_on: bool = false
var _hint_cd: float = 0.0
var _shaft_pivot: Node3D
var _cracked_base: Node3D
var _chasm_blocker: StaticBody3D


func _ready() -> void:
	_shaft_pivot = get_node_or_null("ShaftPivot") as Node3D
	_cracked_base = get_node_or_null("CrackedBase") as Node3D
	if Engine.is_editor_hint():
		return
	_setup_chasm_blocker()
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("is_cleared") and bool(sm.call("is_cleared", self)):
		_apply_toppled(true)


func _setup_chasm_blocker() -> void:
	if chasm_blocker_width <= 0.0:
		return
	_chasm_blocker = get_node_or_null("ChasmBlocker") as StaticBody3D
	if _chasm_blocker != null:
		return
	# Màn chắn nhìn thấy được giữa khe (không còn tường vô hình): hất Foxy về bờ thay vì rơi xuống khe
	var curtain := CurtainScript.new()
	curtain.name = "ChasmBlocker"
	curtain.set("curtain_color", curtain_color)
	curtain.set("hint_text", curtain_hint)
	curtain.position = Vector3(0.0, 4.0 / maxf(absf(scale.y), 0.1), -3.0 / maxf(absf(scale.z), 0.1))
	curtain.call("build", chasm_blocker_width, 2.4, 16.0, -5.5, 0.5, scale)
	_chasm_blocker = curtain
	add_child(_chasm_blocker)


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta


func can_highlight_part(_part_id: StringName) -> bool:
	return not is_on


func on_part_hammer_wave_hit(part_id: StringName, from: Vector3) -> void:
	on_part_hit(part_id, from, true)


func on_part_hit(_part_id: StringName, _from: Vector3, _from_echo: bool) -> void:
	if is_on:
		return
	var p := _find_player()
	if p == null or p.get("current_weapon") != required_weapon:
		_shake_base()
		return
	_topple()


func _topple() -> void:
	_apply_toppled(false)
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("mark_cleared"):
		sm.call("mark_cleared", self)
	if announce_camera:
		CameraFocus.show(self, global_position)
	toppled.emit()


func _apply_toppled(instant: bool) -> void:
	is_on = true
	if _chasm_blocker != null:
		if _chasm_blocker.has_method("fade_out"):
			_chasm_blocker.call("fade_out", instant)
		for c in _chasm_blocker.get_children():
			if c is CollisionShape3D:
				c.set_deferred("disabled", true)
	if _cracked_base != null:
		_cracked_base.remove_from_group("tail_hittable")
		_cracked_base.remove_from_group("weapon_obstacle")
	if _shaft_pivot != null:
		if instant:
			_shaft_pivot.rotation_degrees.x = topple_angle_deg
		else:
			var tw := create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tw.tween_property(_shaft_pivot, "rotation_degrees:x", topple_angle_deg, topple_duration)


func _shake_base() -> void:
	if _shaft_pivot != null:
		var tw := create_tween()
		tw.tween_property(_shaft_pivot, "rotation_degrees:z", 1.8, 0.05)
		tw.tween_property(_shaft_pivot, "rotation_degrees:z", -1.8, 0.05)
		tw.tween_property(_shaft_pivot, "rotation_degrees:z", 0.0, 0.05)
	if _hint_cd <= 0.0:
		_hint_cd = 2.2
		get_tree().call_group("hud", "flash_message", hint_text, 2.0)


func _find_player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if not ps.is_empty() else null
