extends SceneTree

## Quái là vật "đặc" với Foxy: chạm / chạy vào người quái không đẩy nó đi, Foxy không đi xuyên qua quái.
##   godot --headless --fixed-fps 60 --path . --script res://tests/enemy_solid_autotest.gd

const ENEMIES := [
	"forest/rabbit", "forest/armored_beetle", "forest/boar", "desert/desert_scarab", "desert/desert_sandstone_golem",
	"swamp/swamp_mire_blob", "mountain/mountain_pangolin", "mountain/mountain_crystal_beast",
	"mountain/mountain_crystal_golem", "mountain/mountain_lava_golem",
	"mountain/mountain_prism_tortoise", "mountain/mountain_spike_roller",
]

var lvl: Node3D
var p: CharacterBody3D
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func put(at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO


## Quái đứng yên, không để ý Foxy
func spawn(path: String, at: Vector3, props := {}) -> ForestEnemy:
	for o in get_nodes_in_group("enemy"):
		(o as Node).free()
	var e: ForestEnemy = (load("res://entities/enemies/%s.gd" % path) as Script).new()
	e.use_type_stats = true
	e.sleep_distance = 0.0
	e.patrol_radius = 0.0
	for k in props:
		e.set(k, props[k])
	lvl.add_child(e)
	e.detect_radius = 0.0
	e._attack_cd = 9999.0
	e.global_position = at
	e.home = at
	return e


func _initialize() -> void:
	lvl = (load("res://tests/foxy_3d_test.tscn") as PackedScene).instantiate()
	for n in ["WaveSpawner", "TrainingDummy", "Wall", "Platform", "HighPlatform", "Pillar"]:
		var c := lvl.get_node_or_null(n)
		if c:
			lvl.remove_child(c)
			c.free()
	_box(Vector3(0, -0.5, 0), Vector3(500, 1, 500))
	root.add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Foxy3D")
	p.set("current_weapon", &"Sword")
	if not p.is_in_group("player"):
		p.add_to_group("player")
	p.set("camera_focus_enabled", false)
	p.get_node("Health").set("immune", true)
	await frames(20)
	for path: String in ENEMIES:
		await t_walk(path)
	await t_slash()
	await t_dash()
	await t_jump_on()
	await t_corner()
	await t_flyer()
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	b.position = at
	lvl.add_child(b)
	return b


## Chạy thẳng vào quái 1,5 s: quái đứng yên, Foxy dừng ở mép người quái
func t_walk(path: String) -> void:
	var e := spawn(path, Vector3(0, 0.05, 0))
	await frames(10)
	put(Vector3(0, 0.05, 3.5))
	var at := e.global_position
	var near := 99.0
	Input.action_press("up")
	for i in 90:
		await physics_frame
		near = minf(near, flat(p.global_position, e.global_position))
	Input.action_release("up")
	var r := e.scaled_radius()
	check(flat(at, e.global_position) < 0.05, "%s: chạy vào không đẩy được (lệch %.2f m)" % [path, flat(at, e.global_position)])
	check(near > r + 0.2 and near < r + 0.9, "%s: Foxy dừng ở mép thân (cách tâm %.2f, thân %.2f)" % [path, near, r])
	await frames(10)


## Chém kiếm / đòn cận chiến vẫn đẩy lùi quái nhỏ như cũ (cảm giác đánh)
func t_slash() -> void:
	print("== Chém")
	p.set("current_weapon", &"Hammer")
	var e := spawn("forest/rabbit", Vector3(0, 0.05, 0))
	put(Vector3(0, 0.05, 20))
	await frames(5)
	e.take_hit(5.0, Vector3(0, 0, -1))
	p.set("current_weapon", &"Sword")
	var back := 0.0
	for i in 30:
		await physics_frame
		back = maxf(back, -e.global_position.z)
	check(back > 0.2, "chém trúng: quái nhỏ vẫn giật lùi (%.2f m)" % back)


## Lướt xuyên được qua quái (né đòn, thoát khi bị vây), quái không xê dịch
func t_dash() -> void:
	print("== Lướt")
	var e := spawn("mountain/mountain_pangolin", Vector3(0, 0.05, 0))
	await frames(5)
	put(Vector3(0, 0.05, 2.2))
	Input.action_press("up")
	await frames(3)
	Input.action_press("dash")
	await frames(2)
	Input.action_release("dash")
	await frames(40)
	Input.action_release("up")
	check(p.global_position.z < -0.5, "lướt xuyên qua quái (z %.2f)" % p.global_position.z)
	check(flat(e.global_position, Vector3.ZERO) < 0.05, "lướt qua không kéo quái theo")
	await frames(30)


## Rơi trúng đầu quái: trượt xuống cạnh, không đứng trên đầu, quái không xê dịch
func t_jump_on() -> void:
	print("== Rơi trúng đầu")
	var e := spawn("mountain/mountain_crystal_golem", Vector3(0, 0.05, 0))
	await frames(5)
	put(Vector3(0.1, 4.5, 0.2))
	await frames(90)
	check(p.global_position.y < 0.2 and flat(p.global_position, e.global_position) > e.scaled_radius() + 0.2,
		"trượt xuống cạnh (y %.2f, cách %.2f)" % [p.global_position.y, flat(p.global_position, e.global_position)])
	check(flat(e.global_position, Vector3.ZERO) < 0.05, "quái không xê dịch")


## Bị ép vào vách: không bị đẩy xuyên vách, đi ngang thoát ra được
func t_corner() -> void:
	print("== Ép vào vách")
	var wall := _box(Vector3(0, 2, 1.5), Vector3(12, 4, 0.4))
	spawn("mountain/mountain_crystal_golem", Vector3(0, 0.05, 0))
	put(Vector3(0.1, 0.05, 0.8))
	await frames(40)
	check(p.global_position.z < 1.3, "không xuyên vách (z %.2f)" % p.global_position.z)
	Input.action_press("right")
	await frames(60)
	Input.action_release("right")
	check(p.global_position.x > 1.5, "đi ngang thoát ra được (x %.2f)" % p.global_position.x)
	wall.queue_free()
	await frames(5)


## Quái bay trên đầu: đi bên dưới được, không đẩy nó
func t_flyer() -> void:
	print("== Quái bay")
	var e := spawn("mountain/mountain_bat", Vector3(0, 1.6, 0), {"hang": false})
	await frames(40)
	var at := e.global_position
	put(Vector3(0, 0.05, 3.0))
	Input.action_press("up")
	await frames(70)
	Input.action_release("up")
	check(p.global_position.z < -1.0, "đi qua bên dưới được (z %.2f)" % p.global_position.z)
	check(flat(at, e.global_position) < 0.1, "không đẩy quái bay (lệch %.2f)" % flat(at, e.global_position))
