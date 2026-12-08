class_name MountainHingedRamp
extends Node3D

## Cầu Bản Lề (Hinged Platform / Pivot Ramp) cho Map 4:
## - Ban đầu bệ cầu bị khối đá chêm nứt (`CrackedWedge`) giữ nâng góc `raised_angle_deg` (chặn lối / chưa bắc tới bờ kia).
## - Khi Foxy dùng BÚA đập vỡ `CrackedWedge`, đầu cầu hạ sập xuống `dropped_angle_deg` tạo thành dốc leo tầng hoặc cầu vượt vực.

signal ramp_dropped

@export var required_weapon: StringName = &"Hammer"
@export var raised_angle_deg: float = 18.0
@export var dropped_angle_deg: float = 0.0
@export var drop_duration: float = 0.55
@export var announce_camera: bool = false
@export var chasm_blocker_width: float = 0.0
@export var hint_text: String = "Đập vỡ đá chêm bằng Búa để sập cầu!"

var is_on: bool = false
var _hint_cd: float = 0.0
var _ramp_pivot: Node3D
var _wedge: Node3D
var _chasm_blocker: StaticBody3D


func _ready() -> void:
	_ramp_pivot = get_node_or_null("RampPivot") as Node3D
	_wedge = get_node_or_null("CrackedWedge") as Node3D
	if Engine.is_editor_hint():
		if _ramp_pivot != null:
			_ramp_pivot.rotation_degrees.x = raised_angle_deg
		return
	_setup_chasm_blocker()
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("is_cleared") and bool(sm.call("is_cleared", self)):
		_apply_dropped(true)
	else:
		if _ramp_pivot != null:
			_ramp_pivot.rotation_degrees.x = raised_angle_deg
		_set_walk_colliders_disabled(true)


func _setup_chasm_blocker() -> void:
	if chasm_blocker_width <= 0.0:
		return
	_chasm_blocker = get_node_or_null("ChasmBlocker") as StaticBody3D
	if _chasm_blocker != null:
		return
	var sx := maxf(absf(scale.x), 0.1)
	var sy := maxf(absf(scale.y), 0.1)
	var sz := maxf(absf(scale.z), 0.1)
	_chasm_blocker = StaticBody3D.new()
	_chasm_blocker.name = "ChasmBlocker"
	_chasm_blocker.collision_layer = 8
	_chasm_blocker.collision_mask = 0
	_chasm_blocker.add_to_group("bullet_pass_through")
	_chasm_blocker.position = Vector3(0.0, 4.0 / sy, 0.6 / sz)
	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var box := BoxShape3D.new()
	box.size = Vector3(chasm_blocker_width / sx, 16.0 / sy, 1.8 / sz)
	cs.shape = box
	_chasm_blocker.add_child(cs)
	add_child(_chasm_blocker)


func _set_walk_colliders_disabled(disabled: bool) -> void:
	var deck := get_node_or_null("RampPivot/RampDeck")
	if deck != null:
		for c in deck.get_children():
			if c is CollisionShape3D:
				c.set_deferred("disabled", disabled)
	var entry_slope := get_node_or_null("HingeBase/EntrySlopeCol") as CollisionShape3D
	if entry_slope != null:
		entry_slope.set_deferred("disabled", disabled)


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta


func can_highlight_part(_part_id: StringName) -> bool:
	return not is_on


func on_part_hammer_wave_hit(part_id: StringName, from: Vector3, _source_kind: StringName) -> void:
	on_part_hit(part_id, from, false)


func on_part_hit(_part_id: StringName, _from: Vector3, _from_echo: bool) -> void:
	if is_on:
		return
	var p := _find_player()
	if p == null or p.get("current_weapon") != required_weapon:
		_shake_wedge()
		return
	_drop_ramp()


func _drop_ramp() -> void:
	_apply_dropped(false)
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("mark_cleared"):
		sm.call("mark_cleared", self)
	if announce_camera:
		CameraFocus.show(self, global_position)
	ramp_dropped.emit()


func _apply_dropped(instant: bool) -> void:
	is_on = true
	if _chasm_blocker != null:
		for c in _chasm_blocker.get_children():
			if c is CollisionShape3D:
				c.set_deferred("disabled", true)
	_set_walk_colliders_disabled(false)
	if _wedge != null:
		_wedge.remove_from_group("tail_hittable")
		_wedge.remove_from_group("weapon_obstacle")
		for c in _wedge.get_children():
			if c is CollisionShape3D:
				c.set_deferred("disabled", true)
		_wedge.visible = false
	if _ramp_pivot != null:
		if instant:
			_ramp_pivot.rotation_degrees.x = dropped_angle_deg
		else:
			var tw := create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tw.tween_property(_ramp_pivot, "rotation_degrees:x", dropped_angle_deg, drop_duration)


func _shake_wedge() -> void:
	if _wedge != null:
		var tw := create_tween()
		tw.tween_property(_wedge, "position:x", 0.07, 0.04)
		tw.tween_property(_wedge, "position:x", -0.07, 0.04)
		tw.tween_property(_wedge, "position:x", 0.0, 0.04)
	if _hint_cd <= 0.0:
		_hint_cd = 2.2
		get_tree().call_group("hud", "flash_message", hint_text, 2.0)


func _find_player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if not ps.is_empty() else null
