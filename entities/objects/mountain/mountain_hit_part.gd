class_name MountainHitPart
extends StaticBody3D

## Collider con thuộc nhóm "tail_hittable" dùng để chuyển tiếp đòn đánh tới node cha (như đá chêm của MountainHingedRamp hoặc chân nứt của MountainTopplePillar).

@export var part_id: StringName = &"default"


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("tail_hittable")
	add_to_group("weapon_obstacle")


func on_tail_hit(from: Vector3, from_echo: bool) -> void:
	var p := get_parent()
	while p != null:
		if p.has_method("on_part_hit"):
			p.call("on_part_hit", part_id, from, from_echo)
			return
		p = p.get_parent()


func on_hammer_wave_hit(from: Vector3, source_kind: StringName) -> void:
	var p := get_parent()
	while p != null:
		if p.has_method("on_part_hammer_wave_hit"):
			p.call("on_part_hammer_wave_hit", part_id, from, source_kind)
			return
		p = p.get_parent()


func can_highlight() -> bool:
	var p := get_parent()
	while p != null:
		if p.has_method("can_highlight_part"):
			return bool(p.call("can_highlight_part", part_id))
		if "is_on" in p:
			return not bool(p.get("is_on"))
		p = p.get_parent()
	return true
