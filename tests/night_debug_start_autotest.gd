extends SceneTree
## Bắt đầu ở khu bất kỳ của Rừng đêm (node `DebugStart` của forest_night / forest_night_2 – components/firefly/night_debug_start.gd).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/night_debug_start_autotest.gd -- [1] [2] [once]
##   1 / 2  từng khu của nửa đầu / nửa sau: đứng đúng chỗ, trên đất; mọi thứ phía trước đã xong, khu đã chọn trở đi còn nguyên; Bí kíp, chiêu, Hổ phách
##   once   mỗi lượt chạy chỉ áp dụng một lần; qua cổng thì không áp dụng; "Không" không đụng tới file lưu

const S := "res://components/firefly/night_debug_start.gd"
const PATHS := ["res://levels/forest/forest_night.tscn", "res://levels/forest/forest_night_2.tscn"]

var fails := 0
var lvl: Node3D
var p: CharacterBody3D
var sm: Node
var N: GDScript
var WS: GDScript
var GM: GDScript


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	sm = root.get_node("SaveManager")
	N = load(S)
	WS = load("res://scripts/weapon_skills.gd")
	GM = load("res://scripts/game_materials.gd")
	var args := OS.get_cmdline_user_args()
	for part in 2:
		if args.is_empty() or str(part + 1) in args:
			await _part(part + 1)
	if args.is_empty() or "once" in args:
		await _once()
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _open(part: int, start: int, first := true, portal := false) -> void:
	if lvl and is_instance_valid(lvl):
		lvl.free()
		await frames(2)
	if first:
		N.set("_used", false)
	lvl = load(PATHS[part - 1]).instantiate()
	lvl.get_node("DebugStart").set("start_at", start)
	if portal:
		lvl.set_meta(&"via_portal", true)
	root.add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	p.get_node("Health").set("immune", true)
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(50)


func node(path: String) -> Node:
	return lvl.get_node_or_null("Gameplay/" + path)


## Mọi thứ ở nhóm này đã xong / còn nguyên
func _state(path: String, done: bool) -> Array[String]:
	var bad: Array[String] = []
	var n := node(path)
	if n == null:
		return ["không có %s" % path]
	for c: Node in [n] + n.find_children("*", "", true, false):
		var cls := str((c.get_script() as Script).get_global_name()) if c.get_script() else ""
		var is_done := done
		match cls:
			"TreasureChest", "FireflyCage", "ShadowBramble":
				is_done = bool(c.get("is_open"))
			"FireflyLamp":
				if c.get("start_lit") or c.get("no_save"):
					continue
				is_done = bool(c.get("is_lit")) if "is_lit" in c else bool(c.get("is_on"))
			"MothArena", "MoonTree", "ArenaEncounter":
				is_done = bool(c.get("done"))
			"AncientGate":
				is_done = bool(c.get("is_open"))
			"AmberPickup":
				is_done = c.is_queued_for_deletion()
			_:
				if c.is_in_group("level_enemy") and not c.is_in_group("boss"):
					is_done = c.is_queued_for_deletion()
		if is_done != done:
			bad.append("%s (%s)" % [n.get_path_to(c) if c != n else c.name, cls])
	return bad


func _part(part: int) -> void:
	print("== nửa %d" % part)
	var steps: Array = N.get("STEPS_%d" % part)
	var points: Array = N.get("PART_%d" % part)
	for i in points.size():
		var q: Array = points[i]
		# lượt trước để lại đủ thứ: phải được thay sạch
		sm.call("set_value", "progress_world", "cleared_nodes", ["%s::/root/ForestNight/Gameplay/Z8_HoTrang/MothArena" % PATHS[0],
			"%s::/root/ForestNight2/Gameplay/Fireflies/Cages/Cage01" % PATHS[1], "res://levels/desert/desert.tscn::/root/Desert/X"])
		GM.set_count("amber", 500)
		WS.set_owned(&"Sword", "ult", true)
		sm.call("set_value", "progress", "skill_book", true)
		await _open(part, i + 1)
		print("-- ", q[0])
		var to: Vector3 = q[1] if q[1] is Vector3 else (lvl.find_child(q[1], true, false) as Node3D).global_position
		if i == 0:
			to = (lvl.get_node("Gameplay/SpawnPoint") as Node3D).global_position
		var d := Vector2(p.global_position.x - to.x, p.global_position.z - to.z).length()
		check(p.is_on_floor() and d < 4.0, "đứng trên đất, đúng chỗ (%s, lệch %.1f m)" % [p.global_position.snapped(Vector3.ONE * 0.1), d])
		var bad: Array[String] = []
		for k in steps.size():
			for g: String in steps[k]:
				for b in _state(g, k < int(q[2])):
					bad.append(("chưa xong: " if k < int(q[2]) else "đã xong mất: ") + g + "/" + b)
		check(bad.is_empty(), "%d chặng trước đã xong, phần sau còn nguyên %s" % [q[2], bad.slice(0, 6)])
		var got: Array = []
		for id in ["e", "hold", "ult", "dash"]:
			if WS.owned(&"Sword", id):
				got.append(id)
		var book: bool = sm.call("get_value", "progress", "skill_book", false) == true
		check(got == q[4] and book == (part == 2 or int(q[2]) >= 5), "chiêu %s, Bí kíp %s" % [got, "có" if book else "chưa"])
		check(GM.count("amber") >= 0 and GM.count("amber") < 200, "Hổ phách còn %d" % GM.count("amber"))
		var sw := get_first_node_in_group("firefly_swarm")
		check(bool(sw.get("has_swarm")) == (part == 2 or int(q[2]) >= 2), "đàn đom đóm: %s" % ("có" if sw.get("has_swarm") else "chưa có"))
		var r: Array = sm.call("checkpoint_of", PATHS[0])
		check((r.is_empty() or r[1] == "Checkpoint01") if q[3] == "" else (r.size() == 2 and r[0] == PATHS[part - 1] and r[1] == q[3]), "điểm lưu %s" % [r])
		if part == 1:
			check(not (sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).any(func(k: String) -> bool: return k.begins_with(PATHS[1])), "nửa sau của lượt trước được xóa sạch (lồng đầu nửa sau đóng lại)")
		check((sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).any(func(k: String) -> bool: return k.contains("desert")), "không đụng tới map khác")
	if part == 1:
		return
	# Hổ phách của nửa đầu: hằng số trong script phải khớp với map
	lvl.free()
	lvl = load(PATHS[0]).instantiate()
	root.add_child(lvl)
	var sum := 0
	for s: Array in N.get("STEPS_1"):
		for g: String in s:
			sum += int(N.call("_collect", node(g), [], []))
	check(sum == int(N.get("AMBER_1")), "Hổ phách nửa đầu: map có %d, AMBER_1 = %d" % [sum, N.get("AMBER_1")])


func _once() -> void:
	print("== once")
	await _open(1, 7)
	check(p.global_position.z < 86.0 and node("Z6_RungNam/Bramble_P4").get("is_open"), "mở map lần đầu: bắt đầu ở trạm nghỉ")
	sm.call("mark_cleared", node("Z8_HoTrang/MothArena"))
	sm.call("mark_cleared", node("Z9_CayTrang/MoonTree"))
	await _open(1, 3, false)
	check(node("Z8_HoTrang/MothArena").get("done") and node("Z9_CayTrang/MoonTree").get("done") and node("Z6_RungNam/Bramble_P4").get("is_open"), "mở lại trong cùng lượt chạy: giữ nguyên tiến trình")
	await _open(2, 7, true, true)
	check(not node("Z8_RungGia/Bramble_P5").get("is_open"), "bước qua cổng từ nửa đầu: không áp dụng khu đang chọn ở nửa sau")
	await _open(1, 2, false, true)
	check(node("Z9_CayTrang/MoonTree").get("done") and node("Z8_HoTrang/Gate_Out").get("is_open"), "quay lại nửa đầu: hoa còn nở, cổng còn mở")
	await _open(1, 0)
	check(node("Z9_CayTrang/MoonTree").get("done") and node("Z6_RungNam/Bramble_P4").get("is_open"), "\"Không\": không đụng tới file lưu")
	# bắt đầu ở nửa sau rồi đi ngược về nửa đầu
	await _open(2, 1)
	await _open(1, 0, false, true)
	check(node("Z9_CayTrang/MoonTree").get("done") and node("Z8_HoTrang/Gate_Out").get("is_open") and node("Z2_LoiSuong/Bramble_P1").get("is_open"), "bắt đầu ở nửa sau, đi ngược về: nửa đầu đã xong hết")
	# trong Inspector: danh sách chọn hiện đủ tên khu
	for part in 2:
		var l: Node = load(PATHS[part]).instantiate()
		var ds := l.get_node("DebugStart")
		var pr: Dictionary = ds.get_property_list().filter(func(x: Dictionary) -> bool: return x.name == "start_at")[0]
		check(str(pr.hint_string).split(",").size() == (ds.get("points") as Array).size() + 1 and l.get_child(0) == ds, "Inspector nửa %d: %s" % [part + 1, pr.hint_string])
		check(int(ds.get("start_at")) == 0, "scene để \"Không\" (nhớ trước khi commit)")
		l.free()
