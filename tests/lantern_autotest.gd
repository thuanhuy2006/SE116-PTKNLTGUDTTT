extends SceneTree
# Kiểm tra tự động màn thử Đèn đảo nghịch (levels/test/lantern_test.tscn).
# Chạy: godot --headless --fixed-fps 60 --script res://tests/lantern_autotest.gd -- all
# Test: zone (ô gần đổi, ô xa không), key (phím F), bridge (qua cầu hai màu, tắt đèn giữa không trung),
#       fuel (hết dầu tự tắt, chưa thắp lại được), thorn (ngày: gai quanh Foxy rút), night (đêm: bậc Mặt trời
#       rắn + gai quanh Foxy mọc), wall (tường Mặt trời mở trong vùng đèn)

var lvl: Node3D
var p: CharacterBody3D
var lan
var dn


func _initialize() -> void:
	var which := OS.get_cmdline_user_args()[0]
	lvl = load("res://levels/test/lantern_test.tscn").instantiate()
	get_root().add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	lan = p.get_node("InversionLantern")
	dn = get_root().get_node("DayNight")
	await frames(10)
	var names := ["zone", "key", "bridge", "fuel", "thorn", "night", "wall"] if which == "all" else [which]
	var fails := 0
	for n in names:
		await reset()
		var ok: bool = await call("t_" + n)
		print("RESULT ", n, " ", "PASS" if ok else "FAIL", " pos=", p.global_position.snapped(Vector3.ONE * 0.1), " hp=", p.get_node("Health").hp)
		if not ok:
			fails += 1
	print("DONE fails=", fails)
	quit()


func frames(n: int) -> void:
	for i in n:
		await physics_frame

func secs(s: float) -> void:
	await frames(int(s * 60))

func tp(x: float, y: float, z := 0.0) -> void:
	p.global_position = Vector3(x, y + 0.2, z)
	p.velocity = Vector3.ZERO
	p.get_node("Health").heal_full()
	await frames(10)

func reset() -> void:
	for a in ["left", "right", "up", "down", "jump"]:
		Input.action_release(a)
	lan.set_lit(false)
	lan.fuel = lan.max_fuel
	if dn.is_night:
		dn.set_night(false)
		await secs(2.5)
	await tp(-2, 0)
	await secs(0.3)

func obj(path: String) -> Node:
	return lvl.get_node(path)


func t_zone() -> bool:
	await tp(3, 0)
	var before: bool = obj("Bridge/Moon0").is_active
	lan.set_lit(true)
	await secs(0.4)
	var near: bool = obj("Bridge/Moon0").is_active      # cách 2 m → rắn
	var far: bool = obj("Bridge/Moon2").is_active       # cách 6 m → vẫn mờ
	lan.set_lit(false)
	await secs(0.4)
	var after: bool = obj("Bridge/Moon0").is_active
	print("  zone before=", before, " near=", near, " far=", far, " after=", after)
	return not before and near and not far and not after


func t_key() -> bool:
	var ev := InputEventAction.new()
	ev.action = "lantern"
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(3)
	var ev2 := InputEventAction.new()
	ev2.action = "lantern"
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await frames(3)
	return lan.lit


func t_bridge() -> bool:
	# Ban ngày: thắp đèn đi qua phần Mặt trăng, nhảy ở chỗ giao và tắt đèn giữa không trung
	await tp(2, 0)
	lan.set_lit(true)
	await secs(0.3)
	Input.action_press("right")
	while p.global_position.x < 14.6:
		await frames(1)
		if p.global_position.y < -1.5:
			print("  rơi ở x=", p.global_position.x)
			Input.action_release("right")
			return false
	Input.action_press("jump")
	await frames(8)
	Input.action_release("jump")
	lan.set_lit(false)
	var t := 0
	while p.global_position.x < 30.0 and t < 600:
		await frames(1)
		t += 1
		if p.global_position.y < -1.5:
			print("  rơi ở phần Mặt trời x=", p.global_position.x)
			Input.action_release("right")
			return false
	Input.action_release("right")
	return p.global_position.x >= 30.0 and p.global_position.y > -0.5


func t_fuel() -> bool:
	lan.set_lit(true)
	await secs(lan.max_fuel + 0.5)
	var off: bool = not lan.lit
	lan.set_lit(true)   # chưa đủ dầu → không thắp được
	var still_off: bool = not lan.lit
	await secs(1.0)
	lan.set_lit(true)   # đã nạp ~1,5 s dầu
	var relit: bool = lan.lit
	print("  fuel off=", off, " still_off=", still_off, " relit=", relit)
	return off and still_off and relit


func t_thorn() -> bool:
	await tp(31, 0)
	var grown: bool = obj("Thorns/Thorn0_1").is_active
	lan.set_lit(true)
	await secs(0.5)
	var near: bool = obj("Thorns/Thorn0_1").is_active   # (33,0) cách 2 m → rút
	var far: bool = obj("Thorns/Thorn4_1").is_active    # (41,0) → vẫn mọc
	# Đi xuyên thảm gai trong vùng đêm
	Input.action_press("right")
	var t := 0
	while p.global_position.x < 39.0 and t < 300:
		await frames(1)
		t += 1
	Input.action_release("right")
	var hp: int = p.get_node("Health").hp
	print("  thorn grown=", grown, " near=", near, " far=", far, " hp=", hp)
	return grown and not near and far and hp == p.get_node("Health").max_hp


func t_night() -> bool:
	# Ban đêm: gai rút, bậc Mặt trời mờ. Nhảy rồi thắp đèn giữa không trung → bậc rắn, đáp lên bậc
	dn.set_night(true)
	await secs(2.5)
	await tp(40, 0)
	var step_off: bool = not obj("SunStep").is_active
	var thorn_off: bool = not obj("Thorns/Thorn3_1").is_active
	Input.action_press("right")
	Input.action_press("jump")
	await frames(10)
	lan.set_lit(true)
	await frames(14)
	Input.action_release("jump")
	await secs(0.6)
	Input.action_release("right")
	var step_on: bool = obj("SunStep").is_active
	var thorn_on: bool = obj("Thorns/Thorn4_1").is_active   # (41,0) cạnh bậc → mọc lại
	var on_step: bool = p.global_position.y > 1.8
	lan.set_lit(false)
	await secs(0.5)
	print("  night step_off=", step_off, " thorn_off=", thorn_off, " step_on=", step_on, " thorn_on=", thorn_on, " on_step=", on_step)
	return step_off and thorn_off and step_on and thorn_on and on_step


func t_wall() -> bool:
	await tp(48, 4)
	var closed: bool = obj("SunWall").is_active
	lan.set_lit(true)
	await secs(0.4)
	var opened: bool = not obj("SunWall").is_active
	Input.action_press("right")
	await secs(1.2)
	Input.action_release("right")
	print("  wall closed=", closed, " opened=", opened)
	return closed and opened and p.global_position.x > 52.0
