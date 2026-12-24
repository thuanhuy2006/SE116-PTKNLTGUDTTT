extends SceneTree

## Vô Tận chơi mượt + các lỗi tìm ra lúc đo 12/2026: Echo Dự Bị chém trúng qua vùng nhận đòn, Đèn Hồn mất đồng đội giữa chừng,
## quái cả Giai đoạn chuẩn bị sẵn ở màn tải, còn cuốn sổ lúc đánh.
##   godot --headless --fixed-fps 60 --path . --script res://tests/endless_smooth_autotest.gd

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1152, 648)
	var erm := root.get_node("EndlessRunManager")
	erm.start_new_run(3)
	erm.stage = 5
	erm.unlocked_weapons.assign([&"Sword", &"Gun"])
	erm.current_weapon = &"Sword"
	erm.main_echo = "echo_gun"
	erm.unlocked_echoes.assign(["echo_gun", "echo_sword"])
	erm.sub_echoes.assign(["echo_sword"])
	erm.state = erm.RunState.SHOP
	change_scene_to_file("res://levels/endless/endless_arena.tscn")
	await frames(40)
	var a: Node = current_scene
	var p: Node = a.player
	var mod: Node = p.combat_modifier
	paused = false

	# --- Echo Dự Bị: kiếm chém trúng thì tín hiệu mang VÙNG NHẬN ĐÒN, không phải con quái
	mod.echo_squad.auto_cast = false
	mod.crit_chance = 0.0
	mod.atk_mult = 3.0
	var e: Node3D = a.director._spawn(a.director.pool.of_tier(0)[0], Vector3(0, 0.3, 3))
	e.set_physics_process(false)
	e.set("max_hp", 99999.0)
	e.set("hp", 99999.0)
	await frames(3)
	var area: Node = e.find_children("*", "HurtArea3D", true, false)[0]
	mod.echo_squad._sub_cds.clear()
	var before: float = e.get("hp")
	p.attack_landed.emit(area)
	check(before - float(e.get("hp")) > 1.0, "Echo Dự Bị đánh kèm nhát chém → quái mất máu (%.1f)" % (before - float(e.get("hp"))))
	check(not bool(mod._in_proc), "đòn kèm xong, đòn sau vẫn được cộng Sát thương")
	e.free()

	# --- Đèn Hồn: đồng đội đang nối dây biến mất
	var lamp: Node3D = load("res://entities/enemies/swamp/swamp_lantern_keeper.gd").new()
	a.add_child(lamp)
	var pal: Node3D = load("res://entities/enemies/forest/spider.gd").new()
	a.add_child(pal)
	await frames(2)
	lamp.set_physics_process(false)
	lamp._tethers.append(pal)
	lamp._tether_mesh[pal] = lamp.make_tether(Color.GREEN, 0.05)
	pal.free()
	lamp._retether_t = 99.0
	lamp._update_tethers(0.016)
	check(lamp._tethers.is_empty() and lamp._tether_mesh.is_empty(), "đồng đội biến mất → dây gỡ sạch, không báo lỗi")
	lamp.free()

	# --- quái cả Giai đoạn: lập kế hoạch + nạp sẵn ở màn tải
	var d: Node = a.director
	var kinds: Array = d.prepare_stage(5, 1)
	check(kinds.size() >= 4, "Giai đoạn 5 cần %d loại quái" % kinds.size())
	var held: Array = a._make_ready(kinds)
	var cold: Array = kinds.filter(func(k: Dictionary) -> bool: return not ResourceLoader.has_cached(String(k.script)))
	check(cold.is_empty() and not held.is_empty(), "script của mọi loại đã nạp %s" % [cold])
	var uncached := 0
	for k: Dictionary in kinds:
		var probe: Object = load(String(k.script)).new()
		var mp := String(probe.get("model_path"))
		if mp != "" and not ResourceLoader.has_cached(mp):
			uncached += 1
		probe.free()
	check(uncached == 0, "model của mọi loại đã nạp (thiếu %d)" % uncached)
	var ids := kinds.map(func(k: Dictionary) -> String: return k.id)
	for r in [1, 2, 3, 4]:
		d.start_wave(5, r)
		check(d.last_plan.all(func(k: Dictionary) -> bool: return k.id in ids), "trận 5-%d chỉ gọi quái đã chuẩn bị" % r)
		d.clear_wave()
	erm.unlocked_weapons.assign([&"Gun"])
	for i in 12:
		d.prepare_stage(4, 1)
		d.start_wave(4, 1 + i % 4)
		if d.last_plan.any(func(k: Dictionary) -> bool: return String(k.get("immune_to", "")) == "Gun"):
			check(false, "chỉ có Súng mà vẫn gọi quái miễn nhiễm Súng")
		d.clear_wave()
	check(true, "chỉ có một vũ khí: không gọi quái miễn nhiễm vũ khí đó")
	erm.unlocked_weapons.assign([&"Sword", &"Gun"])

	# --- điện thoại: màn tải chỉ nạp quái trận sắp đánh, phần còn lại nạp dần lúc bảng chọn / Cửa hàng đang mở
	d.prepare_stage(6, 2)
	var first: Array = d.kinds_of_round(2)
	check(first.size() > 0 and first.size() < d.prepared_kinds.size(), "trận 6-2 cần %d / %d loại" % [first.size(), d.prepared_kinds.size()])
	a._load_left = d.prepared_kinds.duplicate()
	var before_n: int = a._load_left.size()
	a._load_rest()
	await create_timer(1.0, true, false, true).timeout
	check(a._load_left.size() == before_n, "không mở bảng nào: chưa nạp (khỏi khựng lúc chạy)")
	a.open_shop()
	await create_timer(1.6, true, false, true).timeout
	check(a._load_left.size() < before_n, "mở Cửa hàng: nạp dần (còn %d)" % a._load_left.size())
	a.close_ui()
	a._load_left.clear()

	# --- cuốn sổ: B vẫn mở Cửa hàng để xem lúc đang đánh → phải còn dấu nhắc
	a.start_round()
	await frames(5)
	var fx := root.find_children("HudFeedback", "", true, false)[0] as Control
	check((fx.get("bag") as Control).visible, "đang đánh: còn cuốn sổ")
	var echo := root.find_children("EchoHudBox", "", true, false)[0] as Control
	check(not echo.get_global_rect().intersects((fx.get("bag") as Control).get_global_rect()), "Echo không đè cuốn sổ (%s / %s)" % [echo.get_global_rect(), (fx.get("bag") as Control).get_global_rect()])
	print("KẾT QUẢ: %d FAIL" % fails)
	quit(1 if fails > 0 else 0)
