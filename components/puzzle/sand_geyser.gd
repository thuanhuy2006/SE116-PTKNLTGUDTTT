class_name ThermalSandGeyser
extends Node3D

## Mạch Phun Cát / Cột Gió Nhiệt (`ThermalSandGeyser`):
## Phun luồng gió cát theo chu kỳ (hoặc liên tục nếu `always_on = true`) đẩy Foxy bay vọt lên cao,
## dùng để vượt các vách đá cao 6m – 10m ở Cồn Cát, Sông Bắc và Đỉnh Vọng Cảnh.

@export var always_on: bool = false
@export var active_duration: float = 3.2
@export var rest_duration: float = 1.4
@export var phase_offset: float = 0.0
@export var updraft_speed: float = 13.5
@export var lift_height: float = 8.5
@export var source: NodePath
@export var unlock_sources: Array[NodePath] = []
@export var require_all := true

var is_erupting: bool = true
var _timer: float = 0.0
var _plume: Node3D
var _area: Area3D


func _ready() -> void:
	_timer = phase_offset
	_plume = get_node_or_null("Plume") as Node3D
	_area = get_node_or_null("UpdraftArea") as Area3D
	if not unlock_sources.is_empty() or not source.is_empty():
		is_erupting = false
		if _plume != null:
			_plume.scale.y = 0.12


func _physics_process(delta: float) -> void:
	_timer += delta
	if not unlock_sources.is_empty():
		var states: Array[bool] = []
		for p in unlock_sources:
			var n := get_node_or_null(p)
			states.append(n != null and n.get("is_on") == true)
		is_erupting = states.all(func(s): return s) if require_all else states.any(func(s): return s)
	elif not source.is_empty():
		var src_node := get_node_or_null(source)
		is_erupting = src_node != null and bool(src_node.get("is_on"))
	elif always_on:
		is_erupting = true
	else:
		var cycle := active_duration + rest_duration
		var t := fposmod(_timer, cycle)
		is_erupting = t < active_duration

	if _plume != null:
		var target_scale_y := (lift_height / 5.5) if is_erupting else 0.12
		_plume.scale.y = lerpf(_plume.scale.y, target_scale_y, delta * 9.0)
		_plume.rotate_y(delta * 4.2)

	if is_erupting and _area != null:
		for b: Node3D in _area.get_overlapping_bodies():
			if b is CharacterBody3D and (b.is_in_group("player") or b.name == "Player"):
				var cb := b as CharacterBody3D
				var dy := cb.global_position.y - global_position.y
				if dy >= -0.8 and dy <= lift_height:
					cb.velocity.y = move_toward(cb.velocity.y, updraft_speed, 45.0 * delta)
