extends SceneTree
# Kiểm tra map rừng: rơi xuống nước (suối, sông, hồ) → về checkpoint; đi trên cầu / đá kê / lội sát bờ không sao;
# mép bản đồ (dải đất phía nam Thung lũng giữa suối – hồ – sông) có tường chặn, không rơi ra khỏi bản đồ.
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/water_edge_autotest.gd

var lvl: Node3D
var p: CharacterBody3D
var fails := 0


func _initialize() -> void:
	lvl = load("res://levels/forest/forest.tscn").instantiate()
	get_root().add_child(lvl)
	p = lvl.get("player")
	p.set("camera_focus_enabled", false)
	await frames(10)
	await run()
	print("DONE fails=", fails)
	quit()


func check(name: String, ok: bool, info := "") -> void:
	print("CHECK ", name, " ", "PASS" if ok else "FAIL", "  ", info)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## Thả Foxy ở (x, z) cao hơn mặt đất 1 m, chờ `secs` – trả về đã chạm KillZone chưa
func drop_at(x: float, z: float, secs := 2.0, y_override := -INF) -> bool:
	await frames(80)   # chờ Level hồi sinh xong lần trước
	var t := lvl.get_node("Terrain")
	var y: float = t.call("height_at", x, z) if t else 2.0
	if y_override > -INF:
		y = y_override
	p.show()
	p.set_physics_process(true)
	p.global_position = Vector3(x, y + 1.0, z)
	p.velocity = Vector3.ZERO
	var hidden := false
	for k in int(secs * 60):
		await physics_frame
		hidden = hidden or not p.visible   # Level giấu Foxy khi chạm KillZone rồi đưa về checkpoint
	var back := Vector2(p.global_position.x - x, p.global_position.z - z).length() > 5.0
	return hidden or back


func run() -> void:
	check("creek", await drop_at(48, 141))
	check("river_upper", await drop_at(148, 70))
	check("river_basin", await drop_at(147, 100))
	check("river_south", await drop_at(150, 145))
	check("lake", await drop_at(146, 126))
	check("spring", await drop_at(150, 34))
	check("bridge_safe", not await drop_at(148, 106, 2.0, 1.2))   # mặt cầu ở cao độ bờ
	check("bank_safe", not await drop_at(30, 132))
	# dải đất phía nam Thung lũng: chạy ra mép nam bản đồ (cả nhảy + lướt) → bị tường chặn, không rơi
	var safe := not await drop_at(138, 146, 0.5)
	Input.action_press("down")
	for i in 6:
		Input.action_press("jump")
		await frames(6)
		Input.action_press("dash")
		await frames(4)
		Input.action_release("jump")
		Input.action_release("dash")
		await frames(30)
	Input.action_release("down")
	check("south_edge_blocked", safe and p.visible and p.global_position.y > 0.0 and p.global_position.z < 153.0,
		"pos=%s" % p.global_position)

