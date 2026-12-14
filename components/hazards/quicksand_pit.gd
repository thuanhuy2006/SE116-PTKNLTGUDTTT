class_name QuicksandPit
extends Node3D

## Hố Cát Lún Xoáy (`QuicksandPit`):
## - Khi người chơi bước vào vùng cát lún: giảm tốc độ di chuyển ngang và kéo lún dần xuống.
## - Người chơi có thể thoát bằng cách Nhảy liên tục (Space) hoặc Lướt (Shift).
## - Nếu đứng yên để lún quá `max_sink_time` giây sẽ nhận sát thương và bị hất tung lên bờ.

@export var slow_factor: float = 0.52
@export var pull_strength: float = 2.4
@export var max_sink_time: float = 2.0
@export var damage: int = 5

var _area: Area3D
var _visual: Node3D
var _sink_timers: Dictionary = {}


func _ready() -> void:
	_area = get_node_or_null("SinkArea") as Area3D
	if _area != null:
		_area.collision_mask |= 4
	_visual = get_node_or_null("Visual") as Node3D


func _process(delta: float) -> void:
	if _visual != null:
		_visual.rotate_y(-delta * 0.65)


func _physics_process(delta: float) -> void:
	if _area == null:
		return
	var active_ids: Array[int] = []
	for b: Node3D in _area.get_overlapping_bodies():
		if b.is_in_group("enemy") and b.has_method("respawn_to_home"):
			if b.has_method("can_hazard_respawn") and not bool(b.call("can_hazard_respawn")):
				continue
			var eid := b.get_instance_id()
			active_ids.append(eid)
			var et: float = float(_sink_timers.get(eid, 0.0)) + delta
			_sink_timers[eid] = et
			if et >= 1.2:
				_sink_timers.erase(eid)
				b.call("respawn_to_home", &"quicksand")
			continue
		if not (b.is_in_group("player") or b.name == "Player"):
			continue
		var id := b.get_instance_id()
		active_ids.append(id)
		var t: float = float(_sink_timers.get(id, 0.0))
		if b is CharacterBody3D:
			var cb := b as CharacterBody3D
			var to_center := global_position - cb.global_position
			to_center.y = 0.0
			if to_center.length() > 0.2:
				cb.velocity.x += to_center.normalized().x * pull_strength * delta
				cb.velocity.z += to_center.normalized().z * pull_strength * delta
			cb.velocity.x *= slow_factor
			cb.velocity.z *= slow_factor
			if cb.velocity.y > 1.5:
				t = maxf(t - delta * 1.8, 0.0)
			else:
				t += delta
				cb.velocity.y = minf(cb.velocity.y, -0.6)
		_sink_timers[id] = t
		if t >= max_sink_time:
			_sink_timers[id] = 0.0
			Sfx.play_3d(&"water_splash", b.global_position, -0.5, 0.06, 0.78)
			var h := b.get_node_or_null("Health")
			if h and h.has_method("damage"):
				h.damage(damage, global_position)
			if b is CharacterBody3D:
				(b as CharacterBody3D).velocity.y = 9.5

	for k in _sink_timers.keys():
		if not active_ids.has(k):
			_sink_timers.erase(k)
