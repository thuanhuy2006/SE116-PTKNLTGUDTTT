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


## Viên đạn Súng bay ra trong `n` khung tới: danh sách hướng
func _watch_bullets(p: Node, n: int) -> Array[Vector3]:
	var dirs: Array[Vector3] = []
	var seen := {}
	for c in p.get_parent().get_children():
		seen[c.get_instance_id()] = true
	for i in n:
		await physics_frame
		for c in p.get_parent().get_children():
			if not seen.has(c.get_instance_id()):
				seen[c.get_instance_id()] = true
				if String(c.name).begins_with("GunBullet") or String(c.name).contains("GunBullet"):
					dirs.append(c.get("direction"))
	return dirs


func _all_toward(dirs: Array[Vector3], want: Vector3) -> bool:
	for d in dirs:
		if d.dot(want) < 0.97:
			return false
	return not dirs.is_empty()


## Súng: kéo nút chém = bắn theo hướng kéo, kể cả khi joystick đẩy hướng khác; chạm không kéo = tự nhắm như cũ
func _gun_aim_checks(p: Node, atk: Control, host: Node, stick_pos: Vector2) -> void:
	p.call("switch_weapon", &"Gun")
	await frames(20)
	var c := center_of(atk)
	# vừa chạy lên trên (dọc lối vào) vừa kéo nút chém sang trái
	touch(0, stick_pos, true)
	await frames(1)
	drag(0, stick_pos + Vector2(0, -90))
	await frames(10)
	var z0: float = p.global_position.z
	touch(4, c, true)
	drag(4, c + Vector2(-70, 0))
	var left := await _watch_bullets(p, 40)
	check("gun_drag_left_while_running_up", _all_toward(left, Vector3.LEFT), str(left))
	check("gun_still_moves_by_stick", p.global_position.z < z0 - 0.3, "dz=%.2f" % (p.global_position.z - z0))
	# vẫn giữ, kéo chéo xuống phải → đổi hướng ngay
	drag(4, c + Vector2(50, 50))
	await frames(2)
	var turned := await _watch_bullets(p, 40)
	check("gun_drag_turns_aim", _all_toward(turned, Vector3(1, 0, 1).normalized()), str(turned))
	# kéo về giữa → thôi ngắm (không có quái: theo joystick như cũ)
	drag(4, c)
	await frames(2)
	check("gun_drag_back_cancels_aim", p.get("touch_aim") == Vector2.ZERO)
	touch(4, c, false)
	touch(0, stick_pos, false)
	await frames(40)
	# chạm không kéo: vẫn bắn (theo hướng đang nhìn)
	p.call("face_direction", Vector3.RIGHT, true)
	touch(4, c, true)
	await frames(2)
	touch(4, c, false)
	var tapped := await _watch_bullets(p, 20)
	check("gun_tap_still_fires", _all_toward(tapped, Vector3.RIGHT), str(tapped))
	await frames(40)
	# vuốt nhanh rồi thả trong vài khung → viên đầu đã theo hướng vuốt
	touch(4, c, true)
	await frames(1)
	drag(4, c + Vector2(-60, 0))
	touch(4, c + Vector2(-60, 0), false)
	var flick := await _watch_bullets(p, 20)
	check("gun_flick_fires_that_way", _all_toward(flick, Vector3.LEFT), str(flick))
	await frames(40)
	# quái lệch nhẹ khỏi hướng kéo thì bẻ vào; quái ở hướng khác thì không cướp hướng
	var near := Node3D.new()
	near.add_to_group("enemy")
	p.get_parent().add_child(near)
	near.global_position = p.global_position + Vector3.LEFT.rotated(Vector3.UP, deg_to_rad(5.0)) * 5.0
	check("gun_assist_near_line", p.call("find_gun_assist_target", Vector3.LEFT) == near)
	check("gun_assist_ignores_other_side", p.call("find_gun_assist_target", Vector3.RIGHT) == null)
	near.free()
	# vũ khí khác: kéo nút không ngắm
	p.call("switch_weapon", &"Sword")
	await frames(20)
	touch(4, c, true)
	drag(4, c + Vector2(-70, 0))
	await frames(2)
	check("sword_ignores_drag", p.get("touch_aim") == Vector2.ZERO)
	touch(4, c, false)
	await frames(60)
	# ngắm bằng tâm màn hình (trận Rồng): kéo nút = rê tâm ngắm, không đặt hướng
	p.call("switch_weapon", &"Gun")
	p.set("gun_mouse_aim_enabled", true)
	var spy := LookSpy.new()
	spy.add_to_group("touch_look")
	root.add_child(spy)
	touch(4, c, true)
	drag(4, c + Vector2(-70, 0))
	await frames(1)
	check("crosshair_mode_drag_looks", spy.n > 0 and p.get("touch_aim") == Vector2.ZERO)
	touch(4, c, false)
	spy.free()
	p.set("gun_mouse_aim_enabled", false)
	await frames(60)
	p.call("switch_weapon", &"Sword")
	await frames(20)
	check("aim_arrow_cleared", atk.get("_aim") == Vector2.ZERO and int(host.call("active_touches")) == 0)


class LookSpy extends Node:
	var n := 0
	func touch_look(_rel: Vector2) -> void:
		n += 1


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


func _strip_gd_comments(raw: String) -> String:
	var out := PackedStringArray()
	for line in raw.split("\n"):
		var idx := line.find("#")
		out.append(line.substr(0, idx) if idx != -1 else line)
	return "\n".join(out)


## Kiểm tra hợp đồng thụ động và scene của Ticket 10 trước khi nạp màn chơi
func _check_ticket10_contract() -> void:
	const BTN_SCENE := "res://ui/touch/touch_button.tscn"
	const STICK_SCENE := "res://ui/touch/touch_stick.tscn"
	const CTL_SCENE := "res://ui/touch/touch_controls.tscn"
	const CTL_GD := "res://ui/touch/touch_controls.gd"
	const LOCK_PATH := "res://assets/ui/icon-lock.svg"
	const DISC_SHADER_PATH := "res://ui/touch/touch_button_disc.gdshader"
	const STICK_SHADER_PATH := "res://ui/touch/touch_stick.gdshader"
	const BODY_FONT_PATH := "res://assets/fonts/be_vietnam_pro_medium.ttf"

	var btn_packed: PackedScene = load(BTN_SCENE) as PackedScene if ResourceLoader.exists(BTN_SCENE) else null
	check("t10_touch_button_scene_exists", btn_packed != null)
	if btn_packed != null:
		var b1 := btn_packed.instantiate() as Control
		var b2 := btn_packed.instantiate() as Control
		root.add_child(b1)
		root.add_child(b2)
		var disc := b1.get_node_or_null("%Disc") as ColorRect
		var disc2 := b2.get_node_or_null("%Disc") as ColorRect
		var icon_n := b1.get_node_or_null("%Icon") as TextureRect
		var lock_n := b1.get_node_or_null("%LockIcon") as TextureRect
		var lbl_n := b1.get_node_or_null("%Label") as Label
		var mat1 := disc.material as ShaderMaterial if disc != null else null
		var mat2 := disc2.material as ShaderMaterial if disc2 != null else null
		check("t10_btn_authored_nodes", disc != null and icon_n != null and lock_n != null and lbl_n != null)
		check("t10_btn_disc_shader", mat1 != null and mat1.shader != null and mat1.shader.resource_path == DISC_SHADER_PATH)
		check("t10_btn_material_unique", mat1 != null and mat2 != null and mat1 != mat2)
		check("t10_btn_lock_svg", lock_n != null and lock_n.texture != null and lock_n.texture.resource_path == LOCK_PATH)
		var lbl_font := lbl_n.get_theme_font("font") if lbl_n != null else null
		check("t10_btn_label_font", lbl_font != null and lbl_font.resource_path == BODY_FONT_PATH)
		b1.call("set_locked", true)
		check("t10_btn_lock_shows", lock_n != null and lock_n.visible and lock_n.texture != null and lock_n.texture.resource_path == LOCK_PATH)
		b1.call("set_locked", false)
		check("t10_btn_lock_hides", lock_n != null and not lock_n.visible)
		b1.free()
		b2.free()

	var stick_packed: PackedScene = load(STICK_SCENE) as PackedScene if ResourceLoader.exists(STICK_SCENE) else null
	check("t10_touch_stick_scene_exists", stick_packed != null)
	if stick_packed != null:
		var st := stick_packed.instantiate() as Control
		root.add_child(st)
		var surf := st.get_node_or_null("%Surface") as ColorRect
		var smat := surf.material as ShaderMaterial if surf != null else null
		check("t10_stick_surface_shader", smat != null and smat.shader != null and smat.shader.resource_path == STICK_SHADER_PATH)
		st.call("set_knob", Vector2(0.5, -0.5))
		st.call("set_active", true)
		if smat != null:
			var kp: Vector2 = smat.get_shader_parameter(&"knob_pos")
			var ak: float = float(smat.get_shader_parameter(&"active_k"))
			check("t10_stick_uniforms_pushed", kp.distance_to(Vector2(0.5, -0.5)) < 0.01 and ak > 0.9, "kp=%s ak=%.2f" % [kp, ak])
		else:
			check("t10_stick_uniforms_pushed", false, "no material")
		st.free()

	var ctl_text := FileAccess.get_file_as_string(CTL_SCENE)
	check("t10_ctl_scene_no_connections_or_editable",
		ctl_text != "" and not ctl_text.contains("[connection]")
		and not ctl_text.contains("editable = true") and not ctl_text.contains("[editable path="))

	var ctl_packed: PackedScene = load(CTL_SCENE) as PackedScene
	if ctl_packed != null:
		var c := ctl_packed.instantiate() as Control
		root.add_child(c)
		var dn_n := c.get_node_or_null("Combat/DayNight") as Control
		var dn_fill: Color = dn_n.get("fill") if dn_n != null else Color.WHITE
		var dn_style: int = int(dn_n.get("style")) if dn_n != null else -1
		check("t10_ctl_phase_preview_visible", bool(c.get("phase_visible")) and dn_n != null and dn_n.visible)
		check("t10_ctl_day_night_smoked_glass", dn_n != null and dn_fill.r < 0.35 and dn_style == 2,
			"fill=%s style=%d" % [dn_fill, dn_style])
		c.set("skill_locked", true)
		var sk_n := c.get_node_or_null("Combat/Skill") as Control
		var sk_lock := sk_n.get_node_or_null("%LockIcon") as TextureRect if sk_n != null else null
		check("t10_ctl_forwards_skill_locked",
			sk_n != null and bool(sk_n.get("locked")) and sk_lock != null and sk_lock.visible)
		c.set("stick_preview_active", true)
		var st_n := c.get_node_or_null("%Stick") as Control
		check("t10_ctl_forwards_stick_active", st_n != null and bool(st_n.get("preview_active")))
		dn_n.visible = false
		c.set("edit_mode", true)
		var all_vis := true
		for b: Node in c.call("buttons"):
			if not (b as Control).visible:
				all_vis = false
		check("t10_ctl_edit_mode_shows_all", all_vis)
		c.free()

	var ctl_src := _strip_gd_comments(FileAccess.get_file_as_string(CTL_GD))
	var bad_ctl: Array[String] = []
	for tok: String in ["\"time_switch\"", "\"attack\"", "signal ", "_input", "DayNight"]:
		if ctl_src.contains(tok):
			bad_ctl.append(tok)
	check("t10_ctl_script_passive_no_domain_ids", bad_ctl.is_empty(), str(bad_ctl))


func _run() -> void:
	_check_ticket10_contract()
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

	await _gun_aim_checks(p, atk, host, start)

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
	host.set("mouse_as_touch", false)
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
	host.set("mouse_as_touch", true)

	# ---- đổi vũ khí
	await tap(ctl.call("button", &"weapon_hammer") as Control)
	check("weapon_hammer", p.get("current_weapon") == &"Hammer", str(p.get("current_weapon")))
	check("held_weapon_ringed", float((ctl.call("button", &"weapon_hammer") as Object).get("_progress")) >= 1.0 and float((ctl.call("button", &"weapon_sword") as Object).get("_progress")) < 0.0)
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
	host.connect("look_dragged", func(rel: Vector2) -> void: looks.append(rel))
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
