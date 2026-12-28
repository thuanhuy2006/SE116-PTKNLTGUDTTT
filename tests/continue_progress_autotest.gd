extends SceneTree

## "Chơi tiếp" một màn: hết máu / thoát ra rồi vào lại → đứng ở checkpoint gần nhất của ĐÚNG màn đó, quái đã hạ và
## vật phẩm đã lấy không quay lại, nguyên liệu giữ nguyên. Đi đường thật: GameManager.start_level → chết → Menu →
## start_level lần nữa.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/continue_progress_autotest.gd
## (ghi vào user://save.cfg – test tự trả lại save cũ lúc xong)

const FOREST := "res://levels/forest/forest_night.tscn"
const FOREST_2 := "res://levels/forest/forest_night_2.tscn"
const FOREST_BOSS := "res://levels/forest/forest_boss.tscn"
const SWAMP := "res://levels/swamp/swamp.tscn"

## Số mục phải chạy đủ (lỗi script giữa chừng làm bỏ mục → không được coi là đạt)
const EXPECTED := 51

var fails := 0
var ran := 0
var gm: Node
var sm: Node


func check(n: String, ok: bool, info := "") -> void:
	ran += 1
	print("CHECK %s %s  %s" % [n, "PASS" if ok else "FAIL", info])
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	gm = root.get_node("GameManager")
	sm = root.get_node("SaveManager")
	var backup := FileAccess.get_file_as_string("user://save.cfg")
	gm.call("reset_progress")
	gm.set("unlocked_count", 4)
	node_added.connect(func(n: Node) -> void:      # khu bắt đầu để test có thể đang chọn trong scene
		if n.name == &"DebugStart" and n is DebugStart:
			n.set("start_at", 0))
	await _forest_first()
	await _forest_second()
	await _swamp()
	await _simple(1, "Checkpoint_Basin")
	await _simple(3, "Checkpoint_MidMountain")
	await _forest_done()
	await _complete_then_replay(2, Vector3(199.0, 4.45, 329.0))
	gm.call("reset_progress")
	var f := FileAccess.open("user://save.cfg", FileAccess.WRITE)
	f.store_string(backup)
	f.close()
	if ran != EXPECTED:
		fails += 1
		print("CHECK số mục %d / %d FAIL" % [ran, EXPECTED])
	print("CONTINUE PROGRESS: %s (%d fail)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


## Không gọi thẳng class cần autoload (chạy bằng --script thì chưa biên dịch được)
func amber_total() -> int:
	return int((load("res://components/pickups/amber_pickup.gd") as Script).get("total"))


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func play(index: int) -> Node:
	var old := current_scene
	gm.call("start_level", index)
	for i in 3000:
		await physics_frame
		if current_scene != null and current_scene != old and current_scene is Node3D and root.get_node_or_null("LoadingScreen") == null:
			break
	var p := current_scene.get("player") as Node3D
	p.set("camera_focus_enabled", false)
	await frames(40)
	return current_scene


func die(lv: Node) -> void:
	var p := lv.get("player") as Node3D
	p.get_node("Health").call("damage", 9999.0, p.global_position + Vector3(1, 0, 0))
	for i in 1500:
		await physics_frame
		if current_scene != null and current_scene != lv:
			break
	await frames(20)


func touch(lv: Node, cp_name: String) -> Vector3:
	var p := lv.get("player") as CharacterBody3D
	var cp := lv.find_child(cp_name, true, false) as Node3D
	p.global_position = cp.global_position + Vector3(0, 0.5, 0.6)
	p.velocity = Vector3.ZERO
	await frames(20)
	return cp.global_position


func at(lv: Node) -> Vector3:
	return (lv.get("player") as Node3D).global_position


func alive(lv: Node, path: String) -> bool:
	var e := lv.get_node_or_null(path)
	return e != null and not e.is_queued_for_deletion() and not (e.has_method("is_dead") and bool(e.call("is_dead")))


func kill(lv: Node, path: String) -> void:
	var e := lv.get_node(path)
	if not bool(e.call("is_dead")):
		e.call("_die", Vector3.FORWARD)


func until(f: Callable, sec: float) -> bool:
	for i in int(sec * 60):
		if f.call():
			return true
		await physics_frame
	return bool(f.call())


## Bước vào cổng (hốc cây), đợi sang màn kia
func through(lv: Node, portal_name: String) -> Node:
	var portal := lv.find_child(portal_name, true, false) as Node3D
	var p := lv.get("player") as CharacterBody3D
	p.velocity = Vector3.ZERO
	p.global_position = portal.global_position + Vector3(0, 0.4, 0)
	for i in 3000:
		await physics_frame
		if current_scene != null and current_scene != lv and current_scene is Node3D and root.get_node_or_null("LoadingScreen") == null:
			break
	(current_scene.get("player") as Node3D).set("camera_focus_enabled", false)
	await frames(60)
	return current_scene


func leave() -> void:
	gm.call("exit_to_title")
	await frames(30)


func n_of(lv: Node, node_name: String) -> Node:
	return lv.find_child(node_name, true, false)


## Rừng đêm, nửa đầu
func _forest_first() -> void:
	var lv := await play(0)
	var start := at(lv)
	check("forest_is_night_map", lv.scene_file_path == FOREST, lv.scene_file_path)
	var sw := n_of(lv, "FireflySwarm")
	check("forest_new_game_no_light", not bool(sw.get("has_swarm")) and not bool(n_of(lv, "Cage01").get("is_open")))
	n_of(lv, "Cage01").call("_open")
	(lv.get("player") as Node3D).global_position = (n_of(lv, "Bramble_P1") as Node3D).global_position + Vector3(4, 0.5, 3)
	n_of(lv, "Lamp_P1").call("_finish_light")
	await until(func() -> bool: return bool(n_of(lv, "Bramble_P1").get("is_open")), 8.0)
	await frames(150)      # Hổ phách gai nhả bay về Foxy
	kill(lv, "Gameplay/Z1_BiaRung/Rabbit1")
	await frames(30)
	var cp := await touch(lv, "Checkpoint02")
	var amber := amber_total()
	await die(lv)
	lv = await play(0)
	check("death_back_to_checkpoint", lv.scene_file_path == FOREST and at(lv).distance_to(cp) < 4.0, "pos=%s cp=%s" % [at(lv), cp])
	check("death_enemy_stays_dead", not alive(lv, "Gameplay/Z1_BiaRung/Rabbit1"))
	check("death_other_enemy_still_there", alive(lv, "Gameplay/Z1_BiaRung/Rabbit2"))
	check("death_cage_stays_open", bool(n_of(lv, "Cage01").get("is_open")))
	check("death_lamp_and_thorns_stay", bool(n_of(lv, "Lamp_P1").get("is_on")) and bool(n_of(lv, "Bramble_P1").get("is_open")) and not bool(n_of(lv, "Bramble_P3").get("is_open")))
	check("death_keeps_materials", amber_total() == amber and amber > 0, "%d → %d" % [amber, amber_total()])
	# đi tiếp: nhặt đồ + mở rương + thắp đèn khu sau, chưa chạm checkpoint mới, rồi THOÁT GAME
	var item_path := "Gameplay/Z4_ThungLung/Amber_41_80"
	(lv.get("player") as Node3D).global_position = (lv.get_node(item_path) as Node3D).global_position
	await frames(90)
	check("item_taken", not lv.has_node(item_path))
	var ch := n_of(lv, "Chest_HocChieu2")
	(lv.get("player") as Node3D).global_position = (ch as Node3D).global_position + Vector3(0, 0.5, 1.6)
	await frames(10)
	ch.call("on_tail_hit", at(lv))
	await frames(30)
	amber = amber_total()
	await leave()
	lv = await play(0)
	check("quit_back_to_checkpoint", at(lv).distance_to(cp) < 4.0, "pos=%s" % at(lv))
	check("quit_item_and_chest_stay", not lv.has_node(item_path) and bool(n_of(lv, "Chest_HocChieu2").get("is_open")))
	# hạ Bướm đêm rồi thoát ngay lúc cây đang nở
	cp = await touch(lv, "Checkpoint05")
	var ar := n_of(lv, "MothArena")
	ar.set_physics_process(false)
	(ar.get("boss") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	ar.call("_on_defeated")
	await frames(20)
	await leave()
	lv = await play(0)
	var mt := n_of(lv, "MoonTree")
	check("moth_stays_beaten", at(lv).distance_to(cp) < 4.0 and bool(n_of(lv, "MothArena").get("done")) and n_of(lv, "NightMoth") == null, "pos=%s" % at(lv))
	check("moon_tree_stays_open", bool(mt.get("done")) and bool(n_of(lv, "Gate_Out").get("is_open")) and bool(n_of(lv, "Portal_NuaSau").get("enabled")))
	check("moon_light_kept", is_equal_approx(float(n_of(lv, "FireflySwarm").get("radius_full")), 5.2))
	check("start_was_elsewhere", start.distance_to(cp) > 20.0)


## Rừng đêm, nửa sau + màn boss
func _forest_second() -> void:
	var lv := await play(0)
	lv = await through(lv, "Portal_NuaSau")
	check("second_half", lv.scene_file_path == FOREST_2, lv.scene_file_path)
	var first := (n_of(lv, "Checkpoint05") as Node3D).global_position
	await frames(60)
	await die(lv)          # vừa sang, chưa kịp chạm gì
	lv = await play(0)
	check("second_half_death_right_away", lv.scene_file_path == FOREST_2 and at(lv).distance_to(first) < 4.0, "%s %s" % [lv.scene_file_path, at(lv)])
	check("second_half_has_light", bool(n_of(lv, "FireflySwarm").call("is_lit")) and is_equal_approx(float(n_of(lv, "FireflySwarm").get("radius_full")), 5.2))
	n_of(lv, "Lamp_P5_Cong").call("_finish_light")
	await until(func() -> bool: return bool(n_of(lv, "Bramble_P5").get("is_open")), 8.0)
	var cp := await touch(lv, "Checkpoint06")
	# lối mòn cánh hoa đi được hai chiều: về nửa đầu mọi thứ y nguyên, sang lại nửa sau thì đứng ở lối mòn chứ không bị kéo tới checkpoint
	lv = await through(lv, "Portal_NuaDau")
	check("back_to_first_half", lv.scene_file_path == FOREST and at(lv).distance_to((n_of(lv, "LaneBack") as Node3D).global_position) < 3.0, "%s %s" % [lv.scene_file_path, at(lv)])
	check("first_half_as_left", bool(n_of(lv, "MothArena").get("done")) and n_of(lv, "NightMoth") == null and bool(n_of(lv, "MoonTree").get("done")) and bool(n_of(lv, "Gate_Out").get("is_open"))
		and bool(n_of(lv, "RootVeil").get("is_open")) and bool(n_of(lv, "Chest_HocChieu2").get("is_open")) and bool(n_of(lv, "Bramble_P1").get("is_open")) and not alive(lv, "Gameplay/Z1_BiaRung/Rabbit1"))
	check("first_half_keeps_light", bool(n_of(lv, "FireflySwarm").call("is_lit")) and is_equal_approx(float(n_of(lv, "FireflySwarm").get("radius_full")), 5.2))
	lv = await through(lv, "Portal_NuaSau")
	check("second_half_again_on_lane", lv.scene_file_path == FOREST_2 and at(lv).distance_to((n_of(lv, "SpawnPoint") as Node3D).global_position) < 3.0, "%s %s" % [lv.scene_file_path, at(lv)])
	check("second_half_as_left", bool(n_of(lv, "Bramble_P5").get("is_open")) and (lv.get("respawn_position") as Vector3).distance_to(at(lv)) < 3.0)
	n_of(lv, "Lamp_P6_1").call("_finish_light")
	var arena := lv.get_node("Gameplay/Z10_CongGai/Arena_P6")
	# đợt 1 đã hạ hết rồi chết → vào lại đánh tiếp đợt 2, không kẹt
	for e in arena.get_node("Wave1").get_children():
		if e.has_method("spawn_in"):
			e.call("_die", Vector3.FORWARD)
	await frames(10)
	await die(lv)
	lv = await play(0)
	check("second_half_back_to_checkpoint", lv.scene_file_path == FOREST_2 and at(lv).distance_to(cp) < 4.0, "%s %s" % [lv.scene_file_path, at(lv)])
	check("gate_lock_stays_broken", bool(n_of(lv, "Lamp_P6_1").get("is_on")) and bool((n_of(lv, "Gate_Ancient").get("broken") as Array)[2]) and not bool(n_of(lv, "Gate_Ancient").get("is_open")))
	check("thorns_p5_stay_open", bool(n_of(lv, "Bramble_P5").get("is_open")))
	arena = lv.get_node("Gameplay/Z10_CongGai/Arena_P6")
	(lv.get("player") as Node3D).get_node("Health").set("immune", true)
	(lv.get("player") as Node3D).global_position = (arena as Node3D).global_position + Vector3(0, 0.5, 0)
	await frames(200)
	check("arena_continues_next_wave", bool(arena.get("running")) and int(arena.get("wave")) >= 1 and int(arena.call("remaining")) > 0, "wave=%s còn=%s" % [arena.get("wave"), arena.call("remaining")])
	# trước Cổ thụ Mẹ → màn boss → chết / thoát trong màn boss
	cp = await touch(lv, "Checkpoint07")
	var tunnel := n_of(lv, "TreeTunnel_ToBoss")
	tunnel.call("set_enabled", true)
	lv = await through(lv, "TreeTunnel_ToBoss")
	check("boss_scene", lv.scene_file_path == FOREST_BOSS, lv.scene_file_path)
	await die(lv)
	lv = await play(0)
	check("boss_death_back_before_boss", lv.scene_file_path == FOREST_2 and at(lv).distance_to(cp) < 4.0, "%s %s" % [lv.scene_file_path, at(lv)])
	n_of(lv, "TreeTunnel_ToBoss").call("set_enabled", true)
	lv = await through(lv, "TreeTunnel_ToBoss")
	await leave()
	lv = await play(0)
	check("boss_quit_back_before_boss", lv.scene_file_path == FOREST_2 and at(lv).distance_to(cp) < 4.0, "%s %s" % [lv.scene_file_path, at(lv)])
	await leave()


## Map khác: chết rồi thoát đều về đúng checkpoint gần nhất
func _simple(index: int, cp_name: String) -> void:
	var lv := await play(index)
	(lv.get("player") as Node3D).get_node("Health").set("immune", false)
	var cp := await touch(lv, cp_name)
	await die(lv)
	lv = await play(index)
	check("map%d_death_back_to_checkpoint" % (index + 1), at(lv).distance_to(cp) < 4.5, "pos=%s cp=%s" % [at(lv), cp])
	await leave()
	lv = await play(index)
	check("map%d_quit_back_to_checkpoint" % (index + 1), at(lv).distance_to(cp) < 4.5, "pos=%s cp=%s" % [at(lv), cp])
	await leave()
	await _complete_then_replay(index, cp)


## Hoàn thành map (về đích trong màn boss) → vào lại là chơi lại từ đầu
func _complete_then_replay(index: int, cp: Vector3) -> void:
	var boss := str((gm.get("LEVELS") as Array)[index]["boss"])
	gm.set("current_level", index)
	gm.call("_change_scene", boss)
	await until(func() -> bool: return current_scene != null and current_scene.scene_file_path == boss, 30.0)
	await frames(30)
	current_scene.call("_on_goal_reached")
	await leave()
	var lv := await play(index)
	check("map%d_completed_restarts" % (index + 1), at(lv).distance_to(cp) > 10.0 and (gm.get("completed") as Array).has(index), "pos=%s cp=%s" % [at(lv), cp])
	await leave()


## Hoàn thành khu Rừng (hạ Elderroot) → chơi lại từ đầu, cả hai nửa; map khác giữ nguyên
func _forest_done() -> void:
	var lv := await play(0)
	var cp := (n_of(lv, "Checkpoint07") as Node3D).global_position if n_of(lv, "Checkpoint07") else Vector3.INF
	check("each_map_keeps_own_checkpoint", lv.scene_file_path == FOREST_2 and at(lv).distance_to(cp) < 4.0, "%s %s" % [lv.scene_file_path, at(lv)])
	n_of(lv, "TreeTunnel_ToBoss").call("set_enabled", true)
	lv = await through(lv, "TreeTunnel_ToBoss")
	var amber := amber_total()
	lv.call("_on_goal_reached")
	check("forest_completed", (gm.get("completed") as Array).has(0))
	await leave()
	lv = await play(0)
	var sp := (n_of(lv, "SpawnPoint") as Node3D).global_position
	check("completed_map_restarts", lv.scene_file_path == FOREST and at(lv).distance_to(sp) < 5.0, "%s %s" % [lv.scene_file_path, at(lv)])
	check("completed_map_all_new", alive(lv, "Gameplay/Z1_BiaRung/Rabbit1") and not bool(n_of(lv, "Cage01").get("is_open")) and not bool(n_of(lv, "Lamp_P1").get("is_on"))
		and not bool(n_of(lv, "MothArena").get("done")) and not bool(n_of(lv, "MoonTree").get("done")) and not bool(n_of(lv, "FireflySwarm").get("has_swarm")))
	var nodes := sm.call("get_value", "progress_world", "cleared_nodes", []) as Array
	check("second_half_reset_too", not nodes.any(func(k: Variant) -> bool: return str(k).begins_with(FOREST_2)), str(nodes.filter(func(k: Variant) -> bool: return str(k).begins_with(FOREST_2))))
	check("completed_keeps_materials", amber_total() == amber, "%d" % amber_total())
	var keep := sm.call("checkpoint_of", SWAMP) as Array
	check("completing_keeps_other_map", keep.size() == 2 and keep[1] == "Tram_BaiBun", str(keep))


func _swamp() -> void:
	# sang map khác chạm checkpoint → điểm lưu của Rừng vẫn còn
	var lv := await play(2)
	lv.get_node("Gameplay/RaftStage/RaftEncounter").call("finish_silently")
	var cp := await touch(lv, "Tram_BaiBun")
	for w in ["Wave_BaiBun_1", "Wave_BaiBun_2"]:
		for e in lv.get_node("Gameplay/Waves/" + w).get_children():
			if e.has_method("spawn_in"):
				e.call("_die", Vector3.FORWARD)
	lv.get_node("Gameplay/Waves/Wave_BaiBun_1").set("running", true)
	lv.get_node("Gameplay/Waves/Wave_BaiBun_1").call("_check_done")
	var drain := lv.get_node("Gameplay/Puzzles/DrainSet").get_child(0)
	var drain_name := String(drain.name)
	drain.call("clear")
	var seal := lv.get_node("Gameplay/Props/Seal_1")
	seal.call("_on_body", lv.get("player"))
	await frames(5)
	paused = false
	await die(lv)
	lv = await play(2)
	await frames(200)
	check("swamp_back_to_checkpoint", at(lv).distance_to(cp) < 4.5, "pos=%s cp=%s" % [at(lv), cp])
	check("swamp_wave_stays_done", bool(lv.get_node("Gameplay/Waves/Wave_BaiBun_1").get("done")))
	check("swamp_wave_foes_gone", int(lv.get_node("Gameplay/Waves/Wave_BaiBun_2").call("remaining")) == 0)
	check("swamp_next_wave_intact", int(lv.get_node("Gameplay/Waves/Wave_CaSau").call("remaining")) == 3)
	check("swamp_drain_stays_open", bool(lv.get_node("Gameplay/Puzzles/DrainSet/" + drain_name).get("is_on")))
	check("swamp_seal_stays_taken", bool(lv.get_node("Gameplay/Props/Seal_1").get("taken")) and int(lv.get_node("Gameplay/Puzzles/SealFace").call("placed_count")) == 1)
	check("swamp_seal2_waits_for_flood", not bool(lv.get_node("Gameplay/Props/Seal_2").get("taken")))
	await leave()
