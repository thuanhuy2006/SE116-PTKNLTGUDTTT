class_name MountainHingedRamp
extends Node3D

## Cầu Bản Lề (Hinged Platform / Pivot Ramp) cho Map 4:
## - Ban đầu bệ cầu bị khối đá chêm nứt (`CrackedWedge`) giữ nâng góc `raised_angle_deg` (chặn lối / chưa bắc tới bờ kia).
## - Khi Foxy dùng BÚA đập vỡ `CrackedWedge`, đầu cầu hạ sập xuống `dropped_angle_deg` tạo thành dốc leo tầng hoặc cầu vượt vực.

signal ramp_dropped

const CurtainScript := preload("res://components/puzzle/chasm_curtain.gd")

@export var required_weapon: StringName = &"Hammer"
@export var raised_angle_deg: float = 18.0
@export var dropped_angle_deg: float = 0.0
@export var drop_duration: float = 0.55
@export var announce_camera: bool = false
@export var chasm_blocker_width: float = 0.0
@export var hint_text: String = "Đập vỡ đá chêm bằng Búa để sập cầu!"
## Màu màn chắn khe (cam = dung nham, xanh lơ = nước / vực) và dòng HUD khi Foxy bị hất lại
@export var curtain_color := Color(1.0, 0.55, 0.2)
@export var curtain_hint: String = "Màn chắn phong ấn khe – hạ cầu để qua!"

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
	# Màn chắn nhìn thấy được giữa khe (không còn tường vô hình): hất Foxy về bờ thay vì rơi xuống khe
	var curtain := CurtainScript.new()
	curtain.name = "ChasmBlocker"
	curtain.set("curtain_color", curtain_color)
	curtain.set("hint_text", curtain_hint)
	curtain.position = Vector3(0.0, 4.0 / maxf(absf(scale.y), 0.1), 0.6 / maxf(absf(scale.z), 0.1))
	curtain.call("build", chasm_blocker_width, 1.8, 16.0, -5.5, 0.5, scale)
	_chasm_blocker = curtain
	add_child(_chasm_blocker)


func _set_walk_colliders_disabled(disabled: bool, deferred: bool = true) -> void:
	var deck := get_node_or_null("RampPivot/RampDeck")
	if deck != null:
		for c in deck.get_children():
			if c is CollisionShape3D:
				if deferred:
					c.set_deferred("disabled", disabled)
				else:
					(c as CollisionShape3D).disabled = disabled
	var entry_slope := get_node_or_null("HingeBase/EntrySlopeCol") as CollisionShape3D
	if entry_slope != null:
		if deferred:
			entry_slope.set_deferred("disabled", disabled)
		else:
			entry_slope.disabled = disabled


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
	if _wedge != null:
		_wedge.remove_from_group("tail_hittable")
		_wedge.remove_from_group("weapon_obstacle")
		_wedge.visible = false
	if instant or _ramp_pivot == null or drop_duration <= 0.0:
		if _ramp_pivot != null:
			_ramp_pivot.rotation_degrees.x = dropped_angle_deg
		_finalize_dropped_collision(true)
	else:
		# Giữ ChasmBlocker & WedgeCol bật và giữ mặt cầu tắt trong lúc đang sập
		# để tránh mặt cầu StaticBody3D ép Foxy xuyên sàn hoặc Foxy lao xuống vực trước khi cầu đáp.
		var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_property(_ramp_pivot, "rotation_degrees:x", dropped_angle_deg, drop_duration)
		tw.tween_callback(_finalize_dropped_collision.bind(false))


func _finalize_dropped_collision(deferred: bool) -> void:
	if not is_inside_tree():
		return
	if _ramp_pivot != null:
		_ramp_pivot.rotation_degrees.x = dropped_angle_deg
	if _chasm_blocker != null:
		if _chasm_blocker.has_method("fade_out"):
			_chasm_blocker.call("fade_out", deferred)
		for c in _chasm_blocker.get_children():
			if c is CollisionShape3D:
				if deferred:
					c.set_deferred("disabled", true)
				else:
					(c as CollisionShape3D).disabled = true
	if _wedge != null:
		for c in _wedge.get_children():
			if c is CollisionShape3D:
				if deferred:
					c.set_deferred("disabled", true)
				else:
					(c as CollisionShape3D).disabled = true
	_set_walk_colliders_disabled(false, deferred)
	if not deferred:
		_ensure_player_above_ramp()


func _ensure_player_above_ramp() -> void:
	var p := _find_player() as CharacterBody3D
	if p == null or not is_instance_valid(p):
		return
	var walk_cols: Array[CollisionShape3D] = []
	var deck := get_node_or_null("RampPivot/RampDeck")
	if deck != null:
		for c in deck.get_children():
			if c is CollisionShape3D:
				walk_cols.append(c as CollisionShape3D)
	var entry_slope := get_node_or_null("HingeBase/EntrySlopeCol") as CollisionShape3D
	if entry_slope != null:
		walk_cols.append(entry_slope)
	var offsets := [
		Vector2.ZERO,
		Vector2(0.5, 0.0),
		Vector2(-0.5, 0.0),
		Vector2(0.0, 0.5),
		Vector2(0.0, -0.5),
	]
	var max_top_y := -INF
	for cs in walk_cols:
		for off: Vector2 in offsets:
			var top_y := _box_top_y_at(cs, p.global_position.x + off.x, p.global_position.z + off.y)
			if top_y > max_top_y:
				max_top_y = top_y
	if max_top_y > -1000.0 and p.global_position.y <= max_top_y + 0.05 and p.global_position.y >= max_top_y - 2.6:
		p.global_position.y = max_top_y + 0.08
		p.velocity.y = maxf(p.velocity.y, 0.0)


func _box_top_y_at(cs: CollisionShape3D, wx: float, wz: float) -> float:
	var box := cs.shape as BoxShape3D
	if box == null:
		return -INF
	var he := box.size * 0.5
	var inv := cs.global_transform.affine_inverse()
	var ro := inv * Vector3(wx, cs.global_position.y + 50.0, wz)
	var rd := inv.basis * Vector3(0.0, -1.0, 0.0)
	var tmin := -INF
	var tmax := INF
	for a in 3:
		var o: float = ro[a]
		var d: float = rd[a]
		var h: float = he[a]
		if absf(d) < 1e-6:
			if o < -h or o > h:
				return -INF
		else:
			var t1 := (-h - o) / d
			var t2 := (h - o) / d
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return -INF
	if tmax < 0.0:
		return -INF
	return (cs.global_transform * (ro + rd * maxf(tmin, 0.0))).y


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
