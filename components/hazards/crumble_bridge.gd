class_name CrumbleBridge
extends StaticBody3D

## Cầu gỗ mục: Foxy đứng lên thì sau `crumble_time` giây cầu sập (rung trước), `respawn_time` giây sau hồi lại.

@export var crumble_time := 0.8
@export var respawn_time := 3.0
@export var size := Vector3(2.0, 0.3, 6.0)

var _t := -1.0
var _down := 0.0
var _vis: Node3D
var _shape: CollisionShape3D


func _ready() -> void:
	_vis = get_node("Visual")
	_shape = get_node("Shape")


func _physics_process(delta: float) -> void:
	if _down > 0.0:
		_down -= delta
		if _down <= 0.0:
			_shape.set_deferred("disabled", false)
			_vis.visible = true
			_vis.position = Vector3.ZERO
		return
	if _t < 0.0:
		if _player_on():
			_t = crumble_time
			Sfx.play_3d(&"plank_creak_break", global_position, -1.5, 0.06, 1.05)
		return
	_t -= delta
	_vis.position.x = sin(Time.get_ticks_msec() * 0.08) * 0.06
	if _t <= 0.0:
		_t = -1.0
		_down = respawn_time
		_shape.set_deferred("disabled", true)
		Sfx.play_3d(&"plank_creak_break", global_position, 0.5, 0.06, 0.80)
		var tw := create_tween()
		tw.tween_property(_vis, "position:y", -3.0, 0.4)
		tw.tween_callback(func(): _vis.visible = false)


func is_up() -> bool:
	return _down <= 0.0


func _player_on() -> bool:
	for p in get_tree().get_nodes_in_group("player"):
		var d: Vector3 = p.global_position - global_position
		if absf(d.x) < size.x / 2.0 + 0.3 and absf(d.z) < size.z / 2.0 + 0.3 and d.y > -0.2 and d.y < 0.6:
			return true
	return false


static func make(n: String, pos: Vector3, sz: Vector3) -> CrumbleBridge:
	var b := CrumbleBridge.new()
	b.name = n
	b.position = pos
	b.size = sz
	var vis := Node3D.new()
	vis.name = "Visual"
	b.add_child(vis)
	var planks := int(sz.z / 0.5) if sz.z >= sz.x else int(sz.x / 0.5)
	for i in planks:
		var along := -((planks - 1) * 0.5) / 2.0 + i * 0.5
		var p := Vector3(0, -sz.y / 2.0, along) if sz.z >= sz.x else Vector3(along, -sz.y / 2.0, 0)
		var s := Vector3(sz.x, sz.y, 0.42) if sz.z >= sz.x else Vector3(0.42, sz.y, sz.z)
		Vis.node(vis, "Plank%d" % i, Vis.box(s), Vis.mat(Color(0.55, 0.38, 0.22) if i % 2 else Color(0.48, 0.33, 0.2)), p)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = Vis.box_shape(sz)
	cs.position.y = -sz.y / 2.0
	b.add_child(cs)
	return b
