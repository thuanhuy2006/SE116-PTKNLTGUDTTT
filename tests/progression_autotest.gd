extends SceneTree
# Tiến trình 4 map (Rừng rậm → Sa mạc → Đầm lầy → Núi) + lưu / chết:
# - Bản đồ thế giới có 4 map; màn boss (và hang Núi) thuộc map của nó; hoàn thành map mở map kế
#   (Đầm lầy chưa có boss → Núi mở cùng lúc với Đầm lầy).
# - Rơi nước / vực → về checkpoint gần nhất, giữ nguyên máu. Hết máu trong map → Menu, giữ điểm lưu + trạng thái
#   vật của map (chơi tiếp từ checkpoint). Hết máu trong màn boss → nạp lại map ở checkpoint gần nhất. Vào lại map còn điểm lưu →
#   bắt đầu ở checkpoint (Đầm lầy: dựng lại tiến trình tới đảo đó). Hạ Pharaoh + qua cổng ra → hoàn thành Sa mạc.
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/progression_autotest.gd

const FOREST := "res://levels/forest/forest_night.tscn"
const FOREST_BOSS := "res://levels/forest/forest_boss.tscn"
const DESERT := "res://levels/desert/desert.tscn"
const DESERT_BOSS := "res://levels/desert/pyramid_boss_room.tscn"
const SWAMP := "res://levels/swamp/swamp.tscn"

var fails := 0
var gm: Node
var sm: Node


func _initialize() -> void:
	gm = get_root().get_node("GameManager")
	sm = get_root().get_node("SaveManager")
	gm.call("reset_progress")
	await t_levels()
	await t_swamp_fall_and_death()
	await t_swamp_resume()
	await t_forest_boss_death()
	await t_desert_complete()
	gm.call("reset_progress")
	print("DONE fails=", fails)
	quit()


func check(name: String, ok: bool, info := "") -> void:
	print("CHECK ", name, " ", "PASS" if ok else "FAIL", "  ", info)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## Mở map như từ Bản đồ thế giới (GameManager.current_level đặt trước – DebugStart không xóa điểm lưu)
func open_level(path: String, index: int) -> Node:
	if current_scene:
		var old := current_scene
		current_scene = null
		old.queue_free()
		await frames(3)
	RegionTravel.clear_kept()
	gm.set("current_level", index)
	var lv: Node = (load(path) as PackedScene).instantiate()
	get_root().add_child(lv)
	current_scene = lv
	var p := lv.get("player") as Node3D
	if p:
		p.set("camera_focus_enabled", false)
	await frames(30)
	return lv


func wait_new_scene(old: Node, limit := 12.0) -> Node:
	for i in int(limit * 60):
		await physics_frame
		if current_scene != null and current_scene != old and not RegionTravel.busy:
			await frames(40)
			return current_scene
	return null


func hp_of(lv: Node) -> int:
	return int((lv.get("player") as Node).get_node("Health").get("hp"))


func t_levels() -> void:
	var lv: Array = gm.get("LEVELS")
	check("four_maps", lv.size() == 4 and lv[0]["scene"] == FOREST and lv[1]["scene"] == DESERT and lv[2]["scene"] == SWAMP
		and lv[3]["scene"] == "res://levels/mountain/mountain_region.tscn")
	check("boss_belongs_to_map", int(gm.call("_index_of_scene", FOREST_BOSS)) == 0 and int(gm.call("_index_of_scene", DESERT_BOSS)) == 1
		and int(gm.call("_index_of_scene", "res://levels/mountain/mountain_boss.tscn")) == 3)
	check("caves_belong_to_mountain", int(gm.call("_index_of_scene", "res://levels/mountain/mountain_caves.tscn")) == 3)
	gm.call("complete_level", 0)
	check("forest_done_opens_desert", gm.call("is_level_unlocked", 1) and not gm.call("is_level_unlocked", 2)
		and not gm.call("is_level_unlocked", 3))
	gm.call("complete_level", 1)
	# Đầm lầy chưa có boss → Núi mở cùng lúc với Đầm lầy
	check("desert_done_opens_swamp_and_mountain", gm.call("is_level_unlocked", 2) and gm.call("is_level_unlocked", 3))
	gm.call("reset_progress")


func t_swamp_fall_and_death() -> void:
	sm.call("set_value", "resume", "checkpoint", null)
	var lv := await open_level(SWAMP, 2)
	var p := lv.get("player") as CharacterBody3D
	var enc := lv.get_node("Gameplay/RaftStage/RaftEncounter")
	check("swamp_starts_on_raft", not bool(enc.get("done")) and p.global_position.z > 400.0, "pos=%s" % p.global_position)
	enc.call("finish_silently")
	var cp := lv.find_child("Tram_BenCo_A", true, false) as Node3D
	p.global_position = cp.global_position + Vector3(0, 0.5, 0.6)
	await frames(30)
	var r: Variant = sm.call("get_value", "resume", "checkpoint", null)
	check("checkpoint_saved", r is Array and r[0] == SWAMP and r[1] == "Tram_BenCo_A", str(r))
	p.get_node("Health").call("damage", 30.0, p.global_position + Vector3(1, 0, 0))
	await frames(70)
	var hp0 := hp_of(lv)
	# rơi xuống hồ ①
	p.global_position = Vector3(70, 1.0, 330)
	p.velocity = Vector3.ZERO
	var dark := false
	for i in 240:
		await physics_frame
		var sf := get_root().get_node_or_null("ScreenFade")
		dark = dark or (sf != null and (sf.get("_rect") as ColorRect).color.a > 0.9)
	# 12/2026: rơi → màn tối dần (chuyển cảnh) rồi mới về checkpoint, sáng lại
	check("fall_back_to_checkpoint", dark and current_scene == lv and p.visible and p.global_position.distance_to(cp.global_position) < 4.0, "pos=%s" % p.global_position)
	check("fall_keeps_hp", hp_of(lv) == hp0 and hp0 < 100, "hp %d → %d" % [hp0, hp_of(lv)])
	# hết máu → giữ điểm lưu, trạng thái vật / rương của map và nguyên liệu đã nhặt (chơi tiếp từ checkpoint)
	sm.call("set_value", "progress_world", "cleared_nodes", [SWAMP + "::/root/Swamp/X", FOREST + "::/root/ForestV2/Y"])
	sm.call("set_value", "progress_chests", "opened", [SWAMP + "::/root/Swamp/Chest"])
	var amber0 := AmberPickup.total
	var scale0 := GameMaterials.count(GameMaterials.SWAMP_SCALE)
	AmberPickup.total += 7
	GameMaterials.add(GameMaterials.SWAMP_SCALE, 4)
	p.get_node("Health").call("damage", 999.0, p.global_position + Vector3(1, 0, 0))
	# 12/2026: hết máu → Foxy gục ngã (state dead) → màn tối → về Menu chính (không hồi sinh tại checkpoint)
	await frames(60)
	check("death_plays_dead_anim", current_scene == lv and p.visible and str(p.get("fsm").get("current_state").name).to_lower() == "dead")
	var lv2 := await wait_new_scene(lv, 15.0)
	check("death_goes_to_menu", lv2 != null and lv2.scene_file_path == "res://ui/title/title_screen.tscn" and not is_instance_valid(lv))
	check("death_keeps_resume", sm.call("get_value", "resume", "checkpoint", null) == [SWAMP, "Tram_BenCo_A"])
	var cl: Array = sm.call("get_value", "progress_world", "cleared_nodes", [])
	check("death_keeps_map_state", cl.has(SWAMP + "::/root/Swamp/X") and cl.has(FOREST + "::/root/ForestV2/Y"), str(cl))
	check("death_keeps_map_chests", (sm.call("get_value", "progress_chests", "opened", []) as Array).size() == 1)
	check("death_keeps_materials", AmberPickup.total == amber0 + 7 and GameMaterials.count(GameMaterials.SWAMP_SCALE) == scale0 + 4, "%d → %d" % [amber0, AmberPickup.total])
	sm.call("set_value", "progress_chests", "opened", [])
	sm.call("set_value", "progress_world", "cleared_nodes", [])


func t_swamp_resume() -> void:
	sm.call("set_value", "resume", "checkpoint", [SWAMP, "Tram_RungDuoc"])
	var lv := await open_level(SWAMP, 2)
	await frames(240)
	var p := lv.get("player") as Node3D
	var cp := lv.find_child("Tram_RungDuoc", true, false) as Node3D
	var enc := lv.get_node("Gameplay/RaftStage/RaftEncounter")
	check("resume_at_checkpoint", p.global_position.distance_to(cp.global_position) < 4.0, "pos=%s cp=%s" % [p.global_position, cp.global_position])
	check("resume_raft_skipped", bool(enc.get("done")) and not bool(enc.get("running")))
	check("resume_progress_rebuilt", bool(lv.get_node("Gameplay/Props/Seal_1").get("taken")) and bool(lv.get_node("Gameplay/Puzzles/Gate_BaiBun").get("is_open"))
		and int(lv.get_node("Gameplay/Lakes/Ho_RungDuoc").get("index")) == 2)
	check("resume_seal_on_face", int(lv.get_node("Gameplay/Puzzles/SealFace").call("placed_count")) == 1)


func t_forest_boss_death() -> void:
	sm.call("set_value", "resume", "checkpoint", [FOREST, "Checkpoint07"])
	var lv := await open_level(FOREST_BOSS, 0)
	var p := lv.get("player") as Node3D
	p.get_node("Health").call("damage", 999.0, p.global_position + Vector3(1, 0, 0))
	var fl := await wait_new_scene(lv, 20.0)
	check("boss_death_goes_to_menu", fl != null and fl.scene_file_path == "res://ui/title/title_screen.tscn")
	var r: Variant = sm.call("get_value", "resume", "checkpoint", null)
	check("boss_death_keeps_resume", r is Array and r[1] == "Checkpoint07", str(r))


func t_desert_complete() -> void:
	sm.call("set_value", "resume", "checkpoint", [DESERT, "X"])
	sm.call("set_value", "progress_world", "cleared_nodes", [DESERT + "::/root/DesertRegionV3/A", DESERT_BOSS + "::/root/PyramidBossRoom/B", FOREST + "::/root/ForestV2/Y"])
	sm.call("set_value", "progress_chests", "opened", [DESERT_BOSS + "::/root/PyramidBossRoom/VictoryChest", FOREST + "::/root/ForestV2/C"])
	var lv := await open_level(DESERT_BOSS, 1)
	var done := [false]
	lv.connect("level_completed", func() -> void: done[0] = true)
	var ctrl := lv.get_node("PyramidBossRoomController")
	ctrl.call("_on_boss_died", null)
	await frames(30)
	# 12/2026: mở nắp quan tài → nhặt Súng → hoàn thành map
	var reward := ctrl.get("reward") as Node
	reward.call("open")
	await frames(70)
	var p := lv.get("player") as CharacterBody3D
	var pk := reward.get("pickup") as Node3D
	p.global_position = pk.global_position + Vector3(0, 0.3, 0)
	for i in 400:
		await physics_frame
		if done[0]:
			break
	check("pharaoh_reward_completes_desert", done[0] and current_scene == lv, "scene=%s" % current_scene)
	check("desert_complete_opens_swamp", gm.call("is_level_completed", 1) and gm.call("is_level_unlocked", 2))
	# xong map → khiêu chiến lại là chơi lại từ đầu: xóa trạng thái map + màn boss, giữ map khác
	var cl: Array = sm.call("get_value", "progress_world", "cleared_nodes", [])
	var ch: Array = sm.call("get_value", "progress_chests", "opened", [])
	check("complete_resets_map_and_boss", cl.size() == 1 and str(cl[0]).begins_with(FOREST) and ch.size() == 1 and str(ch[0]).begins_with(FOREST)
		and sm.call("get_value", "resume", "checkpoint", null) == null, "%s %s" % [cl, ch])
