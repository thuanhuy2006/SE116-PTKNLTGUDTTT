extends SceneTree
## Búa: đang đánh thường (kể cả bấm chém liên tục) thì lướt né được ngay. In thời gian chờ từ lúc bấm lướt tới lúc lướt.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/hammer_dash_autotest.gd

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func act(a: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	Input.parse_input_event(e)


func _run() -> void:
	var w := Node3D.new()
	root.add_child(w)
	current_scene = w
	var fl := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(80, 1, 80)
	cs.shape = bx
	cs.position.y = -0.5
	fl.add_child(cs)
	w.add_child(fl)
	var p: CharacterBody3D = load("res://entities/player_3d/foxy_3d.tscn").instantiate()
	w.add_child(p)
	for i in 30:
		await physics_frame
	for weapon: StringName in [Foxy3D.WEAPON_HAMMER, Foxy3D.WEAPON_SWORD]:
		for at: int in [4, 10, 18, 26, 34, 42, 50]:       # khung bấm lướt tính từ nhát đầu, vẫn bấm chém dồn dập
			p.call("switch_weapon", weapon)
			p.set("stamina", 60.0)
			p.global_position = Vector3(0, 0.1, 0)
			for i in 70:
				await physics_frame
			var st := func() -> String: return String((p.get("fsm").current_state as Node).name).to_lower()
			var wait := -1
			for i in 160:
				if i % 6 == 0:
					act("attack", true)
				elif i % 6 == 2:
					act("attack", false)
				if i == at:
					act("dash", true)
				elif i == at + 3:
					act("dash", false)
				await physics_frame
				if i >= at and st.call() == "dash":
					wait = i - at
					break
			act("attack", false)
			act("dash", false)
			var ok := wait >= 0 and wait <= 3
			print("  %s  %s bấm lướt ở %.2f s → lướt sau %s" % ["OK  " if ok else "FAIL", weapon, at / 60.0, "%.2f s" % (wait / 60.0) if wait >= 0 else "KHÔNG"])
			fails += int(not ok)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
