extends SceneTree

## Kiểm tra lửa phụt hình quạt của WindFlameBrazier (jet_mode).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/flame_jet_autotest.gd

const BRAZIER_SCENE := "res://entities/objects/desert/wind_flame_brazier.tscn"
const FIREBALL_BRAZIER_SCENE := "res://entities/objects/desert/wind_fireball_brazier.tscn"
const BALL_SCRIPT := "res://levels/desert/rail_puzzle/puzzle_ball.gd"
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
	await _t_fireball_range()
	await _t_fireball_blocked()
	await _t_fireball_stops_at_first_and_passes_lit()
	await _t_fireball_fan_interop()
	await _t_aim_preview_and_turret()
	await _t_jet_ignites_cold_puzzle_ball()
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


func _fireball_brazier(w: Dictionary, pos: Vector3, lit := false) -> Node3D:
	var b := (load(FIREBALL_BRAZIER_SCENE) as PackedScene).instantiate() as Node3D
	b.set("persist", false)
	b.set("start_lit", lit)
	b.set("jet_mode", true)
	b.set("fireball_mode", true)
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
## global_basis = đơn vị, luồng lửa vẽ đúng quanh last_jet_dir.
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
		var mi := jet.get_node_or_null("Flames") as MeshInstance3D
		var ok := false
		if mi != null and mi.mesh != null:
			# Đỉnh = điểm cuối đường bay của từng cụm lửa: trung bình phải nằm trên last_jet_dir, không cụm nào ra ngoài nón
			var d: Vector3 = b.get("last_jet_dir")
			var sum := Vector3.ZERO
			var inside := true
			for v in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				var e := mi.global_basis * v
				e.y = 0.0
				sum += e
				inside = inside and e.length() <= float(b.get("jet_length")) + 0.01 					and e.normalized().dot(d) >= cos(deg_to_rad(float(b.get("jet_half_angle_deg")) + 0.5))
			ok = inside and sum.length() > 0.1 and sum.normalized().dot(d) > 0.99
		check(ok, "jet_rotated_parent: luồng lửa nằm trong nón quanh last_jet_dir")
	(w.holder as Node).queue_free()
	await frames(2)


## Luồng lửa phun rồi tan trong FlameJet.STREAM + LIFE (~0,95 s), xong tự giải phóng; đòn kế (hồi 0,35 s) không chờ nó.
func _t_jet_fade_timing() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, true)
	await frames(3)
	s.call("on_tail_hit", w.player)
	await frames(1)
	var mat: ShaderMaterial = null
	for c in (w.holder as Node).get_children():
		if String(c.name).begins_with("FlameJet"):
			mat = (c.get_node("Flames") as MeshInstance3D).material_override as ShaderMaterial
	check(mat != null, "jet_fade: có vật liệu lửa")
	if mat != null:
		await frames(26)   # ~0,45 s sau khi phụt
		var t := float(mat.get_shader_parameter("jet_time"))
		check(t > 0.35 and t < 0.55, "jet_fade: luồng lửa chạy theo thời gian thật (t=%.2f)" % t)
		check(_jets(w) == 1, "jet_fade: 0,45 s vẫn còn luồng lửa")
		await frames(38)   # ~1,08 s: đã giải phóng
		check(_jets(w) == 0, "jet_fade: giải phóng sau ~0,95 s (còn %d)" % _jets(w))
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


func _t_fireball_range() -> void:
	var w := _world()
	var s := _fireball_brazier(w, Vector3.ZERO, true)
	var far_ok := _brazier(w, Vector3(0, 0, -10.5))
	var off_line := _brazier(w, Vector3(2.5, 0, -8.0))
	await frames(3)
	check(is_equal_approx(float(s.call("effective_fireball_length")), 12.0), "fireball_range: tầm 12 m (2x nón quạt)")
	s.call("on_tail_hit", w.player)
	await frames(50)
	check(bool(far_ok.get("is_on")), "fireball_range: bắn trúng 10,5 m")
	check(not bool(off_line.get("is_on")), "fireball_range: lệch đường thẳng không bén")
	(w.holder as Node).queue_free()
	await frames(2)

	var w2 := _world()
	var s2 := _fireball_brazier(w2, Vector3.ZERO, true)
	var too_far := _brazier(w2, Vector3(0, 0, -13.0))
	await frames(3)
	s2.call("on_tail_hit", w2.player)
	await frames(55)
	check(not bool(too_far.get("is_on")), "fireball_range: quá 12 m (13 m) không tới")
	(w2.holder as Node).queue_free()
	await frames(2)


func _t_fireball_blocked() -> void:
	var w := _world()
	var s := _fireball_brazier(w, Vector3.ZERO, true)
	var target := _brazier(w, Vector3(0, 0, -9.0))
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 3.0, 1.2)
	cs.shape = box
	wall.add_child(cs)
	wall.position = Vector3(0, 1.5, -4.0)
	(w.holder as Node).add_child(wall)
	await frames(3)
	s.call("on_tail_hit", w.player)
	await frames(40)
	check(not bool(target.get("is_on")), "fireball_blocked: bị vật cản chặn không bén đích sau lưng")
	check(float(s.get("last_fireball_reach")) < 4.5, "fireball_blocked: dừng ở vật cản (%.2f)" % float(s.get("last_fireball_reach")))
	(w.holder as Node).queue_free()
	await frames(2)


func _t_fireball_stops_at_first_and_passes_lit() -> void:
	var w := _world()
	var s := _fireball_brazier(w, Vector3.ZERO, true)
	_brazier(w, Vector3(0, 0, -3.5), true)
	var b1 := _brazier(w, Vector3(0, 0, -7.0), false)
	var b2 := _brazier(w, Vector3(0, 0, -10.5), false)
	await frames(3)
	s.call("on_tail_hit", w.player)
	await frames(45)
	check(bool(b1.get("is_on")), "fireball_first_unlit: xuyên lò đang cháy và thắp lò tắt đầu tiên")
	check(not bool(b2.get("is_on")), "fireball_first_unlit: dừng ở lò đầu, không xuyên thắp lò thứ 2")
	(w.holder as Node).queue_free()
	await frames(2)


func _t_fireball_fan_interop() -> void:
	var w := _world()
	var fan_src := _brazier(w, Vector3.ZERO, true)
	var fb_mid := _fireball_brazier(w, Vector3(0, 0, -4.5), false)
	var fan_end := _brazier(w, Vector3(0, 0, -15.0), false)
	await frames(3)
	fan_src.call("on_tail_hit", w.player)
	await frames(35)
	check(bool(fb_mid.get("is_on")), "interop: quạt thắp trụ cầu lửa")
	fb_mid.call("on_tail_hit", w.player)
	await frames(50)
	check(bool(fan_end.get("is_on")), "interop: trụ cầu lửa bắn thắp trụ quạt")
	(w.holder as Node).queue_free()
	await frames(2)


func _t_aim_preview_and_turret() -> void:
	var w := _world(Vector3(0, 0, 1))
	var fb := _fireball_brazier(w, Vector3.ZERO, true)
	var tgt := _brazier(w, Vector3(0, 0, -9.0))
	var p := w.player as Node3D
	p.position = Vector3(-2.0, 0, 0)
	await frames(25)
	check(bool(fb.call("is_aim_preview_visible")), "aim_preview: hiện vùng ngắm khi Foxy đứng gần (<= 3.5m)")
	var head := fb.get_node_or_null("Visual/TurretHead") as Node3D
	var aim_fwd := (-head.global_transform.basis.z) if head != null else Vector3.ZERO
	aim_fwd.y = 0.0
	check(head != null and aim_fwd.normalized().dot(Vector3(1, 0, 0)) > 0.9, "aim_preview: nòng pháo xoay theo tọa độ Foxy đứng Tây -> nhắm Đông (%s)" % str(aim_fwd))
	p.position = Vector3(0, 0, 2.0)
	await frames(25)
	aim_fwd = (-head.global_transform.basis.z) if head != null else Vector3.ZERO
	aim_fwd.y = 0.0
	check(head != null and aim_fwd.normalized().dot(Vector3(0, 0, -1)) > 0.9, "aim_preview: nòng pháo đổi sang Bắc khi Foxy đi xuống Nam (%s)" % str(aim_fwd))
	_wind_node(w, WAVE_SRC, Vector3(0.5, 0.8, 0.5))
	await frames(2)
	fb.call("on_tail_hit", p.global_position, false)
	await frames(45)
	var shot_dir: Vector3 = fb.get("last_jet_dir")
	check(shot_dir.dot(Vector3(0, 0, -1)) > 0.99 and bool(tgt.get("is_on")), "aim_preview: bắn thực tế ở gần khớp tọa độ Foxy, không lệch theo sóng/hướng nhìn (%s)" % str(shot_dir))
	p.position = Vector3(0, 0, 10.0)
	await frames(3)
	check(not bool(fb.call("is_aim_preview_visible")), "aim_preview: ẩn khi Foxy đi xa (> 3.5m)")
	(w.holder as Node).queue_free()
	await frames(2)


func _t_jet_ignites_cold_puzzle_ball() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, true)
	var ball := (load(BALL_SCRIPT) as GDScript).new() as Node3D
	ball.position = Vector3(0, 0, -3.5)
	(w.holder as Node).add_child(ball)
	ball.call("set_cold", true)
	await frames(3)
	s.call("on_tail_hit", w.player)
	await frames(30)
	check(not bool(ball.get("cold")) and bool(ball.get("is_on")), "jet_cold_ball: phun quạt làm nóng quả cầu nguội")
	(w.holder as Node).queue_free()
	await frames(2)
