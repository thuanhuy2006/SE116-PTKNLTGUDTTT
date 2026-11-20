@tool
class_name AmbushPile
extends Node3D

## Đống lá nhỏ phục kích (khu ẩn H1): nằm yên như đồ trang trí; khi đấu trường `arena` (ArenaEncounter) ra đợt
## `wave` thì đống lá bung tung (lá bay lên) đúng lúc con quái nấp trong đó xuất hiện. Không có va chạm.
## Hình = model đống lá (assets/models/jungle/leaf_pile/leaf_pile.tscn) thu nhỏ `pile_scale`.

const MODEL := "res://assets/models/jungle/leaf_pile/leaf_pile.tscn"

@export var arena: NodePath
## Chỉ số đợt (0 = Wave1) làm đống lá này bung
@export var wave := 0
@export var pile_scale := 0.3

var _model: Node3D
var _burst := false


func _ready() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var ps := load(MODEL) as PackedScene
	if ps:
		_model = ps.instantiate()
		_model.scale = Vector3.ONE * pile_scale
		add_child(_model)
	if Engine.is_editor_hint():
		return
	var a := get_node_or_null(arena)
	if a and a.has_signal("wave_started"):
		a.connect("wave_started", _on_wave)


func _on_wave(index: int) -> void:
	if index != wave or _burst:
		return
	_burst = true
	var box := Vector3(5.0, 3.1, 3.6) * pile_scale
	WeaponObstacle.spawn_leaf_burst(self, box, Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(), 70)
	if _model:
		var t := create_tween()
		t.tween_property(_model, "scale", Vector3(pile_scale * 1.2, 0.01, pile_scale * 1.2), 0.35).set_trans(Tween.TRANS_SINE)
		t.tween_callback(func() -> void: _model.visible = false)
