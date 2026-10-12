extends Node

@export var cycle_duration: float = 2.0
@export var sun: DirectionalLight3D
@export_range(0.0, 1.0, 0.001) var current_time: float = 0.5
@export var sun_yaw_degrees: float = 30.0
@export var max_sun_energy: float = 1.0
@export var max_sun_elevation: float = 35

const DAY := 0.5
const NIGHT := 0.0

var _sun_color: Gradient
var _sun_energy: Curve
var _tween: Tween


func _ready() -> void:
	_build_defaults()
	current_time = NIGHT if DayNight.is_night else DAY
	# Vật thể đổi trạng thái ở giữa quá trình, đúng lúc mặt trời qua đường chân trời
	DayNight.warning_time = cycle_duration * 0.5
	# Khóa nút cho tới khi chuyển xong
	DayNight.cooldown = cycle_duration * 0.5
	DayNight.time_changing.connect(_on_time_changing)
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if InputMap.has_action("time_switch") and event.is_action_pressed("time_switch"):
		DayNight.toggle()


# Khi DayNight bắt đầu đổi giờ
func _on_time_changing(to_night: bool) -> void:
	var end := NIGHT if to_night else DAY
	while end <= current_time:   # luôn đi tới trước, không quay ngược
		end += 1.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_time, current_time, end, cycle_duration)
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _set_time(t: float) -> void:
	current_time = fposmod(t, 1.0)
	_apply()


func _apply() -> void:
	if _sun_energy == null:
		_build_defaults()
	if not sun:
		return
	var a := current_time * TAU - PI / 2.0          
	var elevation := max_sun_elevation * sin(a)      
	var yaw := sun_yaw_degrees - cos(a) * 60.0       
	sun.rotation = Vector3(deg_to_rad(-elevation), deg_to_rad(yaw), 0.0)
	sun.light_color = _sun_color.sample(current_time)
	sun.light_energy = _sun_energy.sample(current_time) * max_sun_energy
	sun.visible = sun.light_energy > 0.01


func sun_angle() -> float:
	return current_time * 360.0 - 90.0


func _build_defaults() -> void:
	var night_sun := Color(0.25, 0.3, 0.55)
	var dawn_sun := Color(1.0, 0.55, 0.35)
	var day_sun := Color(1.0, 0.97, 0.9)
	_sun_color = _grad([
		[0.00, night_sun], [0.24, dawn_sun], [0.32, day_sun],
		[0.68, day_sun], [0.76, dawn_sun], [1.00, night_sun]])
	_sun_energy = Curve.new()
	for p in [Vector2(0, 0), Vector2(0.23, 0), Vector2(0.33, 1),
			Vector2(0.67, 1), Vector2(0.77, 0), Vector2(1, 0)]:
		_sun_energy.add_point(p)


func _grad(points: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(points.map(func(p): return p[0]))
	g.colors = PackedColorArray(points.map(func(p): return p[1]))
	return g
