class_name SealCage
extends StaticBody3D

## Lồng dây gỗ quấn kín Ấn (hố lũ ③): chặn thật (trụ va chạm `radius` × `height`) + khóa đồ nhặt `seal` (tắt
## `monitoring`) tới khi nguồn `open_source` (`is_on` – đợt quái đáy hố) bật → dây gỗ héo khô, xoắn rút xuống đất, hết
## va chạm, Ấn nhặt được (nhặt Ấn → `FloodRun` bắt đầu: nước dâng). Hình: `assets/models/swamp/mangrove/root_cage.tscn`.

const CAGE := "res://assets/models/swamp/mangrove/root_cage.tscn"

@export var seal: NodePath
@export var open_source: NodePath
@export var radius := 1.55
@export var height := 3.2
@export var announce := true

var is_open := false
var _vis: Node3D
var _cs: CollisionShape3D
var _mats: Array[StandardMaterial3D] = []


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_cs = CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	_cs.shape = c
	_cs.position.y = height * 0.5
	add_child(_cs)
	var ps := load(CAGE) as PackedScene
	_vis = ps.instantiate() if ps else Node3D.new()
	add_child(_vis)
	for mi in _vis.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if m:
			m = m.duplicate() as StandardMaterial3D
			(mi as MeshInstance3D).material_override = m
			_mats.append(m)
	_lock.call_deferred(true)


func _lock(on: bool) -> void:
	var s := get_node_or_null(seal) as Area3D
	if s and not bool(s.get("taken")):
		s.monitoring = not on


func _physics_process(_delta: float) -> void:
	if is_open or open_source.is_empty():
		return
	var src := get_node_or_null(open_source)
	if src and bool(src.get("is_on")):
		open(announce)


## Dây gỗ héo rút xuống, mở lối tới Ấn (`with_focus`: lia camera + HUD)
func open(with_focus := true) -> void:
	if is_open:
		return
	is_open = true
	_cs.set_deferred("disabled", true)
	_lock(false)
	var s := get_node_or_null(seal) as Node3D
	var taken := s == null or bool(s.get("taken"))
	if with_focus and not taken and is_inside_tree():
		CameraFocus.show(self, global_position + Vector3(0, 1.0, 0), 1.0)
		get_tree().call_group("hud", "flash_message", "Dây gỗ quấn Ấn khô héo rút đi – lấy Ấn!", 2.5)
	if not is_inside_tree():
		_vis.hide()
		return
	var tw := create_tween()
	for m in _mats:
		tw.parallel().tween_property(m, "albedo_color", Color(0.62, 0.55, 0.44), 0.8)
	tw.tween_property(_vis, "rotation:y", 1.2, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_vis, "scale", Vector3(1.25, 0.05, 1.25), 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_vis.hide)
