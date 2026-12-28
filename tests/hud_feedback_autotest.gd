extends SceneTree

## Phản hồi HUD mới (12/2026): túi đồ + dòng nhặt đồ, "+N" hồi máu, thẻ tiến độ, tiêu đề lớn, cảnh báo,
## phân loại thông báo theo data/ui/notice_rules.json, vòng sao choáng của quái.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/hud_feedback_autotest.gd
## Có cửa sổ (xvfb) và `-- --shots=<thư mục>` thì chụp ảnh.

const MAP := "res://levels/forest/forest.tscn"
var _fails := 0
var _shots := ""


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_shots, name])


func _run() -> void:
	# script nạp lúc chạy (tham chiếu tĩnh HudHost / ForestEnemy kéo theo autoload chưa có khi biên dịch --script)
	var HH: Script = load("res://ui/hud/hud_host.gd")
	# ---- phân loại (không cần màn)
	var cases := {
		"Thêm ong kéo tới!": "hide",
		"Lợn rừng đâm vào cây – choáng!": "hide",
		"Đợt 2 / 3": "hide",
		"Bãi Khai Mỏ Đông đã được thanh tẩy! Đường tắt và cổng mới đã mở.": "hide",
		"Mở Rương Bạc: 12 Hổ phách rừng!": "hide",
		"Nhận được Súng!  Bấm 3 để đổi": "title",
		"Elderroot đã được thanh tẩy! Lõi Sự sống rừng hồi sinh.": "title",
		"Hoàn thành khu Rừng! Hệ sinh thái đã hồi sinh.": "title",
		"KHAFRA TỤ QUANG PHÁO MẶT TRỜI 360°! Chạy nấp": "warn",
		"Hạt mầm 3 / 5": "track",
		"Đã lưu điểm hồi sinh": "notice",
	}
	for t in cases:
		var c: Array = HH.classify_notice(t)
		check("classify '%s'" % t, c[0] == cases[t], str(c))
	check("replace_shortens", HH.classify_notice("Nộ chưa đầy – hạ thêm quái để tích Nộ cho chiêu R!")[1] == "Nộ chưa đầy – hạ thêm quái")
	check("split_title", HH.split_title("Nhận được Súng!  Bấm 3") == ["Nhận được Súng!", "Bấm 3"])

	root.get_node("SaveManager").call("clear")
	change_scene_to_file(MAP)
	await frames(40)
	var lv := current_scene
	var host: Node = get_first_node_in_group("hud")
	check("host_found", host != null and host.get_script() == HH)
	var fx: Control = host.get("_fx")
	check("feedback_created", fx != null and fx.is_inside_tree())
	check("bag_visible_bottom_right", (fx.get("bag") as Control).visible and (fx.get("bag") as Control).position.x > fx.size.x * 0.8 and (fx.get("bag") as Control).position.y > fx.size.y * 0.8,
		str((fx.get("bag") as Control).position))
	var p := lv.get("player") as Node3D
	var banner := (host.get("hud") as Node).get_node("%MessageBanner") as Label
	await frames(5)
	# ---- nhặt nguyên liệu
	call_group("hud", "pickup_feed", "amber", 5, 12, p.global_position + Vector3(1, 1, 0))
	call_group("hud", "pickup_feed", "amber", 3, 15, p.global_position + Vector3(1, 1, 0))
	call_group("hud", "pickup_feed", "sand_gem", 2, 2, p.global_position)
	await frames(3)
	var feed: Dictionary = fx.get("_feed")
	check("feed_merges_same_kind", int(feed["amber"]["amount"]) == 8 and (feed["amber"]["label"] as Label).text == "+8 Hổ phách rừng · 15",
		(feed["amber"]["label"] as Label).text)
	check("feed_two_rows", feed.size() == 2)
	check("pickup_not_on_banner", not banner.text.begins_with("+"))
	call_group("hud", "heal_feedback", 20)
	call_group("hud", "flash_message", "Hạt mầm 3 / 5", 1.6)
	await frames(12)
	await shot("f1_pickup_heal_track")
	check("tracker_shown", (fx.get("_tracker") as Label).visible and (fx.get("_tracker") as Label).text == "Hạt mầm 3 / 5")
	await frames(270)
	check("feed_fades_out", (fx.get("_feed") as Dictionary).is_empty())
	check("tracker_hides", not (fx.get("_tracker") as Label).visible)
	# ---- tiêu đề + cảnh báo
	call_group("hud", "flash_message", "Nhận được Quạt Gió!  Bấm 2 để đổi sang Quạt", 4.0)
	await frames(40)
	await shot("f2_title")
	check("title_shown", (fx.get("_title_label") as Label).text == "Nhận được Quạt Gió!" and (fx.get("_title_root") as Control).modulate.a > 0.9)
	check("title_not_banner", not banner.text.begins_with("Nhận được"))
	await frames(260)
	call_group("hud", "flash_message", "Elderroot khoác vỏ cứng – chém đứt 3 bông hoa!", 2.6)
	await frames(10)
	await shot("f3_warn")
	check("warn_short", (fx.get("_warn") as Label).text == "Vỏ cứng! Chém đứt 3 bông hoa" and (fx.get("_warn") as Label).modulate.a > 0.9)
	call_group("hud", "flash_message", "Thêm ong kéo tới!", 1.2)
	await frames(3)
	check("hidden_not_banner", banner.text != "Thêm ong kéo tới!")
	# ---- vòng sao choáng
	var enemy: Node = null
	for e in get_nodes_in_group("enemy"):
		if e.has_method("_set_state") and e.has_method("alert_height") and not ("_stars" in e) and not e.call("is_dead"):
			enemy = e
			break
	if enemy != null:
		enemy.call("_set_state", 6)   # State.STUN
		await frames(3)
		check("stun_stars_attached", enemy.get_node_or_null("StunStars") != null)
		enemy.call("_set_state", 0)   # State.IDLE
		await frames(3)
		check("stun_stars_removed", enemy.get_node_or_null("StunStars") == null)
	# ---- hồi quy: 5 lần hồi máu liên tiếp dùng lại nhãn Heal0 và hủy tween cũ (Claim 5)
	var heal0: Label = fx.get_node("%HealLabels").get_child(0) as Label
	fx.call("heal", 11, Vector2(200.0, 200.0))
	fx.call("heal", 22, Vector2(220.0, 200.0))
	fx.call("heal", 33, Vector2(240.0, 200.0))
	fx.call("heal", 44, Vector2(260.0, 200.0))
	await frames(30)
	fx.call("heal", 55, Vector2(280.0, 200.0))
	await frames(45)
	check("rapid_heal_keeps_newest_visible", heal0.visible and heal0.text == "+55",
		"visible=%s text=%s" % [str(heal0.visible), heal0.text])
	await frames(30)
	check("rapid_heal_hides_after_newest_done", not heal0.visible,
		"visible=%s" % str(heal0.visible))
	# ---- hồi quy: gọi lặp bounce_bag() / warn() hủy tween cũ (Claim 8)
	fx.call("bounce_bag")
	var prev_bag_tw: Tween = fx.get("_bag_tween") as Tween
	fx.call("bounce_bag")
	var next_bag_tw: Tween = fx.get("_bag_tween") as Tween
	check("bounce_bag_kills_prev_tween", prev_bag_tw != null and not prev_bag_tw.is_valid()
		and next_bag_tw != null and next_bag_tw.is_valid())
	fx.call("warn", "A", 1.0)
	var prev_warn_tw: Tween = fx.get("_warn_tween") as Tween
	fx.call("warn", "B", 1.0)
	var next_warn_tw: Tween = fx.get("_warn_tween") as Tween
	check("warn_kills_prev_tween", prev_warn_tw != null and not prev_warn_tw.is_valid()
		and next_warn_tw != null and next_warn_tw.is_valid())
	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
