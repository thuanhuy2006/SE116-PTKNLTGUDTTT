@tool
class_name TreasureChest
extends StaticBody3D

## Rương gỗ: chém (bằng vũ khí bất kỳ) thì nắp bật ra, Hổ phách văng ra xung quanh (GDD 3.7: rương thường 10,
## rương khu ẩn 25–30). Mở rồi thì thôi. Gốc node ở tâm mặt đất, mặt rương hướng +Z.

signal opened

@export var amber := 10
## Thêm một bình máu khi mở
@export var heal := false
@export var label_text := ""

var is_open := false
var _lid: Node3D
var _lid_pivot: Node3D


func _ready() -> void:
	if Engine.is_editor_hint():
		_build_visuals()
		return
	add_to_group("tail_hittable")
	add_to_group("chest")
	_build_visuals()
	if _lid == null:
		_lid = get_node_or_null("Visual/Lid")
	if _lid == null and _lid_pivot != null:
		_lid = _lid_pivot


func _build_visuals() -> void:
	if get_node_or_null("LidPivot") != null:
		_lid_pivot = get_node_or_null("LidPivot")
		_lid = _lid_pivot
		return
	if get_node_or_null("Visual") != null:
		_lid = get_node_or_null("Visual/Lid")
		return
	_build()


func _build() -> void:
	if get_node_or_null("LidPivot") != null:
		_lid_pivot = get_node_or_null("LidPivot")
		_lid = _lid_pivot
		return
	if get_node_or_null("Visual") != null:
		_lid = get_node_or_null("Visual/Lid")
		return
	var v := Node3D.new()
	v.name = "Visual"
	add_child(v)
	var big := amber >= 25
	var wood := Vis.mat(Color(0.55, 0.36, 0.2))
	var gold := Vis.mat(Color(0.95, 0.78, 0.3), big)
	var w := 1.6 if big else 1.3
	Vis.node(v, "Box", Vis.box(Vector3(w, 0.75, 0.85)), wood, Vector3(0, 0.375, 0))
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, 0.75, -0.43)
	v.add_child(lid)
	Vis.node(lid, "Top", Vis.box(Vector3(w + 0.05, 0.25, 0.9)), Vis.mat(Color(0.48, 0.3, 0.17)), Vector3(0, 0.12, 0.43))
	Vis.node(lid, "BandTop", Vis.box(Vector3(0.18, 0.27, 0.92)), gold, Vector3(0, 0.12, 0.43))
	Vis.node(v, "Band", Vis.box(Vector3(0.18, 0.77, 0.87)), gold, Vector3(0, 0.375, 0))
	Vis.node(v, "Lock", Vis.box(Vector3(0.22, 0.22, 0.08)), gold, Vector3(0, 0.62, 0.45))
	if get_node_or_null("CollisionShape3D") == null:
		Vis.shape(self, Vis.box_shape(Vector3(w + 0.1, 1.0, 0.9)), Vector3(0, 0.5, 0))


func on_tail_hit(_from: Vector3, _from_echo: bool) -> void:
	open()


func open() -> void:
	if is_open:
		return
	is_open = true
	remove_from_group("tail_hittable")
	if _lid:
		create_tween().set_trans(Tween.TRANS_BACK).tween_property(_lid, "rotation:x", -1.9, 0.35)
	var scene_root := get_tree().current_scene if get_tree().current_scene else get_parent()
	AmberPickup.spawn(scene_root, global_position + Vector3(0, 0.8, 0.6), amber)
	if heal:
		var h := HealthPickup.new()
		h.top_level = true
		h.position = global_position + Vector3(0.9, 0.3, 0.9)
		scene_root.add_child.call_deferred(h)
	get_tree().call_group("hud", "flash_message", "Mở rương: %d Hổ phách rừng!" % amber, 2.0)
	opened.emit()
