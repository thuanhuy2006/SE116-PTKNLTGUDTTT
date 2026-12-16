class_name RollingLogSpawner
extends Node3D

## Khúc gỗ lăn: cứ `interval` giây thả một khúc gỗ lăn theo `direction` (trên mặt phẳng) quãng `distance` m,
## đồng thời hạ độ cao `drop` m (lăn xuống dốc / cầu thang). Trúng Foxy: mất 1 máu.
## Trúng Echo: Echo biến mất nhưng chặn được khúc gỗ đó (gỗ vỡ).

@export var direction := Vector3(0, 0, 1)
@export var distance := 6.0
@export var drop := 4.0
@export var speed := 7.0
@export var interval := 2.5
@export var width := 6.0

var _t := 0.5
var _logs: Array[Node3D] = []
var _log_mesh: Mesh
var _log_mat: Material


func _ready() -> void:
	_log_mesh = Vis.cyl(0.55, 0.55, width - 0.4, 10)
	_log_mat = Vis.mat(Color(0.5, 0.32, 0.17))


func _physics_process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = interval
		_spawn()
	var dir := direction.normalized()
	for l in _logs.duplicate():
		var prog: float = l.get_meta("d") + speed * delta
		l.set_meta("d", prog)
		var k := clampf(prog / distance, 0.0, 1.0)
		l.position = dir * prog + Vector3(0, 0.55 - drop * k, 0)
		l.get_child(0).rotation.x += speed * delta / 0.55
		if prog >= distance + 1.5 or _collide(l):
			_logs.erase(l)
			l.queue_free()


func _spawn() -> void:
	var l := Node3D.new()
	l.set_meta("d", 0.0)
	add_child(l)
	var yaw := atan2(direction.x, direction.z)
	l.rotation.y = yaw
	var mi := MeshInstance3D.new()
	mi.mesh = _log_mesh
	mi.set_surface_override_material(0, _log_mat)
	mi.rotation.z = PI / 2
	var holder := Node3D.new()
	holder.add_child(mi)
	l.add_child(holder)
	_logs.append(l)
	Sfx.play_3d(&"plank_creak_break", global_position, -2.5, 0.08, 0.85)


func _collide(l: Node3D) -> bool:
	var c := l.global_position
	var dir := direction.normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	for e in get_tree().get_nodes_in_group("echo"):
		var d: Vector3 = e.global_position + Vector3(0, 1, 0) - c
		if absf(d.dot(dir)) < 1.0 and absf(d.dot(side)) < width / 2.0 and absf(d.y) < 1.6:
			Sfx.play_3d(&"object_cut", c, -0.5, 0.06, 0.85)
			e.hit()
			return true
	for p in get_tree().get_nodes_in_group("player"):
		var d: Vector3 = p.global_position + Vector3(0, 1, 0) - c
		if absf(d.dot(dir)) < 0.9 and absf(d.dot(side)) < width / 2.0 and absf(d.y) < 1.5:
			Vis.hurt_player(p, p.global_position - dir)
	return false


func log_count() -> int:
	return _logs.size()
