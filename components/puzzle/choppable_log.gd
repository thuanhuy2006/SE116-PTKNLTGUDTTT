@tool
class_name ChoppableLog
extends StaticBody3D

## Khúc gỗ mục (GDD 5.4 – "chém khúc gỗ tìm đồ"): chém `hits_required` nhát thì vỡ, rơi ra bình máu
## (`drop_heal`) và mảnh gỗ. Gốc node ở tâm mặt đất, khúc gỗ nằm theo trục X cục bộ.

signal broken

@export var length := 2.2
@export var radius := 0.45
@export var hits_required := 3
@export var drop_heal := true

var _hits := 0
var _done := false
var _visual: Node3D
var _shape: CollisionShape3D


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	if SaveManager.is_cleared(self):
		_done = true
		_shape.set_deferred("disabled", true)
		_visual.visible = false
		broken.emit.call_deferred()
		return
	add_to_group("tail_hittable")


func _build() -> void:
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(length, radius * 2.0, radius * 2.0)
	_shape.shape = b
	_shape.position.y = radius
	add_child(_shape)
	_visual = Node3D.new()
	add_child(_visual)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.4, 0.28, 0.18)
	var ring := StandardMaterial3D.new()
	ring.albedo_color = Color(0.78, 0.62, 0.4)
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color(0.32, 0.55, 0.25)
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius * 1.05
	c.height = length
	c.radial_segments = 8
	mi.mesh = c
	mi.material_override = bark
	mi.rotation.z = PI / 2
	mi.position.y = radius
	_visual.add_child(mi)
	for s in [-1, 1]:
		var cap := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = radius * 0.9
		cc.bottom_radius = radius * 0.9
		cc.height = 0.03
		cc.radial_segments = 8
		cap.mesh = cc
		cap.material_override = ring
		cap.rotation.z = PI / 2
		cap.position = Vector3(s * (length / 2.0 + 0.01), radius, 0)
		_visual.add_child(cap)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length * 0.6, 0.08, radius * 1.2)
	m.mesh = bm
	m.material_override = moss
	m.position = Vector3(-length * 0.1, radius * 2.0, 0)
	_visual.add_child(m)


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	if _done:
		return
	if not WeaponGate.check(self, &"Sword", _from):
		return
	_hits += 1
	Sfx.play_3d(&"object_cut", global_position, -1.0, 0.08)
	var t := create_tween()
	t.tween_property(_visual, "position:x", 0.08, 0.04)
	t.tween_property(_visual, "position:x", -0.08, 0.04)
	t.tween_property(_visual, "position:x", 0.0, 0.04)
	if _hits < hits_required:
		return
	_done = true
	SaveManager.mark_cleared(self)
	_shape.set_deferred("disabled", true)
	remove_from_group("tail_hittable")
	var tw := create_tween().set_parallel()
	tw.tween_property(_visual, "scale", Vector3(1.2, 0.05, 1.2), 0.25)
	tw.chain().tween_callback(func() -> void: _visual.visible = false)
	_chips()
	if drop_heal:
		var p := Area3D.new()
		p.set_script(load("res://components/pickups/health_pickup.gd"))
		p.top_level = true
		p.position = global_position + Vector3.UP * 0.3
		get_parent().add_child.call_deferred(p)
	broken.emit()


func _chips() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.7, 0.55, 0.35)
	for i in 8:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.25, 0.08, 0.12)
		mi.mesh = bm
		mi.material_override = m
		get_parent().add_child(mi)
		var o := global_position + Vector3(randf_range(-length / 2.0, length / 2.0), radius, 0)
		mi.global_position = o
		var d := Vector3(randf_range(-1, 1), randf_range(0.5, 1.5), randf_range(-1, 1)).normalized()
		var t := mi.create_tween().set_parallel()
		t.tween_property(mi, "global_position", o + d * 1.2 + Vector3.DOWN * 0.3, 0.45)
		t.tween_property(mi, "rotation", Vector3(randf() * 6, randf() * 6, 0), 0.45)
		t.chain().tween_property(mi, "scale", Vector3.ZERO, 0.3).set_delay(0.6)
		t.chain().tween_callback(mi.queue_free)


## "Vũ khí là chìa khóa" (12/2026): chỉ Kiếm tác dụng – huy hiệu InteractHighlight hiện icon Kiếm, vũ khí khác nảy lại
func interact_weapon() -> StringName:
	return &"Sword"
