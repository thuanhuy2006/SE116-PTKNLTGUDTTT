extends SceneTree

## "Chơi tiếp" một màn: hết máu / thoát ra rồi vào lại → đứng ở checkpoint gần nhất của ĐÚNG màn đó, quái đã hạ và
## vật phẩm đã lấy không quay lại, nguyên liệu giữ nguyên. Đi đường thật: GameManager.start_level → chết → Menu →
## start_level lần nữa.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/continue_progress_autotest.gd
## (ghi vào user://save.cfg – test tự trả lại save cũ lúc xong)

const FOREST := "res://levels/forest/forest.tscn"
const SWAMP := "res://levels/swamp/swamp.tscn"

## Số mục phải chạy đủ (lỗi script giữa chừng làm bỏ mục → không được coi là đạt)
const EXPECTED := 18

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
	await _forest()
	await _swamp()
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


func _forest() -> void:
	var lv := await play(0)
	var arena: Node
	for a in lv.find_children("*", "Area3D", true, false):
		if "lock_gates" in a and not (a.get("lock_gates") as Array).is_empty():
			arena = a
	var arena_path := lv.get_path_to(arena)
	var cp := await touch(lv, "Checkpoint03")
	kill(lv, "Gameplay/Z1_BiaRung/Rabbit1")
	# vật phẩm đặt sẵn
	var item := lv.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return "match_map" in n)[0] as Node3D
	var item_path := lv.get_path_to(item)
	(lv.get("player") as Node3D).global_position = item.global_position
	await frames(60)
	check("item_taken", lv.get_node_or_null(item_path) == null or item.is_queued_for_deletion() or not item.visible)
	var amber := amber_total()
	# đấu trường đánh dở: hạ 1 con của đợt 1
	var w0 := arena.get_children().filter(func(c: Node) -> bool: return c.name.begins_with("Wave"))[0] as Node
	var foes := w0.get_children().filter(func(c: Node) -> bool: return c.has_method("spawn_in"))
	var w0_path := lv.get_path_to(w0)
	var foe_path := lv.get_path_to(foes[0])
	var foe2_path := lv.get_path_to(foes[1])
	(foes[0] as Node).call("_die", Vector3.FORWARD)
	await frames(5)
	await die(lv)
	lv = await play(0)
	check("death_back_to_checkpoint", at(lv).distance_to(cp) < 4.0, "pos=%s cp=%s" % [at(lv), cp])
	check("death_enemy_stays_dead", not alive(lv, "Gameplay/Z1_BiaRung/Rabbit1"))
	check("death_other_enemy_still_there", alive(lv, "Gameplay/Z1_BiaRung/Rabbit2"))
	check("death_item_stays_taken", lv.get_node_or_null(item_path) == null)
	check("death_keeps_materials", amber_total() >= amber and amber > 0, "%d → %d" % [amber, amber_total()])
	check("death_arena_foe_stays_dead", not alive(lv, foe_path) and alive(lv, foe2_path))
	# đợt 1 đã hạ hết trước khi chết → bước vào là sang đợt 2, không kẹt
	for e in lv.get_node(w0_path).get_children():
		if e.has_method("spawn_in") and not bool(e.call("is_dead")):
			e.call("_die", Vector3.FORWARD)
	await frames(5)
	gm.call("exit_to_title")
	await frames(30)
	lv = await play(0)
	arena = lv.get_node(arena_path)
	(lv.get("player") as Node3D).global_position = (arena as Node3D).global_position + Vector3(0, 0.5, 0)
	await frames(150)
	check("arena_continues_next_wave", bool(arena.get("running")) and int(arena.get("wave")) >= 1 and int(arena.call("remaining")) > 0, "wave=%s còn=%s" % [arena.get("wave"), arena.call("remaining")])
	await touch(lv, "Checkpoint03")
	gm.call("exit_to_title")
	await frames(30)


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
	gm.call("exit_to_title")
	await frames(30)
	lv = await play(0)
	var fcp := (lv.find_child("Checkpoint03", true, false) as Node3D).global_position
	check("each_map_keeps_own_checkpoint", at(lv).distance_to(fcp) < 4.0, "pos=%s cp=%s" % [at(lv), fcp])
	# hoàn thành map → chơi lại từ đầu
	lv.call("_on_goal_reached")
	await frames(5)
	lv = await play(0)
	check("completed_map_restarts", at(lv).distance_to(fcp) > 10.0 and alive(lv, "Gameplay/Z1_BiaRung/Rabbit1"), "pos=%s" % at(lv))
	var keep := sm.call("checkpoint_of", SWAMP) as Array if sm.has_method("checkpoint_of") else []
	check("completing_keeps_other_map", keep.size() == 2 and keep[1] == "Tram_BaiBun", str(keep))
