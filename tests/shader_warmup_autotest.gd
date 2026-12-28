extends SceneTree

## Vẽ trước shader khi vào màn (ShaderWarmup + Level.warmup_shaders):
## - Vào màn (current_scene): màn tải (LoadingScreen) hiện ngay và được giữ, game tạm dừng, camera vẽ trước đặt cao
##   trên màn; xong → thả màn tải (chạy tới 100% rồi mờ đi), game chạy tiếp, camera về camera của Foxy, node
##   ShaderWarmup bị gỡ.
## - Gom được vật liệu của màn (kể cả node đang ẩn) và hằng số script; giữ vật liệu theo nhóm map.
## - Autotest không bật meta "warmup_test" thì không vẽ trước (test khác không đổi).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/shader_warmup_autotest.gd

const LEVEL := "res://levels/forest/forest_boss.tscn"
var _fails := 0


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var sm := root.get_node_or_null("SaveManager")
	if sm:
		sm.call("set_value", "resume", "checkpoint", null)

	# ---- không có meta → không vẽ trước
	change_scene_to_file(LEVEL)
	await frames(3)
	check("no_meta_no_warmup", not ShaderWarmup.is_running() and current_scene.get_node_or_null("ShaderWarmup") == null)

	# ---- có meta → vẽ trước khi vào màn
	set_meta("warmup_test", true)
	change_scene_to_file(LEVEL)
	await frames(2)
	var gm := root.get_node("GameManager")
	var lv := current_scene
	var ls: LoadingScreen = gm.call("current_loading_screen")
	check("warming", ShaderWarmup.is_running() and lv.get_node_or_null("ShaderWarmup") != null)
	check("paused_while_warming", paused)
	check("loading_screen_shown", ls != null and int(gm.call("loading_hold_count")) > 0 and ls.get_fade_alpha() > 0.99)
	var cam := root.get_viewport().get_camera_3d()
	check("warm_camera_current", cam != null and cam.name == "WarmCamera" and cam.global_position.y > 1000.0)
	var waited := 0
	while ShaderWarmup.is_running() and waited < 3000:
		await process_frame
		waited += 1
	check("warm_finished", not ShaderWarmup.is_running(), "%d frames" % waited)
	await frames(2)
	var stats := ShaderWarmup.last_stats
	check("collected_items", int(stats.get("items", 0)) > 20, str(stats))
	check("unpaused_after", not paused)
	check("warm_node_removed", lv.get_node_or_null("ShaderWarmup") == null)
	var p := lv.get("player") as Node
	var pcam := root.get_viewport().get_camera_3d()
	check("camera_back_to_player", pcam != null and p != null and p.is_ancestor_of(pcam), str(pcam))
	check("loading_released", int(gm.call("loading_hold_count")) == 0)
	check("progress_full", not bool(gm.call("is_loading_open")) or float(gm.call("loading_progress")) > 0.99)
	var t0 := Time.get_ticks_msec()
	while bool(gm.call("is_loading_open")) and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
	check("loading_closed", not bool(gm.call("is_loading_open")), "%d ms" % (Time.get_ticks_msec() - t0))
	check("kept_for_map", ShaderWarmup._keep_group != "" and ShaderWarmup._keep.has(LEVEL), ShaderWarmup._keep_group)

	# ---- vật đang ẩn vẫn được gom: thêm một node ẩn với vật liệu riêng rồi vẽ lại
	var hidden := MeshInstance3D.new()
	hidden.mesh = BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	hidden.material_override = mat
	hidden.visible = false
	lv.add_child(hidden)
	var w := ShaderWarmup.new()
	lv.add_child(w)
	w._collect(lv)
	var found := false
	for it: Dictionary in w._items:
		if it.get("mat") == mat:
			found = true
	check("hidden_node_collected", found)
	w.free()

	# ---- vật liệu vẽ đè chỉ khác màu (thanh máu từng quái) → 1 mục
	var bars := Node3D.new()
	lv.add_child(bars)
	var bar_mats: Array[StandardMaterial3D] = []
	for k in 5:
		var bmi := MeshInstance3D.new()
		bmi.mesh = QuadMesh.new()
		var bm := StandardMaterial3D.new()
		bm.no_depth_test = true
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		bm.albedo_color = Color(0.2 * k, 1.0, 0.0)
		bmi.material_override = bm
		bar_mats.append(bm)
		bars.add_child(bmi)
	var w2 := ShaderWarmup.new()
	lv.add_child(w2)
	w2._collect(bars)
	var nd := 0
	for it: Dictionary in w2._items:
		if it.get("mat") in bar_mats:
			nd += 1
	check("no_depth_deduped", nd == 1, "%d mục" % nd)
	w2.free()
	bars.free()

	# ---- split mặc định: phần còn lại KHÔNG vẽ dần trong lúc chơi (mỗi lần biên dịch khựng ~140 ms trên điện thoại)
	check("split_background_off_by_default", not ShaderWarmup.opt_background)
	var lv_nobg := Node3D.new()
	lv.add_child(lv_nobg)
	var nb_mi := MeshInstance3D.new()
	nb_mi.mesh = BoxMesh.new()
	var nb_m := StandardMaterial3D.new()
	nb_m.albedo_color = Color(0.3, 0.6, 0.9)
	nb_mi.material_override = nb_m
	lv_nobg.add_child(nb_mi)
	await ShaderWarmup.warm(lv_nobg, Callable(), "", true)
	await frames(2)
	check("split_no_background_node", lv_nobg.get_node_or_null("ShaderWarmup") == null)
	lv_nobg.free()

	# ---- split (điện thoại): màn tải chỉ chờ phần cần ngay, phần còn lại vẽ dần SAU khi màn tải đóng (khi bật)
	set_meta("warmup_split_test", true)
	gm.call("open_loading", 0.0, LEVEL)
	var sw := ShaderWarmup.new()
	sw.name = "SplitWarm"
	sw.process_mode = Node.PROCESS_MODE_ALWAYS
	lv.add_child(sw)
	var sp_n: int = await sw._run(lv, Callable(), "", true)
	var later_n := sw._later.size()
	# hiệu ứng chiêu của Foxy (entities/player_3d/) vẫn vẽ ở màn tải (opt_player_now) – phần còn lại phải nhỏ
	var sp_player := int(sw.last_stats.get("player_now", 0))
	check("split_blocking_small", sp_n - sp_player < later_n and later_n > 20, "chờ %d (Foxy %d) / làm dần %d" % [sp_n, sp_player, later_n])
	var later_player := sw._later.filter(func(it: Dictionary) -> bool: return bool(it.get("player", false))).size()
	check("split_player_effects_now", sp_player > 20 and later_player == 0, "Foxy ở màn tải %d · còn chờ %d" % [sp_player, later_player])
	check("split_camera_back", root.get_viewport().get_camera_3d() != null and root.get_viewport().get_camera_3d().name != "WarmCamera")
	check("split_no_2d_layer_left", sw.find_children("*", "CanvasLayer", true, false).is_empty())
	sw._background()
	await frames(10)
	check("split_waits_loading_screen", int(ShaderWarmup.bg_stats.get("done", 0)) == 0, str(ShaderWarmup.bg_stats))
	# thêm vật vào phần vẽ dần đang chạy (bản mờ vật che dựng sau màn tải)
	var extra := MeshInstance3D.new()
	extra.mesh = BoxMesh.new()
	var em := StandardMaterial3D.new()
	em.rim_enabled = true
	em.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	extra.material_override = em
	extra.visible = false
	lv.add_child(extra)
	var enq := ShaderWarmup.enqueue(extra)
	later_n = sw._later.size()
	check("enqueue_adds_to_background", enq and sw._later.back().get("mat") == em, str(later_n))
	gm.call("release_loading")
	var t1 := Time.get_ticks_msec()
	while is_instance_valid(sw) and Time.get_ticks_msec() - t1 < 60000:
		await process_frame
	check("split_background_done", not is_instance_valid(sw) and int(ShaderWarmup.bg_stats.get("done", 0)) == later_n, str(ShaderWarmup.bg_stats))
	check("split_not_running_flag", not ShaderWarmup.is_running())
	set_meta("warmup_split_test", null)
	set_meta("warmup_test", null)
	print("RESULT %s (%d fail)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(0 if _fails == 0 else 1)
