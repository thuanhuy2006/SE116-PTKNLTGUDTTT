class_name WeaponPushBoulder
extends PushBoulder

## Đá tròn chỉ đẩy được bằng một vũ khí (câu đố khu ẩn): Quạt thổi lăn xa `push_cells` ô, Búa đập (sóng chấn) lăn xa…
## Lăn tới khi gặp vật chắn / hết nền. Vẫn thuộc group "switch_weight" nên đè được công tắc.

@export var weapon: StringName = &"Fan"
@export var push_cells := 3

var _hint_cd := 0.0


func _process(delta: float) -> void:
	if _hint_cd > 0.0:
		_hint_cd -= delta


func on_tail_hit(from: Vector3, _from_echo: bool) -> void:
	if _moving:
		return
	var ps := get_tree().get_nodes_in_group("player")
	var p: Node3D = ps[0] if ps.size() > 0 else null
	if p == null or p.get("current_weapon") != weapon:
		var t0 := create_tween()
		t0.tween_property(self, "position:y", position.y + 0.08, 0.05)
		t0.tween_property(self, "position:y", position.y, 0.08)
		if _hint_cd <= 0.0:
			_hint_cd = 2.5
			var names := {&"Fan": "Quạt", &"Hammer": "Búa", &"Gun": "Súng"}
			get_tree().call_group("hud", "flash_message", "Tảng đá quá nặng – cần %s để đẩy." % names.get(weapon, str(weapon)), 2.0)
		return
	var d := global_position - from
	d.y = 0.0
	var dir := Vector3(signf(d.x), 0, 0) if absf(d.x) > absf(d.z) else Vector3(0, 0, signf(d.z))
	if dir == Vector3.ZERO:
		return
	var target := global_position
	var n := 0
	for i in push_cells:
		if not _free(target + dir * step):
			break
		target += dir * step
		n += 1
	if n == 0:
		return
	_moving = true
	var t := create_tween()
	t.tween_property(self, "global_position", target, 0.22 * n).set_trans(Tween.TRANS_QUAD)
	var vis := get_node("Visual") as Node3D
	t.parallel().tween_property(vis, "rotation", vis.rotation + Vector3(dir.z, 0, -dir.x) * PI * n, 0.22 * n)
	t.tween_callback(func(): _moving = false)


static func make_boulder(n: String, pos: Vector3, weapon_name: StringName, cells: int, band: Color) -> WeaponPushBoulder:
	var b := WeaponPushBoulder.new()
	b.name = n
	b.position = pos
	b.weapon = weapon_name
	b.push_cells = cells
	var vis := Node3D.new()
	vis.name = "Visual"
	vis.position.y = 0.9
	b.add_child(vis)
	Vis.node(vis, "Rock", Vis.sphere(0.9), Vis.mat(Color(0.6, 0.58, 0.55)), Vector3.ZERO)
	Vis.node(vis, "Band", Vis.cyl(0.92, 0.92, 0.2, 10), Vis.mat(band, true), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	Vis.node(vis, "Band2", Vis.cyl(0.92, 0.92, 0.2, 10), Vis.mat(band, true), Vector3.ZERO, Vector3(0, 0, PI / 2))
	Vis.shape(b, Vis.sphere_shape(0.9), Vector3(0, 0.9, 0))
	return b
