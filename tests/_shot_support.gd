extends SceneTree
## Ảnh chụp kiểm tra hiệu ứng quái hỗ trợ (không phải test). xvfb-run godot --path . --script res://tests/_shot_support.gd
var lvl: Node3D
var lab: Node
var p: Node3D

func frames(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	_run.call_deferred()

func one(label: String, pos: Vector3) -> Node3D:
	var r: Array = lab.call("_find_enemy", label)
	var arr: Array = lab.call("spawn", r[0], r[1], r[2])
	var e: Node3D = arr[0]
	e.global_position = pos
	e.set("home", pos)
	if not (label in ["Sứa Khiên", "Đèn Hồn", "Nấm Hồi"]):
		e.set("detect_radius", 0.1)
	return e

func shot(name: String) -> void:
	await frames(3)
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("/tmp/claude-0/shots/%s.png" % name)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	lvl = load("res://levels/test/enemy_lab.tscn").instantiate()
	root.add_child(lvl)
	lab = lvl.get_node("Lab")
	p = lvl.get_node("Player")
	p.get_node("Health").set("immune", true)
	(lab.get("_panel") as Control).visible = false
	await frames(30)
	p.global_position = Vector3(0, 0.3, 6.5)
	p.set("camera_focus_enabled", false)
	# Sứa Khiên + Golem + Bọ giáp
	var g := one("Golem", Vector3(-2, 0.05, 2.5))
	var b := one("Bọ giáp", Vector3(2.5, 0.05, 2.5))
	var j := one("Sứa Khiên", Vector3(0, 0.05, 0.5))
	j.set("_shield_t", 0.0)
	b.call("take_hit", 6.0, Vector3(0, 0, -1))
	await frames(150)
	await shot("jelly_shield")
	g.call("take_hit", 6.0, Vector3(0, 0, -1))
	await frames(4)
	await shot("jelly_shield_hit")
	lab.call("_clear")
	await frames(10)
	# Đèn Hồn + 2 Bọc Bùn mất máu
	var m1 := one("Bọc Bùn", Vector3(-2, 0.05, 2.5))
	var m2 := one("Bọc Bùn", Vector3(2, 0.05, 2.5))
	m1.call("take_hit", 60.0, Vector3(0, 0, -1))
	m2.call("take_hit", 60.0, Vector3(0, 0, -1))
	one("Đèn Hồn", Vector3(0, 0.05, 0.5))
	await frames(100)
	await shot("lantern_tethers")
	lab.call("_clear")
	await frames(10)
	# Nấm Hồi: sương hồi máu + số sát thương / hồi máu
	var r1 := one("Thỏ", Vector3(-2, 0.05, 2.5))
	var r2 := one("Lợn rừng", Vector3(2, 0.05, 2.5))
	r1.call("take_hit", 50.0, Vector3(0, 0, -1))
	r2.call("take_hit", 90.0, Vector3(0, 0, -1))
	var sp := one("Nấm Hồi", Vector3(0, 0.05, 0.5))
	sp.set("detect_radius", 20.0)
	await frames(150)
	r2.call("take_hit", 13.0, Vector3(0, 0, -1))
	r1.call("take_hit", 13.0, Vector3(0, 0, -1))
	await frames(3)
	var dn = root.get_node_or_null("DamageNumbers")
	print("SHOT entries ", dn.get("_entries").size() if dn else -1)
	for e in dn.get("_entries"):
		print("SHOT ", e.label.text, " vis ", e.label.visible, " pos ", e.label.position)
	await shot("spore_fog")
	quit(0)
