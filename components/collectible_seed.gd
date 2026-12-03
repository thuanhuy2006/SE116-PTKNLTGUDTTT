class_name CollectibleSeed
extends Area3D

## Hạt mầm sưu tầm. Foxy chạm vào thì nhặt được, HUD đếm số hạt.

signal collected


var _taken := false


## Hạt mầm đã bỏ khỏi game (12/2026): hạt đặt sẵn trong các màn cũ (Sa mạc, Núi…) tự đổi thành gói nguyên liệu của
## map (`AmberPickup` đặt sẵn – Sa mạc ra Ngọc sa thạch) cùng tên / chỗ → giữ phần thưởng của đấu trường, câu đố,
## khu bí mật; đã nhặt (cờ đã dọn trong save cùng đường dẫn node) thì không hiện lại. `as_material` false = hạt cũ.
@export var as_material := true
@export var material_amount := 8


func _ready() -> void:
	if as_material:
		_swap_to_material.call_deferred()
		return
	add_to_group("seed")
	collision_layer = 0
	collision_mask = 0xFFFF
	if SaveManager.is_cleared(self):
		_taken = true
		visible = false
		set_deferred("monitoring", false)
		return
	body_entered.connect(_on_body)


func _swap_to_material() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var nm := name
	var xf := transform
	name = "%s_seed_old" % nm
	var a := AmberPickup.new()
	a.amount = material_amount
	a.name = nm
	a.transform = xf
	parent.add_child(a)
	queue_free()


func _process(delta: float) -> void:
	if as_material:
		return
	var v := get_node_or_null("Visual")
	if v:
		v.rotation.y += delta * 2.0
		v.position.y = 0.9 + sin(Time.get_ticks_msec() * 0.003) * 0.15


func _on_body(b: Node3D) -> void:
	if _taken or not b.is_in_group("player"):
		return
	_taken = true
	SaveManager.mark_cleared(self)
	collected.emit()
	var n := get_tree().get_nodes_in_group("seed")
	var got := 0
	for sd in n:
		if sd._taken:
			got += 1
	get_tree().call_group("hud", "flash_message", "Hạt mầm %d / %d" % [got, n.size()], 1.6)
	var t := create_tween()
	t.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.3)
	t.tween_callback(func(): visible = false)
	set_deferred("monitoring", false)


static func make(n: String, pos: Vector3) -> CollectibleSeed:
	var s := CollectibleSeed.new()
	s.name = n
	s.position = pos
	var vis := Node3D.new()
	vis.name = "Visual"
	vis.position.y = 0.9
	s.add_child(vis)
	Vis.node(vis, "Seed", Vis.sphere(0.3, 0.45), Vis.mat(Color(0.4, 1.0, 0.6), true), Vector3.ZERO)
	Vis.node(vis, "Leaf", Vis.box(Vector3(0.35, 0.05, 0.18)), Vis.mat(Color(0.3, 0.9, 0.3), true), Vector3(0.15, 0.25, 0), Vector3(0, 0, 0.5))
	Vis.shape(s, Vis.sphere_shape(0.8), Vector3(0, 0.9, 0))
	return s
