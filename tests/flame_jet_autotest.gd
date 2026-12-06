extends SceneTree

## Kiểm tra lửa phụt hình quạt của WindFlameBrazier (jet_mode).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/flame_jet_autotest.gd

const BRAZIER_SCENE := "res://entities/objects/desert/wind_flame_brazier.tscn"
const FAKE_PLAYER := "res://tests/flame_jet_fake_player.gd"
const HUD_SRC := "extends Node\nvar lines := 0\nfunc _ready() -> void:\n\tadd_to_group(\"hud\")\nfunc flash_message(_t = \"\", _d = 0.0) -> void:\n\tlines += 1\n"
const WAVE_SRC := "extends Node3D\nvar cast_forward := Vector3(1, 0, 0)\nfunc _ready() -> void:\n\tadd_to_group(\"fan_wind_wave\")\n"
const TORNADO_SRC := "extends Node3D\nvar cast_forward := Vector3(1, 0, 0)\nvar pull_radius := 6.5\nfunc _ready() -> void:\n\tadd_to_group(\"fan_tornado\")\n"

var passes := 0
var failures: Array[String] = []


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", label)
	else:
		failures.append(label)
		print("  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _t_jet_cone()
	await _t_jet_blocked()
	await _t_jet_wave_dir()
	await _t_jet_wave_pos()
	await _t_jet_tornado_dir()
	await _t_jet_rotated_parent()
	await _t_jet_fade_timing()
	await _t_jet_miss()
	await _t_jet_unlit()
	await _t_jet_through_lit()
	await _t_legacy()
	await _t_jet_cooldown()
	print("=== %d PASS / %d FAIL ===" % [passes, failures.size()])
	for f in failures:
		print("  FAILED: ", f)
	quit(1 if not failures.is_empty() else 0)


func _world(facing := Vector3(0, 0, -1)) -> Dictionary:
	var holder := Node3D.new()
	root.add_child(holder)
	var player := (load(FAKE_PLAYER) as GDScript).new() as CharacterBody3D
	player.set("facing", facing)
	player.position = Vector3(0, 0, 20)
	holder.add_child(player)
	var hud := Node.new()
	var sc := GDScript.new()
	sc.source_code = HUD_SRC
	sc.reload()
	hud.set_script(sc)
	holder.add_child(hud)
	return {"holder": holder, "player": player, "hud": hud}


func _brazier(w: Dictionary, pos: Vector3, lit := false, jet := true) -> Node3D:
	var b := (load(BRAZIER_SCENE) as PackedScene).instantiate() as Node3D
	b.set("persist", false)
	b.set("start_lit", lit)
	b.set("jet_mode", jet)
	b.position = pos
	(w.holder as Node).add_child(b)
	return b


func _jets(w: Dictionary) -> int:
	var n := 0
	for c in (w.holder as Node).get_children():
		if String(c.name).begins_with("FlameJet"):
			n += 1
	return n


func _t_jet_cone() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, true)
	var a := _brazier(w, Vector3(0, 0, -4))
	var b := _brazier(w, Vector3(3.5, 0, -3.5))
	var c := _brazier(w, Vector3(0, 0, -7))
	await frames(3)
	s.call("on_tail_hit", w.player)
	await frames(36)
	check(bool(a.get("is_on")), "jet_cone: A trong nón bén")
	check(not bool(b.get("is_on")), "jet_cone: B lệch 45 độ không bén")
	check(not bool(c.get("is_on")), "jet_cone: C quá 6 m không bén")
	(w.holder as Node).queue_free()
	await frames(2)


func _t_jet_blocked() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, true)
	var a := _brazier(w, Vector3(0, 0, -4))
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 3, 1)
	cs.shape = box
	wall.add_child(cs)
	wall.position = Vector3(0, 1.5, -2)
	(w.holder as Node).add_child(wall)
	await frames(3)
	s.call("on_tail_hit", w.player)
	await frames(36)
	check(not bool(a.get("is_on")), "jet_blocked: A sau vật cản không bén")
	var reach: PackedFloat32Array = s.get("last_jet_reach")
	check(reach.size() == 13 and reach[6] < 2.6, "jet_blocked: tia giữa dừng ở vật cản (%s)" % (str(reach[6]) if reach.size() == 13 else "?"))
	(w.holder as Node).queue_free()
	await frames(2)


## Tạo node giả lập sóng gió / lốc Quạt (group `fan_wind_wave` / `fan_tornado`, cast_forward (1, 0, 0)).
func _wind_node(w: Dictionary, src: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	var sc := GDScript.new()
	sc.source_code = src
	sc.reload()
	n.set_script(sc)
	n.position = pos
	(w.holder as Node).add_child(n)
	return n


## Đường thật trong game: sóng gió gọi `apply_enemy_displacement` → `apply_wind_impulse(vel)` (vel không phải
## hướng sóng) TRƯỚC `on_tail_hit(vị trí Foxy)`. Lửa phải theo cast_forward của sóng ở gần lò, không theo
## hướng Foxy nhìn (−Z) lúc sóng chạm.
func _t_jet_wave_dir() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, true)
	var e := _brazier(w, Vector3(4, 0, 0))
	var n := _brazier(w, Vector3(0, 0, -4))
	_wind_node(w, WAVE_SRC, Vector3(-1.2, 0.8, 0.6))
	await frames(3)
	s.call("apply_wind_impulse", Vector3(0.4, 0.4, -9.0))
	s.call("on_tail_hit", (w.player as Node3D).global_position, false)
	await frames(36)
	check(bool(e.get("is_on")), "jet_wave_dir: apply_wind_impulse – lò theo hướng cast_forward của sóng bén")
	check(not bool(n.get("is_on")), "jet_wave_dir: apply_wind_impulse – lò theo hướng nhìn không bén")
	var d: Vector3 = s.get("last_jet_dir")
	check(d.dot(Vector3(1, 0, 0)) > 0.99, "jet_wave_dir: last_jet_dir = cast_forward (%s)" % str(d))
	(w.holder as Node).queue_free()
	await frames(2)


## on_tail_hit(Vector3 vị trí) từ sóng (không có apply_wind_impulse trước) cũng theo hướng sóng gần lò.
func _t_jet_wave_pos() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, true)
	var e := _brazier(w, Vector3(4, 0, 0))
	var n := _brazier(w, Vector3(0, 0, -4))
	_wind_node(w, WAVE_SRC, Vector3(0.5, 0.8, 1.5))
	await frames(3)
	s.call("on_tail_hit", (w.player as Node3D).global_position, false)
	await frames(36)
	check(bool(e.get("is_on")), "jet_wave_pos: on_tail_hit(Vector3) – lò theo hướng sóng bén")
	check(not bool(n.get("is_on")), "jet_wave_pos: on_tail_hit(Vector3) – lò theo hướng nhìn không bén")
	(w.holder as Node).queue_free()
	await frames(2)


## Lốc Quạt đứng trên / cạnh lò đang cháy: lửa theo cast_forward của lốc.
func _t_jet_tornado_dir() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, true)
	var e := _brazier(w, Vector3(4, 0, 0))
	var n := _brazier(w, Vector3(0, 0, -4))
	_wind_node(w, TORNADO_SRC, Vector3(-3.0, 0.0, 1.0))
	await frames(3)
	s.call("apply_wind_impulse", Vector3(3.0, 0.0, 1.0))
	await frames(36)
	check(bool(e.get("is_on")), "jet_tornado_dir: lò theo hướng lốc bén")
	check(not bool(n.get("is_on")), "jet_tornado_dir: lò theo hướng nhìn không bén")
	(w.holder as Node).queue_free()
	await frames(2)


## Lò nằm dưới node cha xoay 90° (+ phóng 1,5): hình lửa không nhận phép biến đổi của cha –
## global_basis = đơn vị, tia giữa vẽ đúng last_jet_dir.
func _t_jet_rotated_parent() -> void:
	var w := _world()
	var rot := Node3D.new()
	rot.name = "RotParent"
	rot.rotation_degrees = Vector3(0, 90, 0)
	rot.scale = Vector3.ONE * 1.5
	(w.holder as Node).add_child(rot)
	var b := (load(BRAZIER_SCENE) as PackedScene).instantiate() as Node3D
	b.set("persist", false)
	b.set("start_lit", true)
	b.set("jet_mode", true)
	rot.add_child(b)
	await frames(3)
	b.call("on_tail_hit", w.player)
	await frames(20)
	var jet: Node3D = null
	for host in [rot, w.holder]:
		for c in (host as Node).get_children():
			if jet == null and String(c.name).begins_with("FlameJet"):
				jet = c as Node3D
	check(jet != null, "jet_rotated_parent: có hình lửa")
	if jet != null:
		var gb := jet.global_basis
		check(gb.x.is_equal_approx(Vector3.RIGHT) and gb.y.is_equal_approx(Vector3.UP) and gb.z.is_equal_approx(Vector3.BACK),
			"jet_rotated_parent: global_basis đơn vị (%s)" % str(gb))
		var mi: MeshInstance3D = null
		for c in jet.get_children():
			if c is MeshInstance3D:
				mi = c
		var ok := false
		if mi != null and mi.mesh != null:
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			# Tia giữa (i = 6) = đỉnh thứ 2 của tam giác 6.
			var tip := mi.global_transform * verts[6 * 3 + 1] - mi.global_transform.origin
			tip.y = 0.0
			var d: Vector3 = b.get("last_jet_dir")
			ok = tip.length() > 0.1 and tip.normalized().dot(d) > 0.99
		check(ok, "jet_rotated_parent: tia giữa vẽ theo last_jet_dir")
	(w.holder as Node).queue_free()
	await frames(2)


## Lửa lớn dần JET_GROW 0,25 s rồi mờ JET_FADE 0,35 s – bắt đầu mờ ngay lúc JET_GROW (không chờ đèn tắt 0,6 s).
func _t_jet_fade_timing() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, true)
	await frames(3)
	s.call("on_tail_hit", w.player)
	await frames(1)
	var jet: Node3D = null
	for c in (w.holder as Node).get_children():
		if String(c.name).begins_with("FlameJet"):
			jet = c as Node3D
	var mat: StandardMaterial3D = null
	if jet != null:
		for c in jet.get_children():
			if c is MeshInstance3D:
				mat = (c as MeshInstance3D).material_override as StandardMaterial3D
	check(mat != null, "jet_fade: có vật liệu lửa")
	if mat != null:
		await frames(26)   # ~0,45 s sau khi phụt: đang mờ dần
		var a := mat.albedo_color.a
		check(a < 0.8 and a > 0.05, "jet_fade: 0,45 s đã mờ một phần (a=%.2f)" % a)
		await frames(14)   # ~0,68 s: đã giải phóng
		check(_jets(w) == 0, "jet_fade: giải phóng sau ~0,6 s (còn %d)" % _jets(w))
	(w.holder as Node).queue_free()
	await frames(2)


func _t_jet_miss() -> void:
	var w := _world(Vector3(0, 0, 1))
	var s := _brazier(w, Vector3.ZERO, true)
	var a := _brazier(w, Vector3(0, 0, -4))
	await frames(3)
	s.call("on_tail_hit", w.player)
	await frames(6)
	check(_jets(w) >= 1, "jet_miss: có hình lửa trong 0,1 s")
	await frames(36)
	check(not bool(a.get("is_on")), "jet_miss: không lò nào bén")
	var reach: PackedFloat32Array = s.get("last_jet_reach")
	check(reach.size() == 13, "jet_miss: last_jet_reach 13 tia")
	(w.holder as Node).queue_free()
	await frames(2)


func _t_jet_unlit() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, false)
	await frames(3)
	s.call("on_tail_hit", w.player)
	await frames(3)
	check(not bool(s.get("is_on")), "jet_unlit: lò chưa cháy không bén")
	check(int((w.hud as Node).get("lines")) == 1, "jet_unlit: HUD nhận 1 dòng")
	(w.holder as Node).queue_free()
	await frames(2)


func _t_jet_through_lit() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, true)
	_brazier(w, Vector3(0, 0, -2), true)
	var a := _brazier(w, Vector3(0, 0, -4))
	await frames(3)
	s.call("on_tail_hit", w.player)
	await frames(36)
	check(bool(a.get("is_on")), "jet_through_lit: lò cháy ở giữa không chắn")
	(w.holder as Node).queue_free()
	await frames(2)


func _t_legacy() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, true, false)
	var d := _brazier(w, Vector3(10, 0, 0), false, false)
	await frames(2)
	s.set("linked_target", s.get_path_to(d))
	s.call("on_tail_hit", w.player)
	await frames(3)
	check(bool(d.get("is_on")), "legacy: linked_target bén theo cách cũ")
	(w.holder as Node).queue_free()
	await frames(2)


func _t_jet_cooldown() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, true)
	await frames(3)
	s.call("on_tail_hit", w.player)
	await frames(2)
	s.call("on_tail_hit", w.player)
	await frames(4)
	check(_jets(w) == 1, "jet_cooldown: chỉ 1 hình lửa (%d)" % _jets(w))
	(w.holder as Node).queue_free()
	await frames(2)
