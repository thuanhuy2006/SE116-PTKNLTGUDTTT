class_name HangingSpider
extends Node3D

## Nhện treo trên cành cây. Có ai (Foxy hoặc Echo) đi vào vùng bên dưới thì rơi xuống sau `delay` giây.
## Rơi trúng Foxy: mất 1 máu. Rơi trúng Echo: Echo biến mất. Sau đó nằm dưới đất `rest_time` giây
## rồi leo lên lại trong `climb_time` giây – lúc này đi qua an toàn. Dùng Echo làm mồi nhử.

@export var drop_height := 5.0
@export var trigger_radius := 1.6
@export var delay := 0.25
@export var rest_time := 1.0
@export var climb_time := 3.0

enum S { WAIT, ARMED, DROP, REST, CLIMB }
var _s := S.WAIT
var _t := 0.0
var _body: Node3D
var _thread: MeshInstance3D


func _ready() -> void:
	_body = get_node("Body")
	_thread = get_node_or_null("Thread")
	_body.position.y = drop_height
	add_to_group("enemy")


func _physics_process(delta: float) -> void:
	_t -= delta
	match _s:
		S.WAIT:
			if _someone_below():
				_s = S.ARMED
				_t = delay
		S.ARMED:
			_body.position.x = sin(Time.get_ticks_msec() * 0.05) * 0.08
			if _t <= 0.0:
				_s = S.DROP
		S.DROP:
			_body.position.y = maxf(_body.position.y - 22.0 * delta, 0.0)
			_hit_below()
			if _body.position.y <= 0.0:
				_s = S.REST
				_t = rest_time
		S.REST:
			if _t <= 0.0:
				_s = S.CLIMB
				_t = climb_time
		S.CLIMB:
			_body.position.y = drop_height * (1.0 - maxf(_t, 0.0) / climb_time)
			if _t <= 0.0:
				_s = S.WAIT
	if _thread:
		var len := drop_height - _body.position.y
		_thread.scale.y = maxf(len, 0.01)
		_thread.position.y = drop_height - len / 2.0


func is_up() -> bool:
	return _s == S.WAIT


func _below(p: Vector3) -> bool:
	var d := p - global_position
	return Vector2(d.x, d.z).length() < trigger_radius and d.y > -1.0 and d.y < drop_height


func _someone_below() -> bool:
	for n in get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("echo"):
		if _below(n.global_position):
			return true
	return false


func _hit_below() -> void:
	var y := global_position.y + _body.position.y
	for e in get_tree().get_nodes_in_group("echo"):
		if _below(e.global_position) and absf(y - (e.global_position.y + 2.0)) < 0.6:
			e.hit()
			_body.position.y = e.global_position.y + 2.0 - global_position.y
			_s = S.REST
			_t = rest_time
			return
	for p in get_tree().get_nodes_in_group("player"):
		var d: Vector3 = p.global_position - global_position
		if Vector2(d.x, d.z).length() < 1.0 and y < p.global_position.y + 2.0 and y > p.global_position.y - 0.5:
			Vis.hurt_player(p, global_position + Vector3(0, _body.position.y, 0) - Vector3(d.x, 0, d.z).normalized() * 0.5)


static func make(n: String, pos: Vector3, height := 5.0) -> HangingSpider:
	var s := HangingSpider.new()
	s.name = n
	s.position = pos
	s.drop_height = height
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = height
	s.add_child(body)
	Vis.node(body, "Abdomen", Vis.sphere(0.45), Vis.mat(Color(0.15, 0.1, 0.2)), Vector3(0, 0.55, 0))
	Vis.node(body, "Eyes", Vis.box(Vector3(0.4, 0.1, 0.1)), Vis.mat(Color(1, 0.3, 0.3), true), Vector3(0, 0.6, 0.42))
	for i in 4:
		for side in [-1, 1]:
			Vis.node(body, "Leg%d_%d" % [i, side + 1], Vis.box(Vector3(0.7, 0.06, 0.06)), Vis.mat(Color(0.1, 0.08, 0.12)),
				Vector3(side * 0.55, 0.4, -0.3 + i * 0.2), Vector3(0, 0, side * 0.5))
	var th := Vis.node(s, "Thread", Vis.cyl(0.02, 0.02, 1.0, 4), Vis.mat(Color(0.9, 0.9, 0.95, 0.7)), Vector3(0, height, 0))
	th.scale.y = 0.01
	# cành cây treo nhện
	Vis.node(s, "Branch", Vis.cyl(0.18, 0.18, 3.0, 6), Vis.mat(Color(0.35, 0.24, 0.15)), Vector3(0, height + 1.2, 0), Vector3(0, 0, PI / 2))
	return s
