extends SceneTree

## Lời thoại hai màn cuối khi chơi thật (current_scene): Đầm lầy (Lom, Gnome, chờ cắt cảnh Ấn, Gnome trao Búa) và
## Núi (Kiko, sang pha 2 Nộ đầy, lời kết → hoàn thành map).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/dialogue_story_autotest.gd
## Có cửa sổ + đối số `-- --shots=<thư mục>` thì chụp ảnh từng bước. GHI vào user://save.cfg (tự trả lại khi xong).

const SAVE := "user://save.cfg"
var _fails := 0
var _shots := ""


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	set_meta("dialogue_test", true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(n: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_shots, n])


func dm() -> Node:
	return root.get_node("DialogueManager")


func open_id() -> String:
	var b := root.get_node_or_null("DialogueBox")
	return str(dm().get("_current")) if b != null and b.call("is_open") else ""


## `fight`: hạ quái đang đánh trong lúc chờ (khung thoại hoãn tới khi đánh xong đợt)
func wait_open(id: String, max_frames := 900, fight := false) -> bool:
	for i in max_frames:
		if open_id() == id:
			return true
		if fight and i % 30 == 0 and not paused:
			for e in get_nodes_in_group("enemy"):
				if e is ForestEnemy and e.get("active") == true and not e.call("is_dead"):
					e.call("_die", Vector3.FORWARD)
		await process_frame
	return false


## Bấm qua hết khung đang mở
func skip_box() -> void:
	var id := open_id()
	for i in 60:
		if open_id() != id or id == "":
			return
		root.get_node("DialogueBox").call("_advance")
		await frames(2)


func flash(text: String) -> void:
	call_group("hud", "flash_message", text, 2.0)


func spirit_model() -> String:
	var sp: Variant = dm().get("_spirit")
	if not is_instance_valid(sp) or not is_instance_valid((sp as Node).get("_model")):
		return ""
	return ((sp as Node).get("_model") as Node).get_script().resource_path.get_file()


func enter(path: String) -> Node3D:
	change_scene_to_file(path)
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path and not paused:
			break
	var p := current_scene.get("player") as Node3D
	p.set("camera_focus_enabled", false)
	(p.get_node("Health") as Node).set("immune", true)
	return p


func _run() -> void:
	var backup := FileAccess.get_file_as_bytes(SAVE) if FileAccess.file_exists(SAVE) else PackedByteArray()
	var sm := root.get_node("SaveManager")
	sm.call("clear")
	check("key_names_pc", str(dm().call("key_text", "x {hammer}")) == "x [b]phím 4[/b]")
	load("res://ui/touch/touch_host.gd").set("force", 1)
	check("key_names_touch", str(dm().call("key_text", "x {hammer}")) == "x [b]nút Búa[/b]")
	load("res://ui/touch/touch_host.gd").set("force", -1)
	await _forest_gift(sm)
	await _swamp()
	await _swamp_boss(sm)
	await _mountain()
	await _mountain_boss()
	if backup.is_empty():
		DirAccess.remove_absolute(SAVE)
	else:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(backup)
		f.close()
	print("DIALOGUE STORY: %s (%d fail)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(1 if _fails > 0 else 0)


## Boss Rừng dùng chung cảnh trao vũ khí (BossArena) – vẫn là Sylph trao Quạt
func _forest_gift(sm: Node) -> void:
	var p := await enter("res://levels/forest/forest_boss.tscn")
	var boss: Node = current_scene.find_children("*", "ElderrootBoss", true, false)[0]
	await frames(30)
	boss.emit_signal("defeated")
	check("forest_boss_down", await wait_open("forest.boss_down"))
	await skip_box()
	await frames(200)
	boss.emit_signal("vanished")
	check("forest_sylph_gift", await wait_open("forest.sylph_gift", 2400))
	await frames(60)
	check("forest_gift_is_sylph", spirit_model() == "sylph_model.gd", spirit_model())
	await skip_box()
	check("forest_fan_gift", await wait_open("forest.fan_gift", 1500))
	check("forest_fan_in_hand", str(p.get("current_weapon")) == "Fan" and bool(sm.call("get_value", "progress", "weapon_fan", false)))
	await skip_box()


func _swamp() -> void:
	var p := await enter("res://levels/swamp/swamp.tscn")
	check("swamp_arrive", await wait_open("swamp.arrive"))
	var enc := current_scene.get_node("Gameplay/RaftStage/RaftEncounter")
	await frames(500)   # đọc lâu: trận bè không được bắt đầu sau lưng khung thoại
	check("swamp_raft_waits_for_dialogue", enc.get("running") == false)
	await shot("s1_lom")
	await skip_box()
	for i in 900:
		if enc.get("running") == true:
			break
		await process_frame
	check("swamp_raft_starts_after", enc.get("running") == true)
	enc.call("finish_silently")
	await frames(10)
	flash("Đặt chân lên Bến Cổ!")
	check("swamp_gnome_meet", await wait_open("swamp.gnome_meet"))
	await frames(90)
	check("swamp_gnome_model", spirit_model() == "gnome_model.gd", spirit_model())
	await shot("s2_gnome")
	await skip_box()
	check("swamp_gnome_restore", is_equal_approx(float(dm().call("restore_of", "gnome")), 0.1))
	p.global_position = (current_scene.get_node("Gameplay/Trams/Pillar_BenCo_A") as Node3D).global_position + Vector3(-2, 0.5, 3)
	check("swamp_pillar", await wait_open("swamp.pillar", 2000, true))
	await shot("s3_pillar")
	await skip_box()
	# cắt cảnh Ấn đang dừng game → lời thoại chờ xong mới mở, dòng HUD vẫn hiện
	paused = true
	flash("Ấn đã vào mặt tượng đá (1 / 3)")
	await frames(60)
	check("seal_dialogue_waits_for_cutscene", open_id() == "")
	paused = false
	check("seal_dialogue_after_cutscene", await wait_open("swamp.seal_1", 900, true))
	await skip_box()
	check("game_resumes", not paused)


func _swamp_boss(sm: Node) -> void:
	var p := await enter("res://levels/swamp/swamp_boss.tscn")
	var arena := current_scene.get_node("Gameplay/BossArena")
	var boss := current_scene.get_node("Gameplay/MireSovereign") as Node3D
	boss.set("_intro_done", true)
	p.global_position = Vector3(0, 0.5, 10)
	for i in 120:
		if arena.get("fighting") == true:
			break
		await physics_frame
	check("swamp_boss_started", arena.get("fighting") == true)
	await frames(60)
	boss.call("_die")
	check("swamp_boss_down", await wait_open("swamp.boss_down"))
	await skip_box()
	check("swamp_gnome_gift", await wait_open("swamp.gnome_gift", 2400))
	await frames(90)
	await shot("s4_gift")
	await skip_box()
	await frames(80)
	await shot("s5_gift_fx")
	check("swamp_hammer_gift", await wait_open("swamp.hammer_gift", 1500))
	await frames(60)
	await shot("s6_hammer")
	check("swamp_hammer_saved", bool(sm.call("get_value", "progress", "weapon_hammer", false)))
	check("swamp_hammer_in_hand", str(p.get("current_weapon")) == "Hammer", str(p.get("current_weapon")))
	await skip_box()
	await frames(120)
	check("swamp_life_core", current_scene.get_node_or_null("LifeCore") != null or current_scene.find_child("LifeCore", true, false) != null)


func _mountain() -> void:
	var p := await enter("res://levels/mountain/mountain_region.tscn")
	check("mountain_arrive", await wait_open("mountain.arrive"))
	await frames(100)
	await shot("m1_kiko")
	await skip_box()
	p.global_position = (current_scene.get_node("Gameplay/MainPuzzles/Seal1_Site") as Node3D).global_position + Vector3(1, 1, 7)
	check("mountain_seal_1_near", await wait_open("mountain.seal_1_near", 1800, true))
	await skip_box()
	# bia đá gợi ý → lời Kiko
	call_group("hud", "show_hint", "Chân Núi Thông Đá: Nhấn [4] cầm Búa.")
	for i in 900:   # có thể xếp sau vài lời mẹo quái
		if dm().call("seen", "mountain.hub_hammer"):
			break
		await process_frame
	check("mountain_hint_becomes_kiko", dm().call("seen", "mountain.hub_hammer"))
	await shot("m2_toast")


func _mountain_boss() -> void:
	var gm := root.get_node("GameManager")
	gm.set("current_level", 3)
	var p := await enter("res://levels/mountain/mountain_boss.tscn")
	check("mountain_boss_intro", await wait_open("mountain.boss_intro"))
	await frames(100)
	await shot("m3_vorath")
	await skip_box()
	var boss: Node = current_scene.find_children("*", "RedDragonBoss", true, false)[0]
	p.set("ultimate_charge", 0.0)
	boss.call("_begin_phase2")
	check("mountain_phase2", await wait_open("mountain.boss_phase2"))
	check("mountain_phase2_rage_full", p.call("is_ultimate_ready"))
	var seen := {}
	for i in 5:
		await frames(60)
		seen[spirit_model()] = true
		await shot("m4_phase2_%d" % i)
		root.get_node("DialogueBox").call("_advance")
		await frames(2)
		root.get_node("DialogueBox").call("_advance")
	check("spirit_changes_per_page", seen.has("sylph_model.gd") and seen.has("destina_model.gd") and seen.has("gnome_model.gd"), str(seen.keys()))
	await skip_box()
	boss.call("_die")
	check("mountain_ending", await wait_open("mountain.ending"))
	for i in 7:
		await frames(90)
		await shot("m5_ending_%d" % i)
		if i == 2:
			check("ignis_reborn_model", spirit_model() == "ignis_model.gd", spirit_model())
		root.get_node("DialogueBox").call("_advance")
		await frames(2)
		if open_id() != "":
			root.get_node("DialogueBox").call("_advance")
	await skip_box()
	await frames(30)
	check("mountain_completed", (gm.get("completed") as Array).has(3), str(gm.get("completed")))
