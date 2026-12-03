extends SceneTree
# Tái đấu boss Rừng (đã có Quạt từ lần trước): không cốt truyện / không trao Quạt / không Lõi Sự sống – chỉ rơi nguyên
# liệu + Cổng Rễ. (Nguyên liệu rơi / hạt mầm → nguyên liệu: kiểm bằng tests/seed_material_check.tscn – AmberPickup
# không biên dịch được khi chạy --script.)
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_boss_rematch_autotest.gd

var fails := 0


func check(n: String, ok: bool, info := "") -> void:
	print("CHECK ", n, " ", "PASS" if ok else "FAIL", "  ", info)
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var sm := root.get_node("SaveManager")
	var had: Variant = sm.call("get_value", "progress", "weapon_fan", null)
	sm.call("set_value", "progress", "weapon_fan", true)
	var lvl: Node3D = load("res://levels/forest/forest_boss.tscn").instantiate()
	root.add_child(lvl)
	var p: CharacterBody3D = lvl.get_node("Player")
	p.set("camera_focus_enabled", false)
	var boss: Node3D = lvl.get_node("Gameplay/Elderroot")
	await frames(10)
	p.global_position = Vector3(0, 0.3, 7)
	for i in 900:
		await physics_frame
		if int(boss.get("state")) == ElderrootBoss.State.CHASE:
			break
	boss.set("thresholds", PackedFloat32Array())
	boss.set("drain_at", 0.0)
	boss.call("take_hit", 5000.0, Vector3.FORWARD)
	var exit: Node = null
	for i in 900:
		await physics_frame
		exit = lvl.get_node_or_null("Gameplay/RootExit")
		if exit:
			break
	await frames(30)
	var goal := lvl.get_node("Gameplay/Goal_LifeCore")
	check("rematch_exit", exit != null and bool(goal.get("monitoring")))
	check("rematch_no_weapon_no_core", lvl.get_node_or_null("Gameplay/WeaponReward") == null and lvl.get_node_or_null("Gameplay/LifeCore") == null
		and lvl.get_node_or_null("Gameplay/SylphGiftWind") == null and not bool(p.get("cinematic_lock")))
	sm.call("set_value", "progress", "weapon_fan", had)
	lvl.queue_free()
	await frames(5)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
