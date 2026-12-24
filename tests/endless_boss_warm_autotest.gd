extends SceneTree

## Dịch dần vật liệu của Boss lúc Cửa hàng đang mở (EndlessArena._warm_boss_set → ShaderWarmup.trickle):
## chỉ chạy khi có bảng đang mở, dừng khi đóng, xong thì tự dọn, không để lại Boss mẫu trong sân.
##   godot --headless --fixed-fps 60 --path . --script res://tests/endless_boss_warm_autotest.gd

const UIFlow := preload("res://entities/endless/endless_ui_flow.gd")

var passes := 0
var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	passes += int(ok)
	fails += int(not ok)
	print("  PASS  " if ok else "  FAIL  ", label)


func steps(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var erm := root.get_node("EndlessRunManager")
	var keep: Dictionary = {}
	var cfg: ConfigFile = root.get_node("SaveManager").get("_cfg")
	if cfg.has_section("endless_run"):
		for k in cfg.get_section_keys("endless_run"):
			keep[k] = cfg.get_value("endless_run", k)
	for kind: StringName in [&"pharaoh", &"elderroot", &"mire", &"dragon"]:
		erm.start_new_run(4)
		change_scene_to_file("res://levels/endless/endless_arena.tscn")
		await steps(30)
		var a := current_scene
		erm.unlocked_weapons.assign([&"Sword"])
		erm.stage_boss = kind
		erm.state = erm.RunState.SHOP
		set_meta("warmup_test", true)
		a.open_shop().close()
		paused = false
		for i in 10:      # đóng mọi bảng đang mở (bảng chọn đầu lượt, Cửa hàng)
			var m := UIFlow.find_open_modal(a)
			if m == null:
				break
			m.close()
			paused = false
			await steps(20)
		check(UIFlow.find_open_modal(a) == null, "%s: mọi bảng đã đóng" % kind)
		a._warmed_boss = &""
		a._load_boss_set()
		await steps(40)
		check(not a.has_node("ShaderTrickle"), "%s: chưa mở bảng nào thì chưa dịch" % kind)
		var shop: Control = a.open_shop()
		for i in 120:
			await process_frame
			if a.has_node("ShaderTrickle"):
				break
		check(a.has_node("ShaderTrickle"), "%s: mở Cửa hàng → bắt đầu dịch dần" % kind)
		await steps(6)
		shop.close()
		paused = false
		await steps(3)
		var stats: Dictionary = ShaderWarmup.bg_stats
		var at: int = stats["done"]
		await steps(30)
		check(int(ShaderWarmup.bg_stats["done"]) <= at + 4, "%s: đóng Cửa hàng → ngưng (%d / %d)" % [kind, ShaderWarmup.bg_stats["done"], stats["items"]])
		a.open_shop()
		for i in 1500:
			await process_frame
			if not a.has_node("ShaderTrickle"):
				break
		check(not a.has_node("ShaderTrickle") and int(ShaderWarmup.bg_stats["done"]) == int(ShaderWarmup.bg_stats["items"]) and int(ShaderWarmup.bg_stats["items"]) > 10,
			"%s: dịch xong %d vật liệu rồi tự dọn" % [kind, ShaderWarmup.bg_stats["items"]])
		check(a.find_children("*", "EndlessBossSet", true, false).is_empty() and get_first_node_in_group("boss") == null, "%s: không để lại Boss mẫu" % kind)
		remove_meta("warmup_test")
		paused = false
		a.free()
	erm.leave_run()
	var sm := root.get_node("SaveManager")
	for k in keep:
		sm.set_value("endless_run", k, keep[k])
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, fails])
	quit(0 if fails == 0 else 1)
