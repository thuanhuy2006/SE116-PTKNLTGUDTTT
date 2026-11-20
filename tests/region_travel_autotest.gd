extends SceneTree
# Kiểm tra đường hầm một chiều map Rừng rậm → màn boss (hốc Cổ thụ Mẹ – RegionPortal / RegionTravel), chết trong màn
# boss → chơi lại map rừng từ đầu (Level.restart_on_death + restart_scene), và điểm lưu checkpoint trước boss (thoát game / crash →
# vào lại map rừng bắt đầu ở checkpoint trước Cổ thụ Mẹ; hạ boss thì xóa).
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/region_travel_autotest.gd
# In "CHECK <tên> PASS/FAIL"; cuối cùng "DONE fails=<n>".

const FOREST := "res://levels/forest/forest.tscn"
const BOSS := "res://levels/forest/forest_boss.tscn"

var fails := 0
var sm: Node


func _initialize() -> void:
	sm = get_root().get_node_or_null("SaveManager")
	var saved: Variant = sm.call("get_value", "resume", "checkpoint", null) if sm else null
	if sm:
		sm.call("set_value", "resume", "checkpoint", null)
	var forest: Node3D = load(FOREST).instantiate()
	get_root().add_child(forest)
	current_scene = forest
	await frames(20)
	await run(forest)
	if sm:
		sm.call("set_value", "resume", "checkpoint", saved)
	print("DONE fails=", fails)
	quit()


func check(name: String, ok: bool, info := "") -> void:
	print("CHECK ", name, " ", "PASS" if ok else "FAIL", "  ", info)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func player_of(l: Node) -> CharacterBody3D:
	return l.get("player")


func wait_scene(path: String, not_this: Node = null, limit := 4.0) -> bool:
	for i in int(limit * 60):
		await physics_frame
		if current_scene and current_scene.scene_file_path == path and current_scene != not_this and not RegionTravel.busy:
			return true
	return false


func run(forest: Node3D) -> void:
	var fp := player_of(forest)
	fp.set("camera_focus_enabled", false)
	AmberPickup.total = 17
	var cp_pos := (forest.get_node("Gameplay/Checkpoint07") as Node3D).global_position
	var t := forest.get_node("Landmarks/Ancient_156_-42") as Node3D
	# chạm checkpoint trước cây (được lưu), rồi đi thẳng vào hốc cây
	fp.global_position = Vector3(156, t.global_position.y + 0.4, -29.5)
	await frames(10)
	var r: Variant = sm.call("get_value", "resume", "checkpoint", null) if sm else null
	check("resume_saved", r is Array and r[0] == FOREST and r[1] == "Checkpoint07", "r=%s" % [r])
	fp.get_node("Health").set("hp", 63)
	fp.global_position = Vector3(156, t.global_position.y + 0.4, -33)
	await frames(3)
	Input.action_press("up")
	var ok := await wait_scene(BOSS, null, 6.0)
	Input.action_release("up")
	var boss_lvl := current_scene
	var bp := player_of(boss_lvl) if ok else null
	var sp := boss_lvl.find_child("SpawnPoint", true, false) as Node3D if ok else null
	check("tree_tunnel_to_boss", ok and bp != null and sp != null and bp.global_position.distance_to(sp.global_position) < 3.0)
	check("hp_synced", bp != null and int(bp.get_node("Health").hp) == 63)
	await frames(5)
	check("forest_freed_one_way", not is_instance_valid(forest) and RegionTravel.kept_scene(FOREST) == null)
	check("no_way_back", get_nodes_in_group("region_portal").is_empty() and get_nodes_in_group("checkpoint").is_empty())
	# boss xuống mốc 70%, Foxy chết → thua màn: chơi lại map rừng từ đầu (scene mới, Foxy đầy máu ở điểm xuất phát),
	# điểm lưu trước boss bị xóa
	var boss := boss_lvl.get_node("Gameplay/Elderroot")
	bp.set("camera_focus_enabled", false)
	bp.global_position = Vector3(0, 0.4, 6)
	await frames(240)
	boss.call("take_hit", 300.0, Vector3.FORWARD)
	await frames(30)
	bp.get_node("Health").call("damage", 999, bp.global_position)
	ok = await wait_scene(FOREST, null, 6.0)
	var nf := current_scene
	var nfp := player_of(nf) if ok else null
	var start := (nf.get("spawn_point") as Node3D).global_position if ok else Vector3.ZERO
	var r1: Variant = sm.call("get_value", "resume", "checkpoint", null) if sm else null
	check("death_restarts_forest", ok and nfp != null and int(nfp.get_node("Health").hp) == 100 and nfp.global_position.distance_to(start) < 1.5 and r1 == null,
		"ok=%s pos=%s start=%s resume=%s" % [ok, nfp.global_position if nfp else Vector3.ZERO, start, r1])
	await frames(5)
	check("boss_freed", not is_instance_valid(boss_lvl))
	var cam := get_root().get_camera_3d()
	check("camera_current", cam != null and nf.is_ancestor_of(cam))
	# chạm lại checkpoint trước cây, rồi thoát game / crash và vào lại map rừng: bắt đầu ở checkpoint trước Cổ thụ Mẹ
	nfp.set("camera_focus_enabled", false)
	nfp.global_position = Vector3(156, 9.4, -29.5)
	await frames(10)
	nf.queue_free()
	await frames(2)
	var f2: Node3D = load(FOREST).instantiate()
	get_root().add_child(f2)
	current_scene = f2
	await frames(10)
	var f2p := player_of(f2)
	check("resume_after_quit", f2p.global_position.distance_to(cp_pos) < 3.0, "pos=%s cp=%s" % [f2p.global_position, cp_pos])
	check("amber_static", AmberPickup.total == 17)
	# hạ boss (về đích) → xóa điểm lưu
	f2.call("_on_goal_reached")
	var r2: Variant = sm.call("get_value", "resume", "checkpoint", null) if sm else null
	check("resume_cleared_on_win", r2 == null)
