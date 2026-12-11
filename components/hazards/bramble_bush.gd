class_name BrambleBush
extends StaticBody3D

## Bụi gai tím: chặn lối, chạm vào mất 1 máu. Foxy quật đuôi thì chặt được (đòn của Echo không chặt được),
## sau `regrow_time` giây mọc lại (chờ Foxy rời chỗ).

@export var regrow_time := 6.0

var _cut := 0.0
var _vis: Node3D
var _shape: CollisionShape3D
var _hurt: Area3D


func _ready() -> void:
	add_to_group("tail_hittable")
	_vis = get_node("Visual")
	_shape = get_node("Shape")
	_hurt = get_node("Hurt")
	_hurt.collision_layer = 0
	_hurt.collision_mask = 0xFFFF


func _physics_process(delta: float) -> void:
	if _cut > 0.0:
		_cut -= delta
		if _cut <= 0.0:
			if _player_near():
				_cut = 0.2
				return
			_shape.set_deferred("disabled", false)
			create_tween().tween_property(_vis, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK)
		return
	for b in _hurt.get_overlapping_bodies():
		if b.is_in_group("player"):
			Vis.hurt_player(b, global_position)


func is_cut() -> bool:
	return _cut > 0.0


func on_tail_hit(_from: Vector3, from_echo: bool) -> void:
	if from_echo or _cut > 0.0:
		return
	if not WeaponGate.check(self, &"Sword", _from):
		return
	_cut = regrow_time
	_shape.set_deferred("disabled", true)
	Sfx.play_3d(&"object_cut", global_position, -0.5, 0.08)
	create_tween().tween_property(_vis, "scale", Vector3(1, 0.1, 1), 0.2)


func _player_near() -> bool:
	for p in get_tree().get_nodes_in_group("player"):
		if Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < 1.4:
			return true
	return false


static func make(n: String, pos: Vector3) -> BrambleBush:
	var b := BrambleBush.new()
	b.name = n
	b.position = pos
	var vis := Node3D.new()
	vis.name = "Visual"
	b.add_child(vis)
	Vis.node(vis, "Bush", Vis.sphere(0.95, 1.5), Vis.mat(Color(0.4, 0.12, 0.38)), Vector3(0, 0.75, 0))
	for i in 8:
		var a := TAU * i / 8.0
		Vis.node(vis, "Thorn%d" % i, Vis.cyl(0.0, 0.12, 0.6, 4), Vis.mat(Color(0.9, 0.35, 0.75)),
			Vector3(cos(a) * 0.9, 0.8 + (i % 2) * 0.4, sin(a) * 0.9), Vector3(0, -a, -PI / 2))
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = Vis.box_shape(Vector3(1.9, 2.4, 1.9))
	cs.position.y = 1.2
	b.add_child(cs)
	var a2 := Area3D.new()
	a2.name = "Hurt"
	b.add_child(a2)
	Vis.shape(a2, Vis.box_shape(Vector3(2.15, 2.0, 2.15)), Vector3(0, 1.0, 0))
	return b


## "Vũ khí là chìa khóa" (12/2026): chỉ Kiếm tác dụng – huy hiệu InteractHighlight hiện icon Kiếm, vũ khí khác nảy lại
func interact_weapon() -> StringName:
	return &"Sword"
