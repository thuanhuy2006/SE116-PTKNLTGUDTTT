extends SceneTree

## Điều khiển cảm ứng bản điện thoại (ui/touch/ – TouchHost + TouchControls):
## - HudHost tạo TouchHost khi `TouchHost.wanted()` (test ép `TouchHost.force = 1`); HUD đổi bố cục (ẩn thanh vũ khí trái,
##   vòng ngày-đêm, sổ / cây kỹ năng; thanh boss lên trên). Không có nút Tương tác.
## - Joystick: chạm vùng trái + kéo → action left/right/up/down theo độ mạnh, Foxy chạy; nhấc ngón → về 0.
## - Nhiều ngón: giữ joystick + chạm nhảy cùng lúc.
## - Nút: nhảy, chém (giữ = touch_attack_held), 4 vũ khí, Nộ mờ khi chưa đầy, túi đồ, Cài đặt (dừng game → ẩn nút,
##   nhả mọi phím, bật lại giả lập chuột).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/touch_controls_autotest.gd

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


## Toạ độ canvas (như get_global_rect) → toạ độ cửa sổ (cửa sổ headless chỉ 64 × 64, sự kiện được phóng về canvas)
func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func touch(index: int, pos: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = win(pos)
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func drag(index: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = win(pos)
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func center_of(b: Control) -> Vector2:
	return b.get_global_rect().get_center()


func tap(b: Control, index := 3) -> void:
	touch(index, center_of(b), true)
	await frames(2)
	touch(index, center_of(b), false)
	await frames(2)


## Giữ nút chém `ms` mili giây (giờ game) rồi thả, theo dõi Foxy tới khi đứng yên: có quét vũ khí / vào tụ lực / ra
## đòn tụ lực không
func _press_attack(p: Node, b: Control, ms: int) -> Dictionary:
	var seen := {"slash": false, "hold": false, "knockup": false}
	var t := 0.0
	touch(4, center_of(b), true)
	var down := true
	while t < ms / 1000.0 + 1.2:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		if down and t >= ms / 1000.0:
			down = false
			touch(4, center_of(b), false)
		var st: Object = (p.get("fsm") as Object).get("current_state")
		var n := str(st.get("name")).to_lower()
		if n == "attack" and float(st.get("_elapsed")) > 0.0 and float(st.call("_t")) >= (st.get("_timing") as Vector4).z:
			seen["slash"] = true
		if n == "hold" or n == "knockup":
			seen[n] = true
	return seen


func _canvas_drag(canvas: Control, from_pos: Vector2, to_pos: Vector2) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = from_pos
	canvas.gui_input.emit(mb)
	await frames(1)
	var mm := InputEventMouseMotion.new()
	mm.position = to_pos
	mm.relative = to_pos - from_pos
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	canvas.gui_input.emit(mm)
	await frames(1)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = to_pos
	canvas.gui_input.emit(up)
	await frames(1)


func _run() -> void:
	var sm := root.get_node_or_null("SaveManager")
	if sm:
		sm.call("clear")
	var sm_script: Script = load("res://autoload/settings_manager.gd")
	sm_script.set("_mobile", 1)
	var touch_host_script: Script = load("res://ui/touch/touch_host.gd")
	touch_host_script.set("force", 0)
	check("not_wanted_on_desktop", not bool(touch_host_script.call("wanted")))
	touch_host_script.set("force", 1)
	change_scene_to_file(LEVEL)
	await frames(60)
	var lv := current_scene
	check("level_loaded", lv != null and lv.scene_file_path == LEVEL)
	var p := lv.get("player") as CharacterBody3D
	p.set("camera_focus_enabled", false)
	var host := lv.find_child("TouchHost", true, false)
	check("touch_host_created", host != null)
	if host == null:
		_finish()
		return
	var ctl := host.get("controls") as Control
	check("controls_in_hud_layer", ctl != null and ctl.get_parent() is CanvasLayer)
	check("controls_visible", ctl != null and ctl.is_visible_in_tree())
	check("no_interact_button", ctl.call("button", &"interact") == null)
	check("emulate_mouse_off_in_play", not Input.emulate_mouse_from_touch)
	check("foxy_touch_mode", p.get("touch_mode") == true and p.get("gun_mouse_aim_enabled") == false)

	# ---- bố cục HUD
	var hud := lv.find_child("GameHud", true, false) as Control
	if hud == null:
		hud = host.get("hud") as Control
	var wbar := hud.get_node("%WeaponBar") as Control
	check("weapon_bar_hidden", not wbar.visible)
	var boss := hud.get_node("%BossBar") as Control
	check("boss_bar_top", boss.position.y < hud.size.y * 0.3, "y=%.0f" % boss.position.y)
	var fb := host.get("feedback") as Control
	check("feedback_bag_hidden", fb != null and not (fb.get("bag") as Control).visible)
	var dn := ctl.call("button", &"time_switch") as Control
	check("day_night_hidden_outside_zone", dn != null and not dn.visible)
	var vp := ctl.size
	for id: StringName in [&"attack", &"skill_e", &"ultimate", &"jump", &"dash", &"weapon_sword", &"weapon_hammer", &"bag", &"settings"]:
		var b := ctl.call("button", id) as Control
		var r := b.get_global_rect() if b != null else Rect2()
		check("button_on_screen_%s" % id, b != null and Rect2(Vector2.ZERO, vp).encloses(r), str(r))

	# ---- joystick: chạm vùng trái, kéo sang phải
	var start := Vector2(vp.x * 0.18, vp.y * 0.72)
	touch(0, start, true)
	await frames(1)
	drag(0, start + Vector2(90, 0))
	await frames(2)
	check("stick_right_strength", Input.get_action_strength("right") > 0.6, "%.2f" % Input.get_action_strength("right"))
	check("stick_left_zero", Input.get_action_strength("left") < 0.01)
	var x0 := p.global_position.x
	await frames(30)
	check("foxy_runs_right", p.global_position.x - x0 > 1.0, "dx=%.2f" % (p.global_position.x - x0))
	# kéo ngón tay ra rất xa: đế đứng yên, chỉ núm chạm mép; kéo ngược lại thì đổi hướng ngay
	var stick := ctl.get("stick") as Control
	var base0: Vector2 = stick.call("base_center")
	drag(0, start + Vector2(420, 0))
	await frames(2)
	check("stick_base_fixed_while_dragging", (stick.call("base_center") as Vector2).distance_to(base0) < 0.5,
		"%s -> %s" % [base0, stick.call("base_center")])
	check("stick_full_right", Input.get_action_strength("right") > 0.99)
	drag(0, start + Vector2(-60, 0))
	await frames(2)
	check("stick_turns_back", Input.get_action_strength("left") > 0.3, "%.2f" % Input.get_action_strength("left"))
	drag(0, start + Vector2(90, 0))
	await frames(2)

	# ---- ngón thứ 2: nhảy trong lúc giữ joystick
	var jump := ctl.call("button", &"jump") as Control
	touch(1, center_of(jump), true)
	await frames(3)
	check("jump_while_moving", p.velocity.y > 1.0 and Input.get_action_strength("right") > 0.6, "vy=%.2f" % p.velocity.y)
	touch(1, center_of(jump), false)
	await frames(2)
	check("jump_released", not Input.is_action_pressed("jump"))
	touch(0, start + Vector2(90, 0), false)
	await frames(2)
	check("stick_release_zero", Input.get_action_strength("right") < 0.01 and Input.get_vector("left", "right", "up", "down") == Vector2.ZERO)
	await frames(60)

	# ---- chém: giữ nút = touch_attack_held, Foxy vào Attack
	var atk := ctl.call("button", &"attack") as Control
	touch(2, center_of(atk), true)
	await frames(3)
	check("attack_held_flag", p.get("touch_attack_held") == true and bool(p.call("is_hold_attack_input")))
	var fsm: Object = p.get("fsm")
	var st: Object = fsm.get("current_state") if fsm != null else null
	check("attack_state", st != null and str(st.get("name")).to_lower().contains("attack"), str(st.get("name")) if st else "")
	touch(2, center_of(atk), false)
	await frames(2)
	check("attack_released", p.get("touch_attack_held") == false and not Input.is_action_pressed("attack"))
	await frames(60)

	# ---- chạm nút chém cỡ ngón tay thật (0,1–0,3 s) luôn ra nhát chém, không rơi vào tụ lực; giữ lâu mới tụ lực
	for w: StringName in [&"Sword", &"Fan", &"Hammer"]:
		p.call("switch_weapon", w)
		await frames(20)
		for ms: int in [100, 200, 300]:
			p.set("passive_stacks", 20)
			var seen := await _press_attack(p, atk, ms)
			check("tap_%dms_%s_slashes" % [ms, w], seen["slash"] and not seen["hold"], str(seen))
			await frames(30)
	p.call("switch_weapon", &"Sword")
	await frames(20)
	p.set("passive_stacks", 20)
	var long := await _press_attack(p, atk, 1800)
	check("long_press_charges", long["hold"] and long["knockup"], str(long))
	await frames(90)

	# ---- mất tín hiệu nhấc ngón (trình duyệt nuốt) → lần chạm sau cùng số ngón vẫn ăn
	touch(2, center_of(atk), true)
	await frames(2)
	touch(2, center_of(jump), true)
	await frames(2)
	check("stale_touch_recovers", Input.is_action_pressed("jump") and not Input.is_action_pressed("attack"))
	touch(2, center_of(jump), false)
	await frames(90)

	# ---- chạm để qua lời thoại / lia camera (nút đang ẩn, chạm giả lập chuột), game chạy tiếp khi ngón CHƯA nhấc:
	# chuột trái giả không được kẹt ở trạng thái giữ – kẹt thì `attack` không bao giờ "vừa bấm" nữa, Foxy cứ tụ lực
	# (như trên điện thoại: chuột vẫn gán cho `attack` – máy tính không màn cảm ứng thì TouchHost đã gỡ)
	host.call("_restore_mouse_actions")
	ctl.set("mouse_as_touch", false)
	for round_i in 2:
		p.set("cinematic_lock", true)
		await frames(4)
		check("emulate_mouse_on_when_hidden_%d" % round_i, Input.emulate_mouse_from_touch and not ctl.visible)
		touch(0, vp * 0.5, true)
		await frames(2)
		check("hidden_tap_is_mouse_%d" % round_i, Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
		p.set("cinematic_lock", false)
		await frames(4)
		touch(0, vp * 0.5, false)
		await frames(4)
		check("attack_not_stuck_%d" % round_i, not Input.is_action_pressed("attack") and not p.call("is_attack_held")
			and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
		var after := await _press_attack(p, atk, 100)
		check("tap_slashes_after_resume_%d" % round_i, after["slash"] and not after["hold"], str(after))
		await frames(30)
	host.call("_strip_mouse_actions")
	ctl.set("mouse_as_touch", true)

	# ---- đổi vũ khí
	await tap(ctl.call("button", &"weapon_hammer") as Control)
	check("weapon_hammer", p.get("current_weapon") == &"Hammer", str(p.get("current_weapon")))
	await frames(2)
	check("hammer_button_active", (ctl.call("button", &"weapon_hammer") as Object).get("_active") == true)
	var sk := ctl.call("button", &"skill_e") as Object
	var ult_b := ctl.call("button", &"ultimate") as Object
	check("attack_icon_follows_weapon", (atk as Object).get("icon") == load("res://assets/ui/baked/skills/hammer_basic.webp"))
	check("skill_icons_follow_weapon", sk.get("icon") == load("res://assets/ui/baked/skills/hammer_e.webp")
		and ult_b.get("icon") == load("res://assets/ui/baked/skills/hammer_ult.webp"))
	p.call("set_passive", 0)
	await frames(2)
	check("skill_dimmed_without_passive", sk.get("_dimmed") == true and sk.get("_locked") == false)
	p.call("set_passive", 20)
	await frames(2)
	check("skill_lit_with_passive", sk.get("_dimmed") == false)
	await tap(ctl.call("button", &"weapon_sword") as Control)
	check("weapon_sword_back", p.get("current_weapon") == &"Sword")

	# ---- ẩn nút vũ khí chưa mở khóa (Story + Endless allowed_weapons), riêng edit layout vẫn hiện đủ
	var wf := ctl.call("button", &"weapon_fan") as Control
	var wg := ctl.call("button", &"weapon_gun") as Control
	var wh := ctl.call("button", &"weapon_hammer") as Control
	var ws := ctl.call("button", &"weapon_sword") as Control
	set_meta("skill_tree_test", true)
	await frames(2)
	check("unlearned_skills_locked", sk.get("_locked") == true and sk.get("_dimmed") == true and ult_b.get("_locked") == true)
	check("locked_weapons_hidden_story", ws.visible and not wf.visible and not wg.visible and not wh.visible)
	if sm != null:
		sm.call("set_value", "progress", "weapon_fan", true)
	await frames(2)
	check("unlocked_fan_shown_story", ws.visible and wf.visible and not wg.visible and not wh.visible)
	remove_meta("skill_tree_test")
	await frames(2)
	check("learned_skills_unlocked", sk.get("_locked") == false and ult_b.get("_locked") == false)
	if sm != null:
		sm.call("set_value", "progress", "weapon_fan", false)
	var typed_allowed: Array[StringName] = [&"Sword", &"Gun"]
	p.set("allowed_weapons", typed_allowed)
	await frames(2)
	check("endless_allowed_weapons_shown", ws.visible and not wf.visible and wg.visible and not wh.visible)
	var empty_allowed: Array[StringName] = []
	p.set("allowed_weapons", empty_allowed)
	await frames(2)
	check("all_weapons_restored", ws.visible and wf.visible and wg.visible and wh.visible)

	# ---- Nộ chưa đầy → nút mờ + vòng tiến độ
	p.set("ultimate_charge", 40.0)
	await frames(2)
	var ult := ctl.call("button", &"ultimate") as Object
	check("ult_dimmed", ult.get("_dimmed") == true and absf(float(ult.get("_progress")) - 0.4) < 0.01)

	# ---- giữ joystick rồi mở Cài đặt → nhả hết, ẩn nút, bật giả lập chuột
	touch(0, start, true)
	await frames(1)
	drag(0, start + Vector2(0, -90))
	await frames(2)
	check("stick_up_before_pause", Input.get_action_strength("up") > 0.6)
	await tap(ctl.call("button", &"settings") as Control)
	await frames(3)
	var opts := lv.get_node_or_null("OptionsLayer/OptionsScreen") as Control
	check("settings_opens_options", opts != null and opts.visible and paused)
	if opts == null:
		_finish()
		return
	check("controls_hidden_when_paused", not ctl.visible)
	check("released_on_pause", Input.get_action_strength("up") < 0.01)
	check("emulate_mouse_on_when_paused", Input.emulate_mouse_from_touch)
	touch(0, start, false)
	var opt_panel := opts.get("panel") as Node
	check("mobile_fullscreen_hidden", not (opt_panel.get("fullscreen") as Control).visible)
	check("mobile_keys_button_renamed", (opt_panel.get("keys_button") as Button).text == "Tùy chỉnh nút")
	check("ingame_menu_button_visible", (opt_panel.get("menu_button") as Control).visible)

	# ---- Tùy chỉnh vị trí & kích cỡ nút cảm ứng (kiểu MOBA / PUBGM)
	var atk_default_rect := atk.get_global_rect()
	var atk_default_center := atk_default_rect.get_center()
	var stick_default_center: Vector2 = stick.call("base_center")
	(opt_panel.get("keys_button") as BaseButton).pressed.emit()
	await frames(3)
	var layout_ov := opts.get("touch_layout") as Control
	check("touch_layout_overlay_opens", layout_ov != null and layout_ov.visible and not (opt_panel as Control).visible)
	var preview_ctl := layout_ov.get("preview_controls") as Control
	var preview_dn := preview_ctl.call("button", &"time_switch") as Control
	check("preview_shows_day_night", preview_dn != null and preview_dn.visible)
	var layout_canvas := layout_ov.get("canvas") as Control
	var atk_preview_center: Vector2 = preview_ctl.call("control_center_local", &"attack")
	var atk_target := Vector2(vp.x * 0.62, vp.y * 0.45)
	await _canvas_drag(layout_canvas, atk_preview_center, atk_target)
	(layout_ov.get("size_slider") as Range).value = 130.0
	await frames(2)
	check("selected_label_attack", (layout_ov.get("selected_label") as Label).text == "Đánh thường")
	check("size_value_130", (layout_ov.get("size_value_label") as Label).text == "130%")
	var stick_preview_center: Vector2 = preview_ctl.call("control_center_local", &"stick")
	var stick_target := Vector2(vp.x * 0.34, vp.y * 0.56)
	await _canvas_drag(layout_canvas, stick_preview_center, stick_target)
	(layout_ov.get("apply_button") as BaseButton).pressed.emit()
	await frames(3)
	check("touch_layout_overlay_closes_on_apply", not layout_ov.visible and (opt_panel as Control).visible)
	(opt_panel.get("done_button") as BaseButton).pressed.emit()
	await frames(4)
	check("controls_back_after_close", not paused and ctl.visible and not Input.emulate_mouse_from_touch)
	var atk_new_rect := atk.get_global_rect()
	check("attack_moved_after_save", atk_new_rect.get_center().distance_to(atk_target) < 4.0, str(atk_new_rect.get_center()))
	check("attack_scaled_130", absf(atk_new_rect.size.x - atk_default_rect.size.x * 1.3) < 2.0, str(atk_new_rect.size))
	check("stick_moved_after_save", (stick.call("base_center") as Vector2).distance_to(stick_target) < 4.0, str(stick.call("base_center")))
	# kéo joystick ở vị trí mới rồi nhả → phải giữ đúng vị trí mới
	touch(0, stick_target, true)
	await frames(1)
	drag(0, stick_target + Vector2(60, 0))
	await frames(2)
	check("custom_stick_works", Input.get_action_strength("right") > 0.5)
	touch(0, stick_target + Vector2(60, 0), false)
	await frames(2)
	check("custom_stick_resets_to_custom_home", (stick.call("base_center") as Vector2).distance_to(stick_target) < 4.0)
	check("touch_layout_persisted", sm != null and sm.call("get_value", "touch_layout", "items", null) is Dictionary)

	# ---- Khôi phục mặc định bố cục nút
	await tap(ctl.call("button", &"settings") as Control)
	await frames(3)
	(opt_panel.get("keys_button") as BaseButton).pressed.emit()
	await frames(3)
	(layout_ov.get("reset_button") as BaseButton).pressed.emit()
	await frames(2)
	(layout_ov.get("apply_button") as BaseButton).pressed.emit()
	await frames(2)
	(opt_panel.get("done_button") as BaseButton).pressed.emit()
	await frames(3)
	check("attack_reset_position", atk.get_global_rect().get_center().distance_to(atk_default_center) < 2.0)
	check("attack_reset_size", absf(atk.get_global_rect().size.x - atk_default_rect.size.x) < 2.0)
	check("stick_reset_position", (stick.call("base_center") as Vector2).distance_to(stick_default_center) < 2.0)

	# ---- túi đồ
	await tap(ctl.call("button", &"bag") as Control)
	await frames(3)
	var inv := lv.get_node_or_null("InventoryLayer/InventoryUI") as Control
	check("bag_opens_inventory", inv != null and inv.visible)
	check("controls_hidden_in_inventory", not ctl.visible)
	var gm := root.get_node_or_null("GameManager")
	if gm != null:
		gm.call("toggle_inventory")
	await frames(10)
	check("inventory_closed", inv == null or not inv.visible)
	check("controls_back_after_inventory", ctl.visible)

	# ---- chạm giữa màn (không trúng nút, ngoài vùng joystick) không bị nuốt, không chém
	var looks: Array[Vector2] = []
	ctl.connect("look_dragged", func(rel: Vector2) -> void: looks.append(rel))
	touch(4, Vector2(vp.x * 0.55, vp.y * 0.3), true)
	await frames(2)
	check("empty_touch_no_attack", not Input.is_action_pressed("attack") and p.get("touch_attack_held") == false)
	var ev := InputEventScreenDrag.new()
	ev.index = 4
	ev.position = win(Vector2(vp.x * 0.55 + 40, vp.y * 0.3))
	ev.relative = root.get_final_transform().basis_xform(Vector2(40, 0))
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await frames(2)
	check("right_half_swipe_looks", looks.size() == 1 and absf(looks[0].x - 40.0) < 1.0, str(looks))
	touch(4, Vector2(vp.x * 0.55 + 40, vp.y * 0.3), false)
	# vuốt nửa trái chỗ trống phía trên (ngoài vùng joystick) không xoay camera
	touch(5, Vector2(vp.x * 0.3, vp.y * 0.1), true)
	ev.index = 5
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await frames(2)
	check("left_top_no_look", looks.size() == 1)
	touch(5, Vector2(vp.x * 0.3, vp.y * 0.1), false)
	_finish()


func _finish() -> void:
	if has_meta("skill_tree_test"):
		remove_meta("skill_tree_test")
	load("res://ui/touch/touch_host.gd").set("force", -1)
	load("res://autoload/settings_manager.gd").set("_mobile", -1)
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("clear")
	Input.emulate_mouse_from_touch = true
	print("TOUCH CONTROLS: %s (%d fail)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(1 if _fails > 0 else 0)
