class_name MountainCrackedBoulder
extends StaticBody3D

## Tảng đá nứt chặn lối / hang ẩn – chỉ đập vỡ được bằng BÚA (&"Hammer").
## Khi vỡ: tắt va chạm, ẩn khối đá chính, bung vài mảnh đá văng nhẹ, đặt is_on = true để nối với MountainRuneGate.

signal shattered

@export var required_weapon: StringName = &"Hammer"
@export var hint_text: String = "Đá nứt dày – cần Búa để đập vỡ!"

var is_on: bool = false
var _hint_cd: float = 0.0
var _visual: Node3D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("tail_hittable")
	add_to_group("weapon_obstacle")
	_visual = get_node_or_null("Visual") as Node3D
	if _visual == null:
		for c in get_children():
			if c is MeshInstance3D:
				_visual = c
				break
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("is_cleared") and bool(sm.call("is_cleared", self)):
		_apply_shattered(true)


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta


func can_highlight() -> bool:
	return not is_on


func on_tail_hit(from: Vector3, _from_echo: bool) -> void:
	if is_on:
		return
	var p := _find_player()
	if p == null or p.get("current_weapon") != required_weapon:
		_shake_wrong()
		return
	_shatter(from)


func _shatter(from: Vector3) -> void:
	_apply_shattered(false)
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("mark_cleared"):
		sm.call("mark_cleared", self)
	_spawn_debris(from)
	shattered.emit()


func _apply_shattered(instant: bool) -> void:
	is_on = true
	remove_from_group("tail_hittable")
	remove_from_group("weapon_obstacle")
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	if _visual != null:
		if instant:
			_visual.visible = false
		else:
			var tw := create_tween()
			tw.tween_property(_visual, "scale", Vector3.ONE * 1.12, 0.06)
			tw.tween_property(_visual, "scale", Vector3.ONE * 0.05, 0.14)
			tw.tween_callback(func(): _visual.visible = false)


func _spawn_debris(from: Vector3) -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var away := (global_position - from)
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.FORWARD
	else:
		away = away.normalized()
	for i in 6:
		var shard := MeshInstance3D.new()
		var box := BoxMesh.new()
		var sz := randf_range(0.28, 0.52)
		box.size = Vector3(sz, sz * 0.75, sz * 0.9)
		shard.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.42, 0.45, 0.52)
		mat.roughness = 0.88
		shard.material_override = mat
		parent_node.add_child(shard)
		var ang := float(i) * TAU / 6.0 + randf_range(-0.3, 0.3)
		var start_pos := global_position + Vector3(cos(ang) * 0.4, randf_range(0.4, 1.3), sin(ang) * 0.4)
		shard.global_position = start_pos
		var dir := (away * 1.4 + Vector3(cos(ang), 0.0, sin(ang))).normalized()
		var end_pos := start_pos + dir * randf_range(1.6, 3.0)
		end_pos.y = global_position.y + 0.12
		var tw := shard.create_tween()
		tw.tween_property(shard, "global_position:x", end_pos.x, 0.45)
		tw.parallel().tween_property(shard, "global_position:z", end_pos.z, 0.45)
		tw.parallel().tween_property(shard, "global_position:y", end_pos.y, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(shard, "rotation", Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4)), 0.45)
		tw.tween_property(shard, "scale", Vector3.ZERO, 0.25)
		tw.tween_callback(shard.queue_free)


func _shake_wrong() -> void:
	if _visual != null:
		var tw := create_tween()
		tw.tween_property(_visual, "position:x", 0.08, 0.04)
		tw.tween_property(_visual, "position:x", -0.08, 0.04)
		tw.tween_property(_visual, "position:x", 0.0, 0.04)
	if _hint_cd <= 0.0:
		_hint_cd = 2.2
		get_tree().call_group("hud", "flash_message", hint_text, 2.0)


func _find_player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if not ps.is_empty() else null
