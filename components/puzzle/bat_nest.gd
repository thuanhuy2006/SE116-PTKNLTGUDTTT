class_name BatNest
extends Node3D

## Tổ dơi nhiễm: mỗi khi Echo bước lên viên đá `trigger` thì thả một đợt dơi bay dọc hẻm vực về phía Echo.
## Đợt trước còn dơi thì không thả đợt mới. Không còn Echo thì dừng thả.
## Dơi bay ở độ cao của tổ (y), làn bay = tọa độ z của tổ ± `lane_jitter`.

@export var trigger: NodePath
@export var bat_scene: PackedScene = preload("res://entities/enemies/echo_bat.tscn")
@export var wave_size := 3
@export var interval := 2.0
@export var first_delay := 0.6
@export var bat_speed := 5.0
@export var lane_jitter := 0.4

var _queue := 0
var _cd := 0.0
var _bats: Array[Node] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 3
	var t := get_node_or_null(trigger)
	if t and t.has_signal("toggled"):
		t.toggled.connect(_on_trigger)


func _on_trigger(on: bool) -> void:
	_bats = _bats.filter(func(b): return is_instance_valid(b))
	if on and _queue == 0 and _bats.is_empty():
		_queue = wave_size
		_cd = first_delay


func _physics_process(delta: float) -> void:
	if _queue <= 0:
		return
	if get_tree().get_nodes_in_group("echo").is_empty():
		_queue = 0
		return
	_cd -= delta
	if _cd > 0.0:
		return
	_cd = interval
	_queue -= 1
	var b: Node3D = bat_scene.instantiate()
	b.set("speed", bat_speed)
	b.set("cruise_height", global_position.y)
	var lane := global_position.z + _rng.randf_range(-lane_jitter, lane_jitter)
	b.set("lane_z", lane)
	get_parent().add_child(b)
	b.global_position = Vector3(global_position.x, global_position.y, lane)
	_bats.append(b)
