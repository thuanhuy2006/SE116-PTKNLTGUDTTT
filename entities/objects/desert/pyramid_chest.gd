class_name PyramidChest
extends StaticBody3D

## Rương kho báu trong Kim Tự Tháp:
## Thuộc group `tail_hittable` – khi Foxy quất đuôi (J) vào rương, nắp rương mở ra và phát sáng kho báu.

signal opened

@export var is_open := false

var _lid: Node3D
var _treasure: Node3D


func _ready() -> void:
	add_to_group("tail_hittable")
	_lid = get_node_or_null("LidPivot") as Node3D
	_treasure = get_node_or_null("TreasureGlow") as Node3D
	if SaveManager.is_cleared(self):
		is_open = true
	if is_open:
		_set_open_instant()


func on_tail_hit(_attacker: Variant = null, _from_echo := false) -> void:
	open_chest()


func open_chest() -> void:
	if is_open:
		return
	is_open = true
	SaveManager.mark_cleared(self)
	if _treasure != null:
		_treasure.visible = true
	if _lid != null:
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_lid, "rotation:x", deg_to_rad(-110.0), 0.35)
	opened.emit()


func _set_open_instant() -> void:
	if _lid != null:
		_lid.rotation.x = deg_to_rad(-110.0)
	if _treasure != null:
		_treasure.visible = true
