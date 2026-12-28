extends SceneTree
## Đi từ map rừng qua Cổng Rễ (RegionTravel) vào màn boss → lời thoại vẫn bật, hạ boss có đủ 3 đoạn
## boss_down → sylph_gift → fan_gift. Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_region_dialogue_autotest.gd
var started: Array = []
func _initialize() -> void:
	set_meta("dialogue_test", true)
	_run.call_deferred()

func adv() -> void:
	var ev := InputEventAction.new()
	ev.action = "interact"; ev.pressed = true
	Input.parse_input_event(ev)
	for i in 3: await process_frame
	ev = ev.duplicate(); ev.pressed = false
	Input.parse_input_event(ev)
	for i in 3: await process_frame

func _run() -> void:
	var sm := root.get_node("SaveManager")
	sm.call("set_value", "resume", "checkpoint", null)
	sm.call("set_value", "progress", "weapon_fan", null)
	var dm := root.get_node("DialogueManager")
	dm.dialogue_started.connect(func(id: String) -> void: started.append(id))
	change_scene_to_file("res://levels/forest/forest.tscn")
	for i in 60: await process_frame
	for k in 30: await adv()
	# Bỏ qua bước hướng dẫn (forest.guide_move) đang giữ tạm dừng trước khi qua Cổng Rễ
	if bool(dm.call("is_guiding")):
		for i in 25: await process_frame
		var skip := InputEventAction.new()
		skip.action = "ui_cancel"; skip.pressed = true
		Input.parse_input_event(skip)
		for i in 3: await process_frame
		skip = skip.duplicate(); skip.pressed = false
		Input.parse_input_event(skip)
		for i in 2: await process_frame
	var portal := current_scene.find_child("TreeTunnel_ToBoss", true, false)
	print("portal ", portal, " dm active in forest=", dm.call("is_active"))
	var region_travel: Script = load("res://components/region_travel.gd")
	region_travel.call("go", portal, "res://levels/forest/forest_boss.tscn", "SpawnPoint")
	for i in 200: await process_frame
	var lvl := current_scene
	print("now ", lvl.name, " dm active=", dm.call("is_active"), " map=", dm.get("map_key"))
	var p: Node3D = lvl.get("player")
	var boss: Node3D = lvl.get_node("Gameplay/Elderroot")
	p.global_position = Vector3(0, 0.3, 7)
	for i in 900:
		await process_frame
		if int(boss.get("state")) == 2: break
	boss.set("thresholds", PackedFloat32Array())
	boss.set("drain_at", 0.0)
	boss.call("take_hit", 5000.0, Vector3.FORWARD)
	for k in 1200:
		await process_frame
		if k % 20 == 0:
			var box = root.get_node_or_null("DialogueBox")
			if box and box.call("is_open"):
				await adv()
	var ok: bool = started.has("forest.boss_down") and started.has("forest.sylph_gift") and started.has("forest.fan_gift")
	region_travel.call("clear_kept")
	for i in 3: await process_frame
	print("CHECK region_travel_boss_story ", "PASS" if ok else "FAIL", "  ", started)
	print("DONE fails=%d" % (0 if ok else 1))
	quit(0 if ok else 1)
