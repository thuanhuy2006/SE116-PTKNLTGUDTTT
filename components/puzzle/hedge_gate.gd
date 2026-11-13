class_name HedgeGate
extends StaticBody3D

## Cổng tường bụi (dùng model bushwall qua HedgeWall): đóng thì chắn lối, `open()` thì tường bụi chìm xuống đất
## (hết va chạm), `close()` thì trồi lên lại. Cùng giao diện với VineGate nên ArenaEncounter dùng được
## (lock_gates / reward_gates). Gốc node ở tâm mặt đất; tường chạy theo trục X cục bộ.

signal opened

@export var width := 6.0
@export var height := 3.0
@export var depth := 1.8
@export var start_open := false
@export var label_text := ""

var is_open := false
var _hedge: Node3D
var _shape: CollisionShape3D
var _label: Label3D
var _tween: Tween


func _ready() -> void:
	add_to_group("gate")
	_hedge = HedgeWall.new()
	_hedge.name = "Hedge"
	_hedge.collision_layer = 0
	_hedge.collision_mask = 0
	add_child(_hedge)
	_hedge.length = width + 0.4
	_hedge.height = height
	_hedge.depth = depth
	_shape = CollisionShape3D.new()
	_shape.name = "Shape"
	var b := BoxShape3D.new()
	b.size = Vector3(width, height + 3.0, maxf(depth * 0.7, 0.8))
	_shape.shape = b
	_shape.position.y = (height + 3.0) / 2.0
	add_child(_shape)
	if label_text != "":
		_label = Label3D.new()
		_label.text = label_text
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.font_size = 36
		_label.outline_size = 10
		_label.pixel_size = 0.008
		_label.position = Vector3(0, height + 0.8, 0)
		add_child(_label)
	_set_open(start_open, true)


## `announce`: lia camera tới cổng cho người chơi thấy (CameraFocus; cổng đã trong khung hình thì không lia)
func open(announce := true) -> void:
	if announce and not is_open:
		CameraFocus.show(self, global_position)
	_set_open(true, false)


func close() -> void:
	_set_open(false, false)


func _set_open(o: bool, instant: bool) -> void:
	if o == is_open and not instant:
		return
	is_open = o
	_shape.set_deferred("disabled", o)
	if _label:
		_label.visible = not o
	var y := -(height + 1.2) if o else 0.0
	if _tween:
		_tween.kill()
	if instant:
		_hedge.position.y = y
	else:
		_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		_tween.tween_property(_hedge, "position:y", y, 0.7)
	if o and not instant:
		opened.emit()
