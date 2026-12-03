extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động cầu nối HUD legacy (ADR 0003; seam S2).
## hud_host.gd tham gia group "hud" VÔ ĐIỀU KIỆN rồi chuyển tiếp ba phương thức legacy
## flash_message / show_hint / hide_hint sang setter của GameHud; _process poll group "arena"
## mỗi khung rồi đẩy chuỗi counter compose sẵn phía host, đúng định dạng HUD legacy
## ("%s – còn %d quái"). Suite gọi duck-typed qua call_group / call / get — không tham chiếu
## class_name của dự án. Stub arena: tests/arena_stub.gd (KHÔNG class_name).
## Chạy: & 'C:\_UserData\software\tools\GodotSharp\godotw.exe' --headless --fixed-fps 60 \
##        --path . --script res://tests/hud_bridge_autotest.gd
## (--fixed-fps 60 cần cho các check thời gian banner; các nhóm khác vô hại.)
## Nhóm check: [1] cây test HUD + host (refs set) + stub arena; [2] call_group flash_message
## MỘT đối số → banner nhận text, duration MẶC ĐỊNH 2.5 s (giữ alpha đầy ≥ 2.1 s rồi mờ xong
## ~2.5 s); [3] flash_message HAI đối số → duration truyền qua đúng (1.0 s); [4] show_hint /
## hide_hint qua call_group giữ owner-match legacy; [5] counter poll: arena running → text
## đúng định dạng, remaining() đổi → cập nhật khung kế, running = false / stub gỡ khỏi cây
## → ẩn; [6] host thiếu hud ref: _ready + các lời gọi không crash (guard null); [7] passive
## host nối player.passive_changed → set_weapon_resource KHI player khai báo
## signal và đẩy giá trị khởi tạo lúc bind (weapon gauge 4/20 ngay trước lần đổi đầu,
## ultimate meter giữ nguyên 0/100); [8] player
## THƯỜNG (Node3D, không khai báo signal) → cả hai gauge giữ nguyên preview 0/100, bind không lỗi;
## [9] call_group add_amber: counter hổ phách cập nhật tổng, banner flash "+N Hổ phách rừng"
## 1.2 s CHỈ khi amount > 0 (resync region-travel truyền amount 0 → cập nhật counter, KHÔNG
## flash); [10] boss shield — call_group("hud", "set_boss_shield", ...) đổi/khôi
## phục màu fill gauge boss; host thiếu hud gọi set_boss_shield → guard im lặng;
## [11] counter poll group "challenge": stub challenge running → counter nhận
## chuỗi status_text() compose sẵn; chưa running / dừng / gỡ khỏi cây → ẩn; [12] arena +
## challenge cùng running → bản quét CUỐI (challenge) thắng — parity last-wins legacy;
## challenge dừng → counter quay lại text arena; cả hai dừng → ẩn; [13] vùng đọc khu ngày-đêm
## poll group "day_night_zone" — không zone / player_inside = false → ẩn; zone
## vào → chuỗi legacy tên + pha ☀/☾ + [Q]; biến thể đang đổi "…", charge ◆/◇ cần nạp ở đền,
## khóa trong sương; authored số canvas cơ sở cho label. Stub zone: tests/day_night_zone_stub.gd
## (KHÔNG class_name); trạng thái pha điều khiển thẳng var DayNight.is_night / is_switching;
## [14] khởi tạo ban đêm lúc bind() khớp ngay góc -180 độ không chạy tween xoay.

const HUD_SCENE := "res://ui/hud/game_hud.tscn"
const HOST_GD := "res://ui/hud/hud_host.gd"
const STUB_GD := "res://tests/arena_stub.gd"
const PASSIVE_STUB_GD := "res://tests/passive_stub.gd"
const CHALLENGE_STUB_GD := "res://tests/challenge_stub.gd"
const STUB_ZONE_GD := "res://tests/day_night_zone_stub.gd"

const HINT_TEXT := "Chém dây leo 2 lần để qua"
## Chuỗi mẫu chốt cứng từ legacy (`_process` của HUD cũ) — KHÔNG compose lại trong test.
const COUNTER_3 := "Đấu trường – còn 3 quái"
const COUNTER_1 := "Đấu trường – còn 1 quái"
## Chuỗi mẫu của stub challenge (tests/challenge_stub.gd) — chốt cứng trong test, KHÔNG compose lại.
const CHALLENGE_TEXT := "Mưa ong - còn 2 giây"

## Chuỗi mẫu chốt cứng từ legacy (`_process` của HUD cũ, khu ngày đêm) — KHÔNG compose lại
## trong test; stub zone tên "Rừng cổ" nên mỗi chuỗi mở đầu bằng "Rừng cổ" + hai dấu cách.
const ZONE_DAY := "Rừng cổ  ☀ Ngày  [Q]"
const ZONE_NIGHT := "Rừng cổ  ☾ Đêm  [Q]"
const ZONE_SWITCHING := "Rừng cổ  ☀ Ngày  …"
const ZONE_CHARGED := "Rừng cổ  ☀ Ngày  [Q] ◆"
const ZONE_EMPTY := "Rừng cổ  ☀ Ngày  [Q] ◇ cần nạp ở đền"
const ZONE_LOCKED := "Rừng cổ  ☀ Ngày  [Q khóa trong sương]"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Cô lập save cục bộ (user://save.cfg) để tổng hổ phách luôn khởi đầu từ 0 trong suite.
	load("res://components/pickups/amber_pickup.gd").set("total", 0)
	# Harness: tắt content scale để canvas unit = pixel (same hud_autotest).
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = Vector2i(1152, 648)
	await frames(2)

	var packed: PackedScene = load(HUD_SCENE)
	var host_script: Script = load(HOST_GD)
	var stub_script: Script = load(STUB_GD)
	check(packed != null, "load được " + HUD_SCENE)
	check(host_script != null, "load được " + HOST_GD)
	check(stub_script != null, "load được " + STUB_GD)
	if packed == null or host_script == null or stub_script == null:
		_report_and_quit()
		return

	print("[1] Cây test: HUD + host (refs set) + stub arena")
	var hud := packed.instantiate() as Control
	var host: Node = host_script.new()
	host.set("hud", hud)
	var player := Node3D.new() # player trống: bind() bỏ qua Health/WeaponHolder (guarded)
	host.set("player", player)
	var stub: Node = stub_script.new()
	root.add_child(hud)
	root.add_child(host)
	root.add_child(stub)
	await frames(2)
	check(is_instance_valid(hud) and is_instance_valid(host) and is_instance_valid(stub),
		"HUD + host + stub cùng vào cây không lỗi")
	check(host.is_in_group("hud"), "host tham gia group \"hud\" vô điều kiện (ADR 0003)")
	check(stub.is_in_group("arena"), "stub vào group \"arena\" qua _ready của nó")

	var banner := hud.get_node_or_null("%MessageBanner") as Label
	var hint := hud.get_node_or_null("%Hint") as Label
	var counter := hud.get_node_or_null("%Counter") as Label
	check(all_valid([banner, hint, counter]), "ba bề mặt chữ %MessageBanner/%Hint/%Counter resolve")
	if not all_valid([banner, hint, counter]):
		_report_and_quit()
		return

	print("[2] call_group flash_message MỘT đối số → banner + duration mặc định 2.5 s")
	call_group("hud", "flash_message", "hi")
	check(banner.text == "hi", "call_group flash_message 1 đối số → banner nhận text")
	check(banner.modulate.a >= 0.99, "alpha khởi điểm đầy (duration mặc định ≥ 0.4)")
	await frames(126)
	check(banner.modulate.a >= 0.95,
		"126 khung (2.1 s): VẪN alpha đầy — duration mặc định 2.5 s (thực tế %.3f)" % banner.modulate.a)
	await frames(24)
	check(banner.modulate.a <= 0.1,
		"150 khung (2.5 s): đã mờ gần xong (thực tế %.3f)" % banner.modulate.a)
	await frames(6)
	check(banner.modulate.a == 0.0, "156 khung (2.6 s): alpha 0 hẳn — giữ đúng nhịp legacy")

	print("[3] call_group flash_message HAI đối số → duration truyền qua")
	call_group("hud", "flash_message", "Bình máu +25%", 1.0)
	check(banner.text == "Bình máu +25%", "call_group flash_message 2 đối số → banner nhận text")
	check(banner.modulate.a >= 0.99, "alpha khởi điểm đầy (duration 1.0)")
	await frames(36)
	check(banner.modulate.a >= 0.95,
		"36 khung (0.6 s): VẪN alpha đầy — pha giữ = duration − 0.4 (thực tế %.3f)" % banner.modulate.a)
	await frames(34)
	check(banner.modulate.a <= 0.05,
		"70 khung (~1.17 s): mờ xong — duration 1.0 truyền qua đúng (thực tế %.3f)" % banner.modulate.a)

	print("[4] call_group show_hint / hide_hint → owner-match legacy")
	call_group("hud", "show_hint", HINT_TEXT)
	check(hint.text == HINT_TEXT, "call_group show_hint → hint hiện text")
	call_group("hud", "hide_hint", "text khác")
	check(hint.text == HINT_TEXT, "call_group hide_hint text KHÁC → giữ nguyên (owner-match)")
	call_group("hud", "hide_hint", HINT_TEXT)
	check(hint.text == "", "call_group hide_hint ĐÚNG text → xóa trắng")

	print("[5] counter: poll group \"arena\" → compose phía host, rỗng → ẩn")
	check(not counter.visible, "chưa có arena running → counter ẩn ngay từ poll đầu")
	stub.set("running", true)
	await frames(2)
	check(counter.visible and counter.text == COUNTER_3,
		"arena running → counter text đúng định dạng legacy (thực tế \"%s\")" % counter.text)
	stub.set("left", 1)
	await frames(2)
	check(counter.text == COUNTER_1, "remaining() đổi → poll khung kế cập nhật text")
	stub.set("running", false)
	await frames(2)
	check(not counter.visible and counter.text == "", "running = false → poll đẩy rỗng → counter ẩn")
	root.remove_child(stub)
	await frames(2)
	check(not counter.visible and is_instance_valid(host),
		"stub gỡ khỏi cây → group rỗng → counter vẫn ẩn, host không crash")

	print("[6] host thiếu hud ref → guard null, không crash")
	var host2: Node = host_script.new() # không set hud / player
	root.add_child(host2)
	await frames(2)
	check(is_instance_valid(host2), "host thiếu cả hai ref: _ready + _process không crash")
	var bridge_ok := host2.has_method("flash_message") and host2.has_method("show_hint") \
		and host2.has_method("hide_hint")
	check(bridge_ok, "host thiếu hud vẫn mang ba phương thức cầu nối để gọi an toàn")
	if bridge_ok:
		host2.call("flash_message", "x")
		host2.call("flash_message", "x", 1.0)
		host2.call("show_hint", "y")
		host2.call("hide_hint", "y")
	call_group("hud", "flash_message", "x")
	await frames(2)
	check(is_instance_valid(host2) and banner.text == "x",
		"call_group hai host: host đủ ref đẩy banner, host thiếu hud guard im lặng")

	# ── [7][8] Passive: set_weapon_resource có nguồn thật — player tự khai báo ──
	print("[7] passive: host nối player.passive_changed → set_weapon_resource, đẩy giá trị lúc bind")
	var passive_script: Script = load(PASSIVE_STUB_GD)
	check(passive_script != null, "load được " + PASSIVE_STUB_GD)
	if passive_script == null:
		_report_and_quit()
		return
	var hud3 := packed.instantiate() as Control
	var host3: Node = host_script.new()
	host3.set("hud", hud3)
	var psource: Node = passive_script.new() # khai báo passive_changed + passive_stacks/max_passive
	host3.set("player", psource)
	root.add_child(hud3)
	root.add_child(host3)
	root.add_child(psource)
	await frames(2)
	var cluster3: Node = hud3.get_node_or_null("%PlayerCluster")
	var weap3: Object = cluster3.get("weapon_gauge") if cluster3 != null else null
	var ult3: Object = cluster3.get("ultimate_meter") if cluster3 != null else null
	check(weap3 != null and ult3 != null,
		"resolve weapon_gauge + ultimate_meter qua %PlayerCluster (duck-typed)")
	if weap3 != null and ult3 != null:
		check(weap3.get("value") == 4.0 and weap3.get("max_value") == 20.0,
			"bind đẩy giá trị khởi tạo 4/20 sang weapon_gauge — đúng TRƯỚC lần đổi đầu (thực tế %s/%s)"
			% [weap3.get("value"), weap3.get("max_value")])
		check(ult3.get("value") == 0.0 and ult3.get("max_value") == 100.0
			and (ult3.get_node("Value") as Label).text == "0 / 100",
			"bind không đụng ultimate_meter — giữ nguyên '0 / 100' (thực tế %s/%s)"
			% [ult3.get("value"), ult3.get("max_value")])
		psource.call("set_stacks", 9) # phát passive_changed(9, 20) → host → set_weapon_resource
		await frames(2)
		check(weap3.get("value") == 9.0 and weap3.get("max_value") == 20.0,
			"passive_changed(9, 20) → weapon_gauge đọc 9/20 (thực tế %s/%s)"
			% [weap3.get("value"), weap3.get("max_value")])
		check(ult3.get("value") == 0.0 and ult3.get("max_value") == 100.0,
			"passive_changed không đụng ultimate_meter — vẫn 0/100 (thực tế %s/%s)"
			% [ult3.get("value"), ult3.get("max_value")])

	print("[8] player THƯỜNG không khai báo passive_changed → bind bỏ qua nguồn, không lỗi")
	var hud4 := packed.instantiate() as Control
	var host4: Node = host_script.new()
	host4.set("hud", hud4)
	var plain := Node3D.new() # không có signal passive_changed
	host4.set("player", plain)
	root.add_child(hud4)
	root.add_child(host4)
	root.add_child(plain)
	await frames(2)
	check(is_instance_valid(host4), "bind với player thường không lỗi")
	var cluster4: Node = hud4.get_node_or_null("%PlayerCluster")
	var weap4: Object = cluster4.get("weapon_gauge") if cluster4 != null else null
	var ult4: Object = cluster4.get("ultimate_meter") if cluster4 != null else null
	check(weap4 != null and ult4 != null, "player thường: resolve weapon_gauge + ultimate_meter")
	if weap4 != null and ult4 != null:
		check(weap4.get("value") == 20.0 and weap4.get("max_value") == 20.0,
			"player thường: weapon_gauge KHÔNG bị đụng — giữ preview 20/20 (thực tế %s/%s)"
			% [weap4.get("value"), weap4.get("max_value")])
		check(ult4.get("value") == 0.0 and ult4.get("max_value") == 100.0,
			"player thường: ultimate_meter KHÔNG bị đụng — giữ preview 0/100 (thực tế %s/%s)"
			% [ult4.get("value"), ult4.get("max_value")])
	print("[9] call_group add_amber: counter cập nhật tổng, flash chỉ khi amount > 0")
	var amber := hud.get_node_or_null("%Amber") as Label
	check(amber != null, "bề mặt chữ %Amber resolve")
	if amber == null:
		_report_and_quit()
		return
	check(not amber.visible and amber.text == "Hổ phách rừng: 0",
		"bind đẩy tổng hiện hành (nhãn hổ phách đã ẩn khỏi HUD từ 12/2026)")
	call_group("hud", "add_amber", 3, 17)
	check(not amber.visible and amber.text == "Hổ phách rừng: 17",
		"add_amber(3, 17) → counter (ẩn) vẫn cập nhật tổng 17 (thực tế \"%s\")" % amber.text)
	# 12/2026: nhặt đồ không còn flash ở banner – đi vào HudFeedback (icon bay vào túi + dòng "+N" cạnh túi)
	await frames(2)
	var fx: Variant = host.get("_fx")
	check(fx is HudFeedback and is_instance_valid(fx), "host tạo HudFeedback lúc bind")
	if fx is HudFeedback:
		var feed: Dictionary = (fx as HudFeedback).get("_feed")
		check(feed.has("amber") and int(feed["amber"]["amount"]) == 3
			and (feed["amber"]["label"] as Label).text == "+3 Hổ phách rừng · 17",
			"add_amber(3, 17) → dòng nhặt đồ '+3 Hổ phách rừng · 17' cạnh túi đồ")
	check(not banner.text.begins_with("+3"), "add_amber KHÔNG còn flash banner (thực tế \"%s\")" % banner.text)
	call_group("hud", "add_amber", 0, 17)
	check(not amber.visible and amber.text == "Hổ phách rừng: 17",
		"add_amber(0, 17) → counter (ẩn) VẪN cập nhật tổng 17 (resync region-travel)")
	await frames(2)
	if fx is HudFeedback:
		var feed2: Dictionary = (fx as HudFeedback).get("_feed")
		check(int(feed2["amber"]["amount"]) == 3, "add_amber(0, 17) → KHÔNG cộng thêm vào dòng nhặt đồ")

	print("[10] boss shield: call_group set_boss_shield → gauge boss đổi/khôi phục màu")
	var boss_bar := hud.get_node("BossBar") as Control
	var boss_gauge := boss_bar.get_node("%Gauge") as Control
	var boss_fill := boss_gauge.get_node("Fill") as ColorRect
	var boss_original: Color = boss_gauge.get("fill_color")
	var shield_variant: Variant = boss_bar.get("shield_fill_color")
	var shield_color: Color = shield_variant if shield_variant is Color else Color()
	# Guard has_method: call() trên method thiếu là halt error trong 4.7 — FAIL tường minh,
	# không abort im lặng (cùng mẫu với [6]).
	check(host.has_method("set_boss_shield"), "host mang phương thức cầu nối set_boss_shield")
	check(host2.has_method("set_boss_shield"), "host thiếu hud vẫn mang set_boss_shield để gọi an toàn")
	if host.has_method("set_boss_shield"):
		call_group("hud", "set_boss_shield", true)
		check(boss_fill.color.is_equal_approx(shield_color),
			"call_group set_boss_shield(true) → fill = shield_color")
		host2.call("set_boss_shield", true) # host thiếu hud: guard im lặng
		check(is_instance_valid(host2) and boss_fill.color.is_equal_approx(shield_color),
			"host thiếu hud gọi set_boss_shield → guard, màu không đổi")
		call_group("hud", "set_boss_shield", false)
		check(boss_fill.color.is_equal_approx(boss_original),
			"call_group set_boss_shield(false) → khôi phục đúng màu authored")
	else:
		check(false, "call_group set_boss_shield(true) → fill = shield_color")
		check(false, "host thiếu hud gọi set_boss_shield → guard, màu không đổi")
		check(false, "call_group set_boss_shield(false) → khôi phục đúng màu authored")

	# Nhóm [11] CHALLENGE POLL (thêm cuối, không đụng nhóm [1]-[6]): stub challenge
	# trong group "challenge" mang `running` + `status_text()` compose sẵn (parity
	# BeeRainChallenge / BeehiveTrap), poll host phải đẩy chuỗi đó vào cùng slot counter.
	print("[11] counter: poll group \"challenge\" → status_text() compose sẵn; dừng / rời cây → ẩn")
	var chal_script: Script = load(CHALLENGE_STUB_GD)
	check(chal_script != null, "load được " + CHALLENGE_STUB_GD)
	if chal_script == null:
		_report_and_quit()
		return
	var chal: Node = chal_script.new()
	root.add_child(chal)
	await frames(2)
	check(chal.is_in_group("challenge"), "stub challenge vào group \"challenge\" qua _ready của nó")
	check(not counter.visible, "challenge chưa running → counter vẫn ẩn")
	chal.set("running", true)
	await frames(2)
	check(counter.visible and counter.text == CHALLENGE_TEXT,
		"challenge running → counter nhận chuỗi status_text() compose sẵn (thực tế \"%s\")" % counter.text)
	chal.set("running", false)
	await frames(2)
	check(not counter.visible and counter.text == "", "challenge dừng → poll đẩy rỗng → counter ẩn")
	chal.set("running", true)
	await frames(2)
	root.remove_child(chal)
	await frames(2)
	check(not counter.visible and counter.text == "",
		"challenge gỡ khỏi cây → rời group → counter ẩn, host không crash")
	chal.free()

	# Nhóm [12] LAST-WINS (thêm cuối): arena + challenge cùng running → bản quét
	# CUỐI thắng (vòng lặp challenge chạy SAU vòng arena trong `_process` của HUD cũ); challenge
	# dừng thì counter quay lại text arena; cả hai dừng → ẩn.
	print("[12] counter: arena + challenge cùng running → last-wins parity legacy")
	var arena2: Node = stub_script.new()
	var chal2: Node = chal_script.new()
	root.add_child(arena2)
	root.add_child(chal2)
	await frames(2)
	check(arena2.is_in_group("arena") and chal2.is_in_group("challenge"),
		"stub arena thứ hai + stub challenge thứ hai vào đúng group")
	arena2.set("running", true)
	chal2.set("running", true)
	await frames(2)
	check(counter.visible and counter.text == CHALLENGE_TEXT,
		"arena + challenge cùng running → bản quét CUỐI (challenge) thắng — parity last-wins (thực tế \"%s\")" % counter.text)
	chal2.set("running", false)
	await frames(2)
	check(counter.visible and counter.text == COUNTER_3,
		"challenge dừng, arena vẫn running → counter quay lại text compose arena (thực tế \"%s\")" % counter.text)
	arena2.set("running", false)
	await frames(2)
	check(not counter.visible and counter.text == "",
		"cả hai dừng → không còn arena/challenge chạy → counter ẩn")
	arena2.free()
	chal2.free()

	print("[13] vùng đọc khu ngày-đêm: poll group \"day_night_zone\" → compose phía host")
	var readout := hud.get_node_or_null("%ZoneReadout") as Label
	var dn: Node = root.get_node_or_null("/root/DayNight")
	check(readout != null, "%ZoneReadout resolve (label scene-authored dưới vòng ngày-đêm)")
	check(dn != null, "autoload DayNight có mặt trong cây test")
	if readout == null or dn == null:
		_report_and_quit()
		return
	check(not readout.visible and readout.text == "",
		"chưa có zone trong group → readout ẨN ngay từ poll đầu")
	check(readout.get_theme_font_size("font_size") == 13
		and absf(readout.offset_top - 121.0) <= 0.01
		and absf(readout.offset_right + 25.0) <= 0.01,
		"runtime giải đúng tỷ lệ chiều cao: font 13, đỉnh dưới vòng 121.0, mép phải -25.0")
	# Số AUTHORED trong .tscn phải trùng số tool script tính ở canvas cơ sở (ADR 0004) — nếu
	# author khác số tính, một lần lưu scene trong editor sinh diff layout churn.
	var zone_section := ""
	var capturing := false
	for raw_line in (FileAccess.get_file_as_string(HUD_SCENE)).split("\n"):
		if raw_line.begins_with("[node "):
			capturing = raw_line.contains("ZoneReadout")
		elif capturing:
			zone_section += raw_line + "\n"
	check(zone_section.contains("visible = false")
		and zone_section.contains("offset_top = 121.0")
		and zone_section.contains("offset_right = -25.0")
		and zone_section.contains("theme_override_font_sizes/font_size = 13"),
		".tscn author đúng số canvas cơ sở cho ZoneReadout (ẩn sẵn, lưu editor không churn)")
	var zone_stub: Node = (load(STUB_ZONE_GD) as Script).new()
	root.add_child(zone_stub)
	await frames(2)
	check(zone_stub.is_in_group("day_night_zone"),
		"stub zone vào group \"day_night_zone\" qua _ready của nó")
	check(not readout.visible, "stub trong cây nhưng player_inside = false → readout vẫn ẩn")
	zone_stub.set("player_inside", true)
	await frames(2)
	check(readout.visible and readout.text == ZONE_DAY,
		"zone player_inside → readout hiện đúng chuỗi legacy ngày (thực tế \"%s\")" % readout.text)
	dn.set("is_night", true)
	await frames(2)
	check(readout.text == ZONE_NIGHT,
		"DayNight.is_night = true → pha đêm đúng chuỗi legacy (thực tế \"%s\")" % readout.text)
	dn.set("is_night", false)
	await frames(2)
	# Biến thể charge / khóa / đang đổi giờ: đúng chuỗi legacy từng biến thể.
	zone_stub.set("use_charges", true)
	zone_stub.set("charges", 2)
	dn.set("is_switching", true)
	await frames(2)
	check(readout.text == ZONE_SWITCHING,
		"đang đổi giờ → '…' đè cả zone dùng charge (legacy: use_charges AND not switching)")
	dn.set("is_switching", false)
	await frames(2)
	check(readout.text == ZONE_CHARGED,
		"zone dùng charge còn nấc → '[Q] ◆' (thực tế \"%s\")" % readout.text)
	zone_stub.set("charges", 0)
	await frames(2)
	check(readout.text == ZONE_EMPTY, "zone dùng charge hết nấc → '[Q] ◇ cần nạp ở đền'")
	zone_stub.set("locked", true)
	await frames(2)
	check(readout.text == ZONE_LOCKED, "is_locked(pos player) → '[Q khóa trong sương]' đè charge")
	zone_stub.set("locked", false)
	zone_stub.set("use_charges", false)
	await frames(2)
	check(readout.text == ZONE_DAY, "trở lại zone thường → chuỗi [Q] gốc")
	zone_stub.set("player_inside", false)
	await frames(2)
	check(not readout.visible and readout.text == "", "player_inside = false → poll đẩy rỗng → ẩn")
	root.remove_child(zone_stub)
	zone_stub.free()
	await frames(2)
	check(not readout.visible and is_instance_valid(host),
		"stub zone gỡ khỏi cây → group rỗng → readout vẫn ẩn, host không crash")
	dn.set("is_night", false)
	dn.set("is_switching", false)

	print("[14] mở màn lúc ban đêm: bind() khớp ngay đĩa -180 độ không chạy tween")
	dn.set("is_night", true)
	var hud_night := packed.instantiate() as Control
	var host_night: Node = host_script.new()
	var plain_night := Node3D.new()
	host_night.set("hud", hud_night)
	host_night.set("player", plain_night)
	root.add_child(hud_night)
	root.add_child(plain_night)
	root.add_child(host_night)
	var night_indicator := hud_night.get_node("DayNightIndicator")
	var night_pivot := night_indicator.get_node("ApertureClip/DialPivot") as Control
	var night_tween: Variant = night_indicator.get("_dial_tween")
	check(absf(night_pivot.rotation_degrees - (-180.0)) <= 0.1
		and (night_tween == null or not night_tween.is_running()),
		"bind lúc is_night = true khớp ngay -180 độ không chạy tween (góc %.2f)" % night_pivot.rotation_degrees)
	dn.set("is_night", false)
	host_night.free()
	plain_night.free()
	hud_night.free()

	hud.free()
	host.free()
	host2.free()
	stub.free()
	player.free()
	hud3.free()
	host3.free()
	psource.free()
	hud4.free()
	host4.free()
	plain.free()

	_report_and_quit()
