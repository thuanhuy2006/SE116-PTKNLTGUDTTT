extends SceneTree
## Map Rừng đêm: trạm nghỉ trước Hồ Trăng (CP8 + lồng, không sương, không quái) + sân đấu Bướm đêm đã dời sang tây.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_night_rest_autotest.gd
## (có cửa sổ thì thêm `-- --shots=<thư mục>` để chụp ảnh)

const REST := Vector3(130, 1.2, 25)
const ARENA := Vector3(100, 1.2, 22)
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
	lvl = load("res://levels/forest/forest_night.tscn").instantiate()
	root.add_child(lvl)
	current_scene = lvl
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(20)
	p = lvl.get_node("Player")
	var cp: Node3D = lvl.get_node("Gameplay/Checkpoint08")
	var cage: Node3D
	for c in lvl.find_children("Cage*", "", true, false):
		if c is Node3D and Vector2(c.global_position.x - REST.x, c.global_position.z - REST.z).length() < 8.0:
			cage = c
	check(cage != null and cage.global_position.distance_to(cp.global_position) < 6.0, "lồng đom đóm nằm cạnh CP8")
	for f in lvl.get_node("Gameplay").find_children("Fog_*", "", true, false):
		var r: Vector4 = f.get("rect")
		check(not (cp.global_position.x > r.x and cp.global_position.x < r.z and cp.global_position.z > r.y and cp.global_position.z < r.w), "%s không phủ CP8" % f.name)
	var near := 0
	for e in get_nodes_in_group("enemy"):
		if (e as Node3D).global_position.distance_to(REST) < 15.0:
			near += 1
	check(near == 0, "không có quái trong 15 m quanh trạm")
	var sw := get_first_node_in_group("firefly_swarm")
	sw.set("has_swarm", true)
	sw.set("count", 3)
	p.global_position = Vector3(141.5, 1.4, 25)
	await frames(30)
	var stuck: Vector3 = await _walk([Vector3(137, 1, 25), cp.global_position + Vector3(0, 0, 1.2)])
	check(stuck == Vector3.INF, "đi bộ từ cổng P5 vào trạm %s" % ("" if stuck == Vector3.INF else str(stuck)))
	await frames(20)
	check(lvl.get("current_checkpoint") == cp if "current_checkpoint" in lvl else true, "CP8 thành điểm hồi sinh")
	var r: Variant = sm.call("get_value", "resume", "checkpoint", [])
	check(r is Array and r.size() == 2 and r[1] == "Checkpoint08", "đã lưu CP8 (%s)" % [r])
	var wave: Node3D = lvl.find_child("Fog_Z8", true, false)
	var hp0: int = p.get_node("Health").hp
	var n0: int = sw.get("count")
	for i in 4:
		wave.get("fronts").clear()
		wave.get("fronts").append({"x": 143.0 - i * 3.0, "warned": true, "done": false})
		await frames(4)
		if i % 2 == 1:
			await _shot(dir, "wave%d" % i)
	check(p.get_node("Health").hp == hp0 and sw.get("count") >= n0 - 1 and wave.get("hits") == 0, "sóng sương P5 lăn hết vùng không đụng tới trạm")
	await _shot(dir, "rest")
	stuck = await _walk([Vector3(127, 1, 26), Vector3(120, 1, 24.3), Vector3(113, 1, 23.3), ARENA])
	check(stuck == Vector3.INF, "đi bộ từ trạm vào giữa sân %s" % ("" if stuck == Vector3.INF else str(stuck)))
	await _shot(dir, "arena")
	var ok := true
	for l in ["N", "E", "S", "W"]:
		var n: Node3D = lvl.find_child("Lamp_Moth_" + l, true, false)
		var d := Vector2(n.global_position.x - ARENA.x, n.global_position.z - ARENA.z).length()
		ok = ok and d > 9.5 and d < 11.6
	check(ok, "4 đèn quanh vành sân")
	stuck = await _walk([Vector3(95.5, 1, 30), Vector3(90, 1, 40.5)])
	check(stuck != Vector3.INF, "chưa hạ Bướm đêm thì Gate_Out chặn lối sang sân Cổng gai cổ")
	lvl.find_child("Gate_Out", true, false).call("open")
	await frames(60)
	stuck = await _walk([Vector3(95.5, 1, 30), Vector3(91, 1, 38), Vector3(86, 1, 41.5), Vector3(74, 1, 38)])
	check(stuck == Vector3.INF, "đi bộ từ sân sang sân Cổng gai cổ %s" % ("" if stuck == Vector3.INF else str(stuck)))
	await _shot(dir, "after")
	if dir != "":
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 62
		cam.far = 200
		lvl.add_child(cam)
		cam.global_position = Vector3(118, 90, 26)
		cam.rotation_degrees = Vector3(-90, 0, 0)
		cam.current = true
		var env := (lvl.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
		env.fog_enabled = false
		env.ambient_light_energy = 3.0
		await _shot(dir, "top")
	sm.call("set_value", "progress_world", "cleared_nodes", saved)
	if saved_cp != null:
		sm.call("set_value", "resume", "checkpoint", saved_cp)
	else:
		sm.call("clear_section", "resume")
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
