extends SceneTree

## Màn tải (LoadingScreen, ui/loading/):
## 1. Bản đồ thế giới → màn (GameManager.start_level): màn tải hiện ngay, nạp màn chạy nền (màn cũ chưa đổi), bấm vào
##    màn lần 2 trong lúc tải bị bỏ qua, đổi màn → Level giữ màn tải trong lúc vẽ trước shader (game tạm dừng) → xong
##    thì màn tải chạy tới 100%, mờ đi, tự xóa; game chạy tiếp.
## 2. Cổng (RegionTravel) map → màn boss lần đầu: màn tải che suốt chuyến, màn boss vẽ trước shader rồi mới hiện.
## 3. Quay lại map đang giữ trong bộ nhớ (không nạp, không vẽ trước): màn tải vẫn hiện rồi đóng; đúng màn cũ.
## 4. Phím / chuột bị nuốt lúc màn tải đang hiện.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/loading_screen_autotest.gd
## Lưu ý: ghi SaveManager (progress/started, điểm lưu) – sao lưu user://save.cfg trước.

const FOREST := "res://levels/forest/forest_night.tscn"
const BOSS := "res://levels/forest/forest_boss.tscn"
var _fails := 0


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


## Chốt an toàn: lỗi script giữa chừng làm _run dừng mà không quit → thoát sau 6 phút thật
func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 360000:
		print("RESULT FAIL (quá giờ – test bị kẹt)")
		quit(1)
	return false


func frames(n: int) -> void:
	for i in n:
		await process_frame


## Chờ tới khi cond() đúng, tối đa ms thật (để test không treo nếu điều kiện không bao giờ đúng)
func until(cond: Callable, ms := 30000) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > ms:
			return false
		await process_frame
	return true


func _run() -> void:
	set_meta("warmup_test", true)
	set_meta("loading_test", true)   # nạp màn chạy nền như khi chơi thật
	var gm := root.get_node("GameManager")
	var sm := root.get_node_or_null("SaveManager")
	if sm:
		sm.call("set_value", "resume", "checkpoint", null)

	# ---- 0. Kiểm tra cấu trúc scene authored thụ động & dùng chung loading_bg.webp không logo
	var packed_ls := load("res://ui/loading/loading_screen.tscn") as PackedScene
	check("loading_scene_loads", packed_ls != null)
	if packed_ls != null:
		var preview := packed_ls.instantiate() as LoadingScreen
		root.add_child(preview)
		await frames(2)
		var bg_node := preview.get_node_or_null("Background") as TextureRect
		var leaves_node := preview.get_node_or_null("Leaves") as CPUParticles2D
		var motes_node := preview.get_node_or_null("Motes") as CPUParticles2D
		var pct_node := preview.get_node_or_null("Percent") as Label
		var bar_node := preview.get_node_or_null("Bar") as Control
		check("loading_authored_nodes", bg_node != null and leaves_node != null and motes_node != null and pct_node != null and bar_node != null)
		check("loading_default_backdrop_deduped", bg_node != null and bg_node.texture != null
			and bg_node.texture.resource_path == "res://assets/ui/loading/loading_bg.webp")
		preview.set_status_text("ĐANG TẢI VÙNG...")
		preview.set_progress(0.45)
		check("loading_passive_setters", pct_node.text == "ĐANG TẢI VÙNG... 45%" and is_equal_approx(float(bar_node.get("value")), 0.45), pct_node.text)
		var swap_tex := load("res://assets/backgrounds/level_select_bg.jpg") as Texture2D
		preview.set_backdrop_texture(swap_tex)
		check("loading_backdrop_override", bg_node.texture == swap_tex)
		preview.set_backdrop_texture(null)
		check("loading_backdrop_fallback", bg_node.texture != null and bg_node.texture.resource_path == "res://assets/ui/loading/loading_bg.webp")
		preview.apply_viewport_size(Vector2(1280.0, 720.0))
		check("loading_viewport_push", bg_node.pivot_offset.is_equal_approx(Vector2(640.0, 360.0)))
		preview.free()

	gm.call("go_to_level_select")
	await frames(5)
	var menu := current_scene
	var menu_id := menu.get_instance_id()

	# ---- 1. Bản đồ thế giới → map Rừng
	var ok: bool = gm.call("start_level", 0)
	check("start_level_ok", ok)
	await frames(1)
	var ls: LoadingScreen = gm.call("current_loading_screen")
	check("loading_opens_on_start", ls != null)
	check("menu_still_current_while_loading", current_scene == menu)
	check("second_start_ignored", not gm.call("start_level", 0))
	# 4. phím bị nuốt
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	await until(func() -> bool: return ls != null and is_instance_valid(ls) and ls.get_fade_alpha() > 0.99, 3000)
	root.push_input(ev)
	check("input_swallowed", root.is_input_handled())
	var saw_load_progress := [0.0]
	var got := await until(func() -> bool:
		if bool(gm.call("is_loading_open")):
			saw_load_progress[0] = maxf(saw_load_progress[0], float(gm.call("loading_progress")))
		return current_scene != null and current_scene.get_instance_id() != menu_id and current_scene is Level, 60000)
	check("scene_changed_to_forest", got and current_scene.scene_file_path == FOREST)
	check("load_progress_reported", saw_load_progress[0] >= float(gm.get("LOADING_LOAD_SHARE")) - 0.01, str(saw_load_progress[0]))
	await frames(2)
	check("warmup_holds_loading", ShaderWarmup.is_running() and bool(gm.call("is_loading_open")) and int(gm.call("loading_hold_count")) >= 1)
	check("paused_during_warmup", paused)
	got = await until(func() -> bool: return not bool(gm.call("is_loading_open")), 60000)
	check("loading_closed_after_warmup", got)
	check("unpaused_after", not paused)
	var forest := current_scene
	var fp := forest.get("player") as Node3D
	var cam := root.get_viewport().get_camera_3d()
	check("foxy_camera_current", cam != null and fp != null and fp.is_ancestor_of(cam), str(cam))

	# ---- 2. Cổng map → màn boss (đi 2 chiều để map được giữ lại)
	# Nạp động RegionTravel trong _run để tránh lỗi biên dịch SaveManager trước khi autoload sẵn sàng dưới --script
	var region_travel: Script = load("res://components/region_travel.gd")
	region_travel.call("go", fp, BOSS, "SpawnPoint", false)
	got = await until(func() -> bool: return bool(gm.call("is_loading_open")), 3000)
	check("loading_opens_on_travel", got)
	var covered := [true]
	got = await until(func() -> bool:
		# màn boss đã là current_scene mà vẽ trước chưa xong thì màn tải phải còn che
		var at_boss := current_scene != null and current_scene.scene_file_path == BOSS
		if at_boss and ShaderWarmup.is_running() and not bool(gm.call("is_loading_open")):
			covered[0] = false
		return at_boss and not bool(region_travel.get("busy")) and not ShaderWarmup.is_running(), 60000)
	check("arrived_boss", got)
	check("boss_covered_while_warming", covered[0])
	got = await until(func() -> bool: return not bool(gm.call("is_loading_open")), 10000)
	check("loading_closed_at_boss", got)
	var boss := current_scene
	var bp := boss.get("player") as Node3D
	var sp := boss.get("spawn_point") as Node3D
	check("foxy_at_spawn", bp != null and sp != null and bp.global_position.distance_to(sp.global_position) < 1.0)
	check("forest_kept", region_travel.call("kept_scene", FOREST) == forest)

	# ---- 3. Quay về map đang giữ (không nạp lại, không vẽ trước)
	region_travel.call("go", bp, FOREST, "Checkpoint05", false)
	got = await until(func() -> bool: return bool(gm.call("is_loading_open")), 3000)
	check("loading_opens_on_return", got)
	got = await until(func() -> bool: return current_scene == forest and not bool(region_travel.get("busy")), 10000)
	check("back_to_same_forest", got)
	check("no_warmup_on_kept", not ShaderWarmup.is_running())
	got = await until(func() -> bool: return not bool(gm.call("is_loading_open")), 10000)
	check("loading_closed_on_return", got)
	check("not_paused_after_return", not paused)

	region_travel.call("clear_kept")
	await frames(3)
	set_meta("warmup_test", null)
	set_meta("loading_test", null)
	print("RESULT %s (%d fail)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(0 if _fails == 0 else 1)
