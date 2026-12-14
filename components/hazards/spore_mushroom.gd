class_name SporeMushroom
extends Node3D

## Nấm bào tử: cứ `interval` giây phun một đám khói độc bán kính `radius` trong `puff_time` giây.
## Foxy trong đám khói: mất 1 máu. Echo đứng đè lên mũ nấm (trong vòng 1,2 m) thì nấm không phun được.

@export var interval := 3.0
@export var puff_time := 1.0
@export var radius := 2.4

var _t := 0.0
var _puff := 0.0
var _cloud: MeshInstance3D


func _ready() -> void:
	_t = interval
	_cloud = get_node_or_null("Cloud")
	if _cloud:
		_cloud.visible = false


func _physics_process(delta: float) -> void:
	if _puff > 0.0:
		_puff -= delta
		if _cloud:
			_cloud.scale = Vector3.ONE * lerpf(1.0, 0.6, 1.0 - _puff / puff_time)
		for p in get_tree().get_nodes_in_group("player"):
			var d: Vector3 = p.global_position - global_position
			if Vector2(d.x, d.z).length() < radius and absf(d.y) < 2.0:
				Vis.hurt_player(p, global_position)
		if _puff <= 0.0 and _cloud:
			_cloud.visible = false
		return
	_t -= delta
	if _t <= 0.0:
		_t = interval
		if not is_covered():
			_puff = puff_time
			Sfx.play_3d(&"enemy_spit", global_position, -2.0, 0.08, 0.80)
			if _cloud:
				_cloud.visible = true


func is_covered() -> bool:
	for e in get_tree().get_nodes_in_group("echo"):
		var d: Vector3 = e.global_position - global_position
		if Vector2(d.x, d.z).length() < 1.2 and d.y > -0.5 and d.y < 1.5:
			return true
	return false


func is_puffing() -> bool:
	return _puff > 0.0


static func make(n: String, pos: Vector3) -> SporeMushroom:
	var m := SporeMushroom.new()
	m.name = n
	m.position = pos
	Vis.node(m, "Stem", Vis.cyl(0.25, 0.3, 0.8), Vis.mat(Color(0.9, 0.88, 0.75)), Vector3(0, 0.4, 0))
	Vis.node(m, "Cap", Vis.sphere(0.8, 0.7), Vis.mat(Color(0.6, 0.75, 0.2)), Vector3(0, 0.85, 0))
	var c := Vis.node(m, "Cloud", Vis.sphere(m.radius, 1.6), Vis.mat(Color(0.7, 0.9, 0.3, 0.35)), Vector3(0, 0.8, 0))
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := StaticBody3D.new()
	body.name = "Body"
	m.add_child(body)
	Vis.shape(body, Vis.cyl_shape(0.35, 0.8), Vector3(0, 0.4, 0))
	return m
