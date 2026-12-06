extends SceneTree

## Kiểm tra lửa phụt hình quạt của WindFlameBrazier (jet_mode).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/flame_jet_autotest.gd

const BRAZIER_SCENE := "res://entities/objects/desert/wind_flame_brazier.tscn"
const FAKE_PLAYER := "res://tests/flame_jet_fake_player.gd"
const HUD_SRC := "extends Node\nvar lines := 0\nfunc _ready() -> void:\n\tadd_to_group(\"hud\")\nfunc flash_message(_t = \"\", _d = 0.0) -> void:\n\tlines += 1\n"
const WAVE_SRC := "extends Node3D\nvar cast_forward := Vector3(1, 0, 0)\nfunc _ready() -> void:\n\tadd_to_group(\"fan_wind_wave\")\n"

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


func _t_jet_wave_dir() -> void:
	var w := _world()
	var s := _brazier(w, Vector3.ZERO, true)
	var e := _brazier(w, Vector3(4, 0, 0))
	var n := _brazier(w, Vector3(0, 0, -4))
	var wave := Node3D.new()
	var sc := GDScript.new()
	sc.source_code = WAVE_SRC
	sc.reload()
	wave.set_script(sc)
	(w.holder as Node).add_child(wave)
	await frames(3)
	s.call("on_tail_hit", wave)
	await frames(36)
	check(bool(e.get("is_on")), "jet_wave_dir: lò theo hướng cast_forward bén")
	check(not bool(n.get("is_on")), "jet_wave_dir: lò theo hướng nhìn không bén")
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
