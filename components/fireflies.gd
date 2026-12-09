class_name Fireflies
extends Node3D

## Đom đóm: chỉ hiện ban đêm, bay lượn quanh chỗ đặt. Thuần trang trí.

@export var count := 10
@export var spread := 3.0

var _dots: Array[Node3D] = []
var _seed := []


func _ready() -> void:
	var m := Vis.mat(Color(1.0, 1.0, 0.5), true)
	var mesh := Vis.sphere(0.07)
	for i in count:
		var d := MeshInstance3D.new()
		d.mesh = mesh
		d.set_surface_override_material(0, m)
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(d)
		_dots.append(d)
		_seed.append(Vector3(randf() * TAU, randf() * TAU, randf_range(0.5, 1.5)))
	visible = DayNight.is_night
	DayNight.time_changed.connect(func(n: bool): visible = n)


func _process(_delta: float) -> void:
	if not visible:
		return
	var t := Time.get_ticks_msec() * 0.001
	for i in _dots.size():
		var s: Vector3 = _seed[i]
		_dots[i].position = Vector3(sin(t * 0.7 * s.z + s.x) * spread, 1.2 + sin(t * 1.3 + s.y) * 0.8, cos(t * 0.5 * s.z + s.y) * spread)
