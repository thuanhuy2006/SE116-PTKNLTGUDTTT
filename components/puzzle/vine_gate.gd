@tool
class_name VineGate
extends StaticBody3D

## Cổng rễ: bức tường rễ cây nhiễm (rễ nâu + tinh thể tím) chắn lối. `open()` rút rễ xuống đất, `close()` trồi lên.
## Dùng cho cửa đấu trường (đóng khi vào trận), đường tắt và cổng boss (mở khi thắng trận).
## Gốc node ở tâm mép dưới; cổng chắn theo trục X cục bộ (xoay node để chắn theo hướng khác).

signal opened

@export var width := 6.0
@export var height := 3.5
@export var start_open := false
## Ghi chú hiện trên cổng khi đang đóng (để trống = không hiện)
@export var label_text := ""

var is_open := false
var _visual: Node3D
var _shape: CollisionShape3D
var _label: Label3D


func _ready() -> void:
	add_to_group("vine_gate")
	_build()
	_set_open(start_open, true)


func _build() -> void:
	_shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(width, height + 1.0, 1.0)
	_shape.shape = b
	_shape.position.y = (height + 1.0) / 2.0
	add_child(_shape)
	_visual = Node3D.new()
	add_child(_visual)
	var root_m := StandardMaterial3D.new()
	root_m.albedo_color = Color(0.36, 0.24, 0.2)
	var cry_m := StandardMaterial3D.new()
	cry_m.albedo_color = Color(0.75, 0.3, 1.0)
	cry_m.emission_enabled = true
	cry_m.emission = Color(0.75, 0.3, 1.0)
	cry_m.emission_energy_multiplier = 1.0
	var n := maxi(3, int(width / 0.7))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(width * 100 + height * 7)
	for i in n:
		var x := -width / 2.0 + (i + 0.5) * width / n
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = rng.randf_range(0.08, 0.16)
		c.bottom_radius = rng.randf_range(0.25, 0.38)
		c.height = height * rng.randf_range(0.85, 1.1)
		c.radial_segments = 6
		mi.mesh = c
		mi.material_override = root_m
		mi.position = Vector3(x, c.height / 2.0, rng.randf_range(-0.2, 0.2))
		mi.rotation = Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.2, 0.2))
		_visual.add_child(mi)
		if i % 2 == 0:
			var k := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 0.16
			cm.height = 0.5
			cm.radial_segments = 5
			k.mesh = cm
			k.material_override = cry_m
			k.position = Vector3(x, rng.randf_range(0.8, height * 0.8), 0.35)
			k.rotation = Vector3(1.2, 0, rng.randf_range(-0.6, 0.6))
			_visual.add_child(k)
	# Một vài nhánh ngang
	for j in 2:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.12
		c.bottom_radius = 0.12
		c.height = width
		c.radial_segments = 6
		mi.mesh = c
		mi.material_override = root_m
		mi.rotation.z = PI / 2
		mi.position = Vector3(0, height * (0.35 + j * 0.35), 0.1)
		_visual.add_child(mi)
	if label_text != "":
		_label = Label3D.new()
		_label.text = label_text
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.font_size = 36
		_label.outline_size = 10
		_label.pixel_size = 0.008
		_label.position = Vector3(0, height + 0.6, 0)
		add_child(_label)


## `announce`: lia camera tới cổng cho người chơi thấy (CameraFocus; cổng đã trong khung hình thì không lia)
func open(announce := true) -> void:
	if not is_open:
		Sfx.play_3d(&"lever_gate", global_position, -0.5, 0.05)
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
	var y := -height - 0.3 if o else 0.0
	if instant:
		_visual.position.y = y
		_visual.visible = not o
	else:
		_visual.visible = true
		var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN if o else Tween.EASE_OUT)
		t.tween_property(_visual, "position:y", y, 0.6)
		if o:
			t.tween_callback(func() -> void: _visual.visible = false)
	if o:
		opened.emit()
