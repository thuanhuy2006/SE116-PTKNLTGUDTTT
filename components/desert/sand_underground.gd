class_name SandUnderground
extends Node

## Không khí phố ngầm: Foxy ở phía đông `split_x` (các phòng ngầm đặt lệch ngoài map, cùng scene) → camera dùng môi trường tối
## `cave_env`, nắng dịu xuống. Lên mặt đất thì trả lại. Đổi ngay lúc màn đang tối (SandTravel gọi `refresh`).

@export var sun: NodePath
@export var cave_env: Environment
@export var split_x := 230.0
@export var cave_sun := 0.10
@export var cave_sun_color := Color(0.55, 0.72, 0.85)

var underground := false
var _sun: DirectionalLight3D
var _day_energy := 1.0
var _day_color := Color.WHITE
var _t := 0.0


func _ready() -> void:
	add_to_group("sand_underground")
	_sun = get_node_or_null(sun) as DirectionalLight3D
	if _sun:
		_day_energy = _sun.light_energy
		_day_color = _sun.light_color


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		refresh()


func refresh() -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f == null:
		return
	var now := f.global_position.x > split_x
	if now == underground:
		return
	underground = now
	var cam := f.get_node_or_null("CameraPivot/Camera3D") as Camera3D
	if cam:
		cam.environment = cave_env if now else null
	if _sun:
		_sun.light_energy = cave_sun if now else _day_energy
		_sun.light_color = cave_sun_color if now else _day_color
	for n in get_tree().get_nodes_in_group("surface_only"):
		(n as Node3D).visible = not now
