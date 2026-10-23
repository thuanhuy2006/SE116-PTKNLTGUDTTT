class_name LanternTestBuilder
extends RefCounted

## Dựng màn thử đèn đảo nghịch: levels/test/lantern_test.tscn
## Màn chạy dọc trục +X:
##   A  bệ xuất phát (x -6..4)
##   1  "Cầu hai màu": 6 ô Mặt trăng (NIGHT) rồi 6 ô Mặt trời (DAY), x 4..28, dưới là vực
##   B  bệ (x 28..44) có thảm gai (ban ngày mọc) x 32..42, cuối thảm là bậc Mặt trời cao 2 m
##   C  gờ cao 4 m (x 44..58) có bức tường Mặt trời (ban ngày chặn đường)

const OUTPUT := "res://levels/test/lantern_test.tscn"

var _root: Node3D


func build(output := OUTPUT) -> Error:
	_root = Node3D.new()
	_root.name = "LanternTest"
	_root.set_script(load("res://scripts/level.gd"))

	_env()
	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = Vector3(-2, 0.5, 0)
	_add(_root, spawn)

	var world := Node3D.new()
	world.name = "World"
	_add(_root, world)
	var stone := _mat(Color(0.45, 0.5, 0.42))
	var grass := _mat(Color(0.35, 0.6, 0.32))
	# Bệ (mặt trên ở top)
	_platform(world, "A", Vector3(-6, 0, -4), Vector3(4, 0, 4), 0.0, grass, stone)
	_platform(world, "B", Vector3(28, 0, -3), Vector3(44, 0, 3), 0.0, grass, stone)
	_platform(world, "C", Vector3(44, 0, -3), Vector3(60, 0, 3), 4.0, grass, stone)

	# 1. Cầu hai màu
	var bridge := Node3D.new()
	bridge.name = "Bridge"
	_add(_root, bridge)
	for i in 12:
		var day := i >= 6
		_add(bridge, TimeTile.make("%s%d" % ["Sun" if day else "Moon", i], Vector3(5 + i * 2, -0.25, 0), Vector3(2, 0.5, 2), day))

	# 2. Thảm gai (mảnh 2×2 m để đèn tác dụng từng mảnh) + bậc Mặt trời
	var thorns := Node3D.new()
	thorns.name = "Thorns"
	_add(_root, thorns)
	for ix in 5:
		for iz in 3:
			_add(thorns, ThornVine.make_ground("Thorn%d_%d" % [ix, iz], Vector3(33 + ix * 2, 0.0, -2 + iz * 2), Vector2(2, 2), Vector3(-1, 0, 0)))
	_add(_root, TimeTile.make("SunStep", Vector3(43, 1.0, 0), Vector3(2, 2, 6), true))

	# 3. Tường Mặt trời trên gờ C (ban ngày chặn, ban đêm biến mất)
	_add(_root, TimeTile.make("SunWall", Vector3(51, 6.0, 0), Vector3(1, 4, 6), true, false))

	# Checkpoint + vực
	_checkpoint(Vector3(30, 0, 0))
	_checkpoint(Vector3(46, 4, 0))
	var kz := Area3D.new()
	kz.name = "KillZone"
	kz.set_script(load("res://components/kill_zone.gd"))
	kz.position = Vector3(25, -10, 0)
	var ks := CollisionShape3D.new()
	ks.name = "Shape"
	var kb := BoxShape3D.new()
	kb.size = Vector3(120, 2, 60)
	ks.shape = kb
	kz.add_child(ks)
	_add(_root, kz)

	# Bảng gợi ý
	var signs := Node3D.new()
	signs.name = "Signs"
	_add(_root, signs)
	_sign(signs, Vector3(-1, 2.6, -3), "F: thắp / tắt Đèn đảo nghịch   ·   U: đổi ngày / đêm\nĐèn đảo giờ trong vùng quanh Foxy (đêm → ngày, ngày → đêm)")
	_sign(signs, Vector3(16, 2.2, -2), "Cầu hai màu: ô xanh = Mặt trăng (đêm), ô vàng = Mặt trời (ngày)\nĐổi đèn giữa không trung khi qua chỗ giao")
	_sign(signs, Vector3(36, 2.6, -3.5), "Gai mọc ban ngày. Bậc vàng chỉ rắn ban ngày…")
	_sign(signs, Vector3(51, 9.0, -3), "Tường Mặt trời: tạo bóng đêm để đi xuyên")
	_sign(signs, Vector3(57, 6.2, 0), "Hết màn thử ✓")

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://ui/forest_hud.gd"))
	_add(_root, hud)

	var bullets := Node3D.new()
	bullets.name = "Bullets"
	_add(_root, bullets)

	var player: Node3D = load("res://entities/player/player.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	_root.add_child(player)
	player.owner = _root
	var lantern := InversionLantern.new()
	lantern.name = "InversionLantern"
	player.add_child(lantern)
	lantern.owner = _root

	_root.set("player", player)
	_root.set("spawn_point", spawn)

	var ps := PackedScene.new()
	var err := ps.pack(_root)
	if err != OK:
		return err
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output.get_base_dir()))
	err = ResourceSaver.save(ps, output)
	_root.free()
	return err


func _env() -> void:
	var env_node := Node3D.new()
	env_node.name = "Environment"
	_add(_root, env_node)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.position = Vector3(0, 30, 0)
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	sun.set_script(load("res://scripts/day_night_cylce.gd"))
	_add(env_node, sun)
	sun.set("sun", sun)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sky.sky_material = sm
	env.background_mode = Environment.BG_COLOR   # camera nhìn xuống: nền vực màu tối thay vì nửa dưới bầu trời
	env.background_color = Color(0.13, 0.16, 0.22)
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.53
	env.ambient_light_energy = 0.72
	we.environment = env
	_add(env_node, we)


func _platform(parent: Node, n: String, a: Vector3, b: Vector3, top: float, top_mat: Material, side_mat: Material) -> void:
	var depth := 6.0
	var size := Vector3(b.x - a.x, top + depth, b.z - a.z)
	var center := Vector3((a.x + b.x) / 2.0, top - size.y / 2.0, (a.z + b.z) / 2.0)
	var body := StaticBody3D.new()
	body.name = "Platform" + n
	body.position = center
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.set_surface_override_material(0, side_mat)
	body.add_child(mi)
	var lid := MeshInstance3D.new()
	lid.name = "Grass"
	var lm := BoxMesh.new()
	lm.size = Vector3(size.x, 0.1, size.z)
	lid.mesh = lm
	lid.position.y = size.y / 2.0 - 0.04
	lid.set_surface_override_material(0, top_mat)
	body.add_child(lid)
	_add(parent, body)


func _checkpoint(pos: Vector3) -> void:
	var cp := Area3D.new()
	cp.name = "Checkpoint%d" % int(pos.x)
	cp.set_script(load("res://components/checkpoint.gd"))
	cp.position = pos
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(2, 2, 6)
	cs.shape = bs
	cs.position.y = 1.0
	cp.add_child(cs)
	_add(_root, cp)


func _sign(parent: Node, pos: Vector3, text: String) -> void:
	var l := Label3D.new()
	l.name = "Sign%d" % parent.get_child_count()
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 40
	l.outline_size = 10
	l.pixel_size = 0.006
	l.modulate = Color(1, 0.97, 0.85)
	_add(parent, l)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func _add(parent: Node, node: Node) -> void:
	parent.add_child(node)
	_own(node)


func _own(node: Node) -> void:
	node.owner = _root
	for c in node.get_children():
		_own(c)
