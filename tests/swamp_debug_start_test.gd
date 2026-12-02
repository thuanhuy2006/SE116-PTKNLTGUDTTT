extends SceneTree
# Kiểm tra tùy chọn test "Bắt đầu ở" của map Đầm lầy (`Gameplay/DebugStart` – SwampDebugStart): mỗi lựa chọn đưa Foxy
# tới đúng chỗ, trạng thái trước đó đã xong (kể cả trận bè mở màn), câu đố ở chỗ đó còn nguyên để test. "Không" = bắt đầu trên bè.
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/swamp_debug_start_test.gd

var fails := 0


func _initialize() -> void:
	for opt in range(0, 9):
		await _case(opt)
	print("DONE fails=", fails)
	quit()


func check(name: String, ok: bool, info := "") -> void:
	print("CHECK ", name, " ", "PASS" if ok else "FAIL", "  ", info)
	if not ok:
		fails += 1


func _case(opt: int) -> void:
	var lvl: Node3D = load("res://levels/swamp/swamp.tscn").instantiate()
	lvl.get_node("Gameplay/DebugStart").set("start_at", opt)
	get_root().add_child(lvl)
	var p: CharacterBody3D = lvl.get("player")
	p.set("camera_focus_enabled", false)
	for i in 120:
		await physics_frame
	var pos := p.global_position
	var lk := func(n: String) -> int: return int(lvl.get_node("Gameplay/Lakes/" + n).get("index"))
	var gate := func(n: String) -> bool: return bool(lvl.get_node("Gameplay/Puzzles/" + n).get("is_open"))
	var wave := func(n: String) -> Node: return lvl.get_node("Gameplay/Waves/" + n)
	var cpc := func(n: String) -> bool: return bool(lvl.get_node("Gameplay/Checkpoints/" + n).call("is_current"))
	var alive := p.visible and int(p.get_node("Health").get("hp")) > 0
	match opt:
		0:
			var rs := lvl.get_node("Gameplay/RaftStage") as Node3D
			check("0_default_on_raft", alive and Vector2(pos.x, pos.z).distance_to(Vector2(rs.global_position.x, rs.global_position.z)) < 6.0 and pos.y > rs.global_position.y + 0.3, "pos=%s" % pos)
			check("0_raft_fight_pending", not bool(lvl.get_node("Gameplay/RaftStage/RaftEncounter").get("done")))
		1:
			var boat := lvl.get_node("Gameplay/Floating/Boat_XacThuyen") as Node3D
			check("1_baibun_dock", alive and cpc.call("Tram_BaiBun") and gate.call("Gate_BenCo") and Vector2(boat.global_position.x, boat.global_position.z).distance_to(Vector2(186.8, 332)) < 1.5 and lk.call("Ho_BaiBun") == 2, "pos=%s boat=%s" % [pos, boat.global_position])
			check("1_wave1_ready", not bool(wave.call("Wave_BaiBun_1").get("done")))
		2:
			check("2_chao_rim", alive and lk.call("Ho_BaiBun") == 1 and pos.y > 2.0 and Vector2(pos.x, pos.z).distance_to(Vector2(221.6, 316)) < 3.0 and bool(wave.call("Wave_BaiBun_1").get("done")), "pos=%s" % pos)
			check("2_drains_closed", not bool(lvl.get_node("Gameplay/Puzzles/DrainSet").get("is_on")))
		3:
			check("3_chao_floor", alive and lk.call("Ho_BaiBun") == 0 and bool(lvl.get_node("Gameplay/Puzzles/DrainSet").get("is_on")) and pos.y < 1.5, "pos=%s" % pos)
			check("3_crocs_coming", not bool(wave.call("Wave_CaSau").get("done")))
		4:
			check("4_rungduoc", alive and cpc.call("Tram_RungDuoc") and gate.call("Gate_BaiBun") and lk.call("Ho_RungDuoc") == 2, "pos=%s" % pos)
			check("4_seal1", bool(lvl.get_node("Gameplay/Props/Seal_1").get("taken")))
		5:
			check("5_pit_floor", alive and Vector2(pos.x, pos.z).distance_to(Vector2(219, 197.5)) < 3.0 and pos.y < -9.0 and bool(wave.call("Wave_RungDuoc_2").get("done")) and not bool(wave.call("Wave_RungDuoc_3").get("done")), "pos=%s" % pos)
			check("5_flood_ready", not bool(lvl.get_node("Gameplay/Puzzles/FloodRun").get("escaping")) and lk.call("Ho_LongHo") == 0)
		6:
			check("6_lily", alive and cpc.call("Checkpoint_01") and gate.call("Gate_RungDuoc") and bool(lvl.get_node("Gameplay/Puzzles/FloodRun").get("done")) and pos.y > 4.0, "pos=%s" % pos)
			check("6_barrier_open", not bool(lvl.get_node("Gameplay/Puzzles/RootBarriers/Roots_DongBac").get("is_open")) and bool(lvl.get_node("Gameplay/Puzzles/RootBarriers/Roots_Thoat").get("is_open")) and not bool(lvl.get_node("Gameplay/Puzzles/RootBarriers/Roots_Bac_Tay").get("is_open")))
			var pad := lvl.get_node("Gameplay/Floating/Pad_1_1") as Node3D
			check("6_pads_up", pad.visible and bool(pad.get("_released")), "pad=%s" % pad.global_position)
		7:
			check("7_daoto", alive and cpc.call("Tram_DaoTo") and pos.y > 0.0, "pos=%s" % pos)
			check("7_tide_idle", str(lvl.get_node("Gameplay/Puzzles/TideTree").get("phase")) == "idle")
		8:
			var land := lvl.get_node("Gameplay/RaftLanding")
			check("8_benco_skip_raft", alive and cpc.call("Tram_BenCo_A") and bool(lvl.get_node("Gameplay/RaftStage/RaftEncounter").get("done")) and bool(land.get("arrived")) and pos.y > 4.0 and lk.call("Ho_BenCo") == 1 and not bool(wave.call("Wave_BenCo_1").get("done")), "pos=%s" % pos)
	if opt > 0:
		check("%d_raft_done" % opt, bool(lvl.get_node("Gameplay/RaftStage/RaftEncounter").get("done")) and not bool(lvl.get_node("Gameplay/RaftStage/RaftEncounter").get("running")))
	lvl.queue_free()
	for i in 10:
		await physics_frame
