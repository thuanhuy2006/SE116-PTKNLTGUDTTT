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
	var lv := current_scene
	var ls := LoadingScreen.current()
	check("warming", ShaderWarmup.is_running() and lv.get_node_or_null("ShaderWarmup") != null)
	check("paused_while_warming", paused)
	check("loading_screen_shown", ls != null and ls.hold_count() > 0 and ls._root.modulate.a > 0.99)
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
	check("loading_released", ls == null or not is_instance_valid(ls) or ls.hold_count() == 0)
	check("progress_full", ls == null or not is_instance_valid(ls) or ls.progress() > 0.99)
	var t0 := Time.get_ticks_msec()
	while LoadingScreen.is_open() and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
	check("loading_closed", not LoadingScreen.is_open(), "%d ms" % (Time.get_ticks_msec() - t0))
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
	set_meta("warmup_test", null)
	print("RESULT %s (%d fail)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(0 if _fails == 0 else 1)
