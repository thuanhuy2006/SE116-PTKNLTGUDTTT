extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động cầu nối HUD legacy (JR2 — brain/tracks/jungle-hud-replacement/tickets.md; ADR 0003; seam S2).
## hud_host.gd tham gia group "hud" VÔ ĐIỀU KIỆN rồi chuyển tiếp ba phương thức legacy
## flash_message / show_hint / hide_hint sang setter của GameHud; _process poll group "arena"
## mỗi khung rồi đẩy chuỗi counter compose sẵn phía host, đúng định dạng legacy jungle_hud.gd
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
## → ẩn; [6] host thiếu hud ref: _ready + các lời gọi không crash (guard null).

const HUD_SCENE := "res://ui/hud/game_hud.tscn"
const HOST_GD := "res://ui/hud/hud_host.gd"
const STUB_GD := "res://tests/arena_stub.gd"

const HINT_TEXT := "Chém dây leo 2 lần để qua"
## Chuỗi mẫu chốt cứng từ legacy (jungle_hud.gd._process) — KHÔNG compose lại trong test.
const COUNTER_3 := "Đấu trường – còn 3 quái"
const COUNTER_1 := "Đấu trường – còn 1 quái"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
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

	hud.free()
	host.free()
	host2.free()
	stub.free()
	player.free()

	_report_and_quit()
