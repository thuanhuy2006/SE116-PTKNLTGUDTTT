extends SceneTree
## Map Rừng đêm: các trạm nghỉ (không sương, không quái, có điểm lưu + lồng) và lối đi nối chúng.
##   nửa đầu: Rừng nấm → trạm nghỉ (rương học chiêu thứ hai) → sân Bướm đêm · nửa sau: lối mòn cánh hoa → trạm → … → trạm sau Rừng già → sân Cổng gai cổ
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_night_rest_autotest.gd
## (có cửa sổ thì thêm `-- --shots=<thư mục>` để chụp ảnh)

var fails := 0
var lvl: Node3D
var p: CharacterBody3D


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _shot(dir: String, n: String) -> void:
	if dir != "":
		await frames(20)
		await process_frame
		root.get_texture().get_image().save_png(dir.path_join(n + ".png"))


## Đi bộ thẳng (không nhảy, không lướt) qua từng điểm; trả về điểm bị kẹt hoặc INF
func _walk(pts: Array) -> Vector3:
	for q: Vector3 in pts:
		var t := 0
		while Vector2(p.global_position.x - q.x, p.global_position.z - q.z).length() > 0.8:
			var d := Vector2(q.x - p.global_position.x, q.z - p.global_position.z).normalized()
			for a: Array in [["right", d.x], ["left", -d.x], ["down", d.y], ["up", -d.y]]:
				if a[1] > 0.05:
					Input.action_press(a[0], a[1])
				else:
					Input.action_release(a[0])
			await physics_frame
			t += 1
			if t > 600:
				break
		for a in ["right", "left", "down", "up"]:
			Input.action_release(a)
		if t > 600:
			return p.global_position
	return Vector3.INF


func _run() -> void:
	var sm := root.get_node("SaveManager")
	var saved: Array = (sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).duplicate()
	var saved_cp: Variant = sm.call("get_value", "resume", "checkpoint", null)
	sm.call("set_value", "progress_world", "cleared_nodes", [])
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.trim_prefix("--shots=")
	await _first(dir)
	await _second(dir)
	sm.call("set_value", "progress_world", "cleared_nodes", saved)
	if saved_cp != null:
		sm.call("set_value", "resume", "checkpoint", saved_cp)
	else:
		sm.call("clear_section", "resume")
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _load(path: String) -> void:
	if lvl:
		lvl.free()
		await frames(2)
	lvl = load(path).instantiate()
	load("res://components/firefly/night_debug_start.gd").call("clean", lvl)      # test: luôn bắt đầu từ đầu
	root.add_child(lvl)
	current_scene = lvl
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(20)
	p = lvl.get_node("Player")


## Trạm quanh điểm lưu `cp`: có lồng gần, sương không phủ, không có quái
func _station(cp: Node3D) -> void:
	var at := cp.global_position
	var cage := 99.0
	for c in get_nodes_in_group("firefly_cage"):
		cage = minf(cage, (c as Node3D).global_position.distance_to(at))
	check(cage < 10.0, "%s: lồng đom đóm cách %.1f m" % [cp.name, cage])
	for f in lvl.get_node("Gameplay").find_children("Fog_*", "", true, false):
		var r: Vector4 = f.get("rect")
		check(not (at.x > r.x and at.x < r.z and at.z > r.y and at.z < r.w), "%s không phủ %s" % [f.name, cp.name])
	var near := get_nodes_in_group("enemy").filter(func(e: Node) -> bool: return (e as Node3D).global_position.distance_to(at) < 13.0 and e.get("active") != false)
	check(near.is_empty(), "%s: không có quái trong 13 m (%s)" % [cp.name, near])


func _go(what: String, pts: Array) -> void:
	var stuck: Vector3 = await _walk(pts)
	check(stuck == Vector3.INF, "%s %s" % [what, "" if stuck == Vector3.INF else "– kẹt ở " + str(stuck)])


func _first(dir: String) -> void:
	await _load("res://levels/forest/forest_night.tscn")
	var cp: Node3D = lvl.get_node("Gameplay/Checkpoint05")
	_station(cp)
	p.global_position = Vector3(152, 1.3, 84.5)
	await frames(20)
	await _go("đi từ cổng Rừng nấm vào trạm", [cp.global_position + Vector3(1.6, 0, 1.2)])
	await _shot(dir, "tram1")
	check(lvl.find_child("Chest_HocChieu2", true, false).global_position.distance_to(cp.global_position) < 10.0, "rương học chiêu thứ hai nằm ngay trong trạm")
	await _go("đi bộ từ trạm vào giữa sân Bướm đêm", [Vector3(162, 1, 78), Vector3(166.5, 1, 73.5), Vector3(169, 1, 67), Vector3(168.5, 1, 58)])
	await _shot(dir, "san")
	var c: Node3D = lvl.find_child("MothArena", true, false)
	var ok := true
	for l in ["N", "E", "S", "W"]:
		var n: Node3D = lvl.find_child("Lamp_Moth_" + l, true, false)
		var d := Vector2(n.global_position.x - c.global_position.x, n.global_position.z - c.global_position.z).length()
		ok = ok and d > 9.5 and d < 11.6
	check(ok, "4 đèn quanh vành sân")


func _second(dir: String) -> void:
	await _load("res://levels/forest/forest_night_2.tscn")
	var cp: Node3D = lvl.get_node("Gameplay/Checkpoint05")
	_station(cp)
	var sw := get_first_node_in_group("firefly_swarm")
	check(p.is_on_floor() and sw.call("is_lit") and is_equal_approx(sw.get("radius_full"), 5.2), "vào nửa sau: đứng trên đất, đàn đom đóm theo cùng, vùng sáng 4,6 m")
	check(p.global_position.distance_to(Vector3(189, 1, 85.4)) < 2.0 and lvl.find_child("PetalLane", true, false).get("shown") == true, "bắt đầu ngay trên lối mòn cánh hoa")
	await _shot(dir, "tram2")
	# lối mòn đi được hai chiều (sang hẳn nửa đầu: continue_progress_autotest)
	var pt: Node3D = lvl.find_child("Portal_NuaDau", true, false)
	check(pt.get("enabled") == true and String(pt.get("target_scene")).ends_with("forest_night.tscn") and pt.global_position.distance_to(p.global_position) > float(pt.get("radius")) + 3.0, "phía sau lưng là đường về nửa đầu, không lỡ chân đụng phải")
	await _go("đi từ lối mòn vào trạm rồi lên cửa Rừng già", [Vector3(181, 1, 83.6), Vector3(173, 1, 83.2), cp.global_position + Vector3(0, 0, -1.5), Vector3(161, 1, 77.5), Vector3(163, 1, 70)])
	cp = lvl.get_node("Gameplay/Checkpoint08")
	_station(cp)
	sw.set("count", 3)
	p.global_position = Vector3(141.5, 1.4, 25)
	await frames(30)
	await _go("đi bộ từ cổng P5 vào trạm sau Rừng già", [Vector3(137, 1, 25), cp.global_position + Vector3(0, 0, 1.2)])
	await frames(20)
	var r: Variant = root.get_node("SaveManager").call("get_value", "resume", "checkpoint", [])
	check(r is Array and r.size() == 2 and r[1] == "Checkpoint08", "đã lưu CP8 (%s)" % [r])
	var wave: Node3D = lvl.find_child("Fog_Z8", true, false)
	var hp0: int = p.get_node("Health").hp
	var n0: int = sw.get("count")
	for i in 4:
		wave.get("fronts").clear()
		wave.get("fronts").append({"x": 143.0 - i * 3.0, "warned": true, "done": false})
		await frames(4)
	check(p.get_node("Health").hp == hp0 and sw.get("count") >= n0 - 1 and wave.get("hits") == 0, "sóng sương P5 lăn hết vùng không đụng tới trạm")
	await _go("đi bộ qua bãi trống sang sân Cổng gai cổ", [Vector3(127, 1, 26), Vector3(120, 1, 24.3), Vector3(100, 1, 24), Vector3(94, 1, 32), Vector3(91, 1, 38), Vector3(86, 1, 41.5), Vector3(74, 1, 38)])
	await _shot(dir, "san_cong")
