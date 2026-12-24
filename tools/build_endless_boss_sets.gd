extends SceneTree

## Dựng cảnh Boss trong Đấu trường Vô Tận (levels/endless/bosses/<loại>_set.tscn) từ màn Boss cốt truyện: chép đúng Boss
## (mọi số), vật dụng cần cho trận, đặt lại chỗ cho sân tròn. GHI ĐÈ các file đó. Đổi số Boss ở màn → chạy lại.
##   godot --headless --path . --script res://tools/build_endless_boss_sets.gd

const DIR := "res://levels/endless/bosses/"

var _set: Node3D
var _room: Node


func _initialize() -> void:
	_pharaoh()
	_elderroot()
	_mire()
	_dragon()
	quit()


func _open(kind: String, room: String) -> void:
	_room = (load(room) as PackedScene).instantiate()
	_set = Node3D.new()
	_set.set_script(load(DIR + kind + "_set.gd"))
	_set.name = "BossSet"


## Chuyển node `path` của màn sang cảnh Boss.
func _take(path: String, at := Vector3.ZERO, parent: Node = null) -> Node3D:
	var n := _room.get_node(path) as Node3D
	n.get_parent().remove_child(n)
	_disown(n)
	(parent if parent != null else _set).add_child(n)
	n.position = at
	return n


func _disown(n: Node) -> void:
	if n.owner == _room:
		n.owner = null
	for c in n.get_children():
		_disown(c)


func _save(kind: String) -> void:
	_own(_set)
	var ps := PackedScene.new()
	assert(ps.pack(_set) == OK)
	ResourceSaver.save(ps, DIR + kind + "_set.tscn")
	print("Đã dựng ", DIR + kind + "_set.tscn")
	_set.free()
	_room.free()


## Con của scene lồng (scene_file_path) giữ nguyên trong scene đó, không chép ra.
func _own(n: Node) -> void:
	for c in n.get_children():
		c.owner = _set
		if c.scene_file_path == "":
			_own(c)


func _pharaoh() -> void:
	_open("pharaoh", "res://levels/desert/pyramid_boss_room.tscn")
	var tomb := _take("BossSarcophagus", Vector3(0, 0, -7.5))
	tomb.rotation.y = PI / 2.0      # phía Pharaoh bước ra (−X của màn) quay về Nam
	var glow := tomb.get_node("TombGlowLight") as OmniLight3D
	glow.light_energy = 0.0
	var pillars := Node3D.new()
	pillars.name = "CoverPillars"
	_set.add_child(pillars)
	for p: Array in [["NW", -1, -1], ["NE", 1, -1], ["SW", -1, 1], ["SE", 1, 1]]:
		_take("Architecture/CoverPillars/CoverPillar_" + p[0], Vector3(9.8 * p[1], 0, 9.8 * p[2]), pillars)
	var boss := _take("Gameplay/PharaohKhafraBoss", Vector3(0, 0.2, -7.5))
	boss.rotation = Vector3.ZERO
	boss.set("arena_center", Vector3.ZERO)
	boss.set("arena_min", Vector2(-12.5, -12.5))
	boss.set("arena_max", Vector2(12.5, 12.5))
	boss.set("front_dir", Vector3.BACK)
	boss.set("wave_ring_max_radius", 26.0)
	var ctrl := _take("PyramidBossRoomController")
	for p in ["tomb_trigger_path", "entrance_door_left_path", "entrance_door_right_path", "tomb_seal_wall_path", "victory_chest_path",
			"north_door_left_path", "north_door_right_path", "north_vault_chest_path", "return_portal_path"]:
		ctrl.set(p, NodePath(""))
	ctrl.set("boss_path", NodePath("../PharaohKhafraBoss"))
	ctrl.set("hud", NodePath("../../HUD/GameHud"))
	ctrl.set("in_arena", true)
	ctrl.set("boss_emerge_target", Vector3(0, 0, -3.5))
	ctrl.set("heal_half_size", 11.0)
	ctrl.set("cinematic_time_scale", 0.8)
	_save("pharaoh")


func _elderroot() -> void:
	_open("elderroot", "res://levels/forest/forest_boss.tscn")
	var boss := _take("Gameplay/Elderroot", Vector3(0, 0, -5))
	# sân rộng hơn trảng rừng (18 so với 15 m): rễ, hoa, chỗ đứng pha 2 giãn theo
	boss.set("arena_radius", 17.2)
	boss.set("move_radius", 13.0)
	boss.set("flower_points", PackedVector3Array([Vector3(-11, 0, -5), Vector3(11, 0, -5), Vector3(0, 0, 10)]))
	boss.set("wall_point", Vector3(0, 0, -10.5))
	boss.set("in_arena", true)
	boss.set("dark_strength", 0.6)
	_take_fight("Elderroot")
	var roots := Node3D.new()
	roots.name = "Roots"
	_set.add_child(roots)
	var kinds := ["root_wall", "root_wall_tall", "root_wall_sparse"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# góc 0 = Bắc; chừa phía Nam (camera nhìn từ đó)
	for i in 19:
		var a := deg_to_rad(-108.0 + 12.0 * i)
		var r := 19.0 + rng.randf_range(-0.25, 0.35)
		_root(roots, kinds[[0, 2, 1, 0, 2][i % 5]], Vector3(sin(a) * r, -0.15, -cos(a) * r), -a + rng.randf_range(-0.12, 0.12), rng.randf_range(0.95, 1.3))
	for a_deg: float in [-150.0, -124.0, 124.0, 150.0, 180.0]:
		var a := deg_to_rad(a_deg)
		_root(roots, "root_sprawl", Vector3(sin(a) * 18.7, -0.05, -cos(a) * 18.7), rng.randf() * TAU, 1.0)
	_save("elderroot")


func _take_fight(boss: String) -> Area3D:
	var fight := _take("Gameplay/BossArena", Vector3(0, 0, 0)) as Area3D
	fight.set("boss", NodePath("../" + boss))
	fight.set("gates", [] as Array[NodePath])
	fight.set("defeat_text", "")      # Vô Tận đã có dòng "Đã hạ …!"
	fight.set("goal", NodePath(""))
	fight.set("hud", NodePath("../../HUD/GameHud"))
	fight.monitoring = false      # vào trận do cảnh gọi (<loại>_set.gd), không chờ bước vào vùng
	return fight


func _root(parent: Node3D, kind: String, at: Vector3, yaw: float, k: float) -> void:
	var n := (load("res://assets/models/swamp/mangrove/%s.tscn" % kind) as PackedScene).instantiate() as Node3D
	n.name = "Root_%d" % parent.get_child_count()
	parent.add_child(n)
	n.position = at
	n.rotation.y = yaw
	n.scale = Vector3(1.05, k, 1.0)


func _mire() -> void:
	_open("mire", "res://levels/swamp/swamp_boss.tscn")
	var boss := _take("Gameplay/MireSovereign", Vector3(0, 0, -6))
	var isle := 10.8      # = ISLAND trong mire_set.gd
	boss.set("in_arena", true)
	boss.set("den_radius", 16.5)
	boss.set("deck_radius", isle)
	boss.set("raft_half", Vector2(isle, isle))
	boss.set("water_lift", 0.8)
	boss.set("p2_camera_tilt", 0.0)
	boss.set("stage_path", NodePath(".."))
	_take_fight("MireSovereign").set("camera_zoom", 1.45)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# rìa: đước + đá rêu, chừa phía Nam; phía Nam chỉ đá thấp
	var marsh := Node3D.new()
	marsh.name = "Marsh"
	_set.add_child(marsh)
	for i in 13:
		var a := deg_to_rad(-102.0 + 17.0 * i + rng.randf_range(-3.0, 3.0))
		var n := (load("res://assets/models/swamp/mangrove/mangrove_%s.tscn" % ["s", "m", "s"][i % 3]) as PackedScene).instantiate() as Node3D
		n.name = "Mangrove_%d" % i
		marsh.add_child(n)
		n.position = Vector3(sin(a), 0, -cos(a)) * rng.randf_range(19.6, 20.6)
		n.rotation.y = rng.randf() * TAU
		n.scale = Vector3.ONE * rng.randf_range(0.8, 1.0)
	for i in 16:
		var a := deg_to_rad(22.5 * i + rng.randf_range(-7.0, 7.0))
		var south := cos(a) < -0.35
		_rock(marsh, "Rock_%d" % i, Vector3(sin(a), -0.15, -cos(a)) * Vector3(18.9, 1, 18.9), rng, rng.randf_range(0.5, 0.7) if south else rng.randf_range(0.8, 1.25))
	# pha 2: nước vành khuyên + kè đá quanh đảo
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = _ring(isle + 0.25, 18.7, 64)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/arena_moat.gdshader")
	m.set_shader_parameter("foam_tex", load("res://assets/textures/swamp/water_foam.png"))
	water.material_override = m
	_set.add_child(water)
	var rim := Node3D.new()
	rim.name = "Rim"
	_set.add_child(rim)
	for i in 44:
		var a := TAU * i / 44.0 + rng.randf_range(-0.04, 0.04)
		_rock(rim, "Kerb_%d" % i, Vector3(sin(a) * (isle + 0.45), 0.0, cos(a) * (isle + 0.45)), rng, rng.randf_range(0.75, 0.95), 1.55)
	_save("mire")


## Đá rêu cao chừng `h` m
func _rock(parent: Node3D, node_name: String, at: Vector3, rng: RandomNumberGenerator, h: float, wide := 1.15) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = load("res://assets/models/jungle/rock/rock_%s_mesh.tres" % ["a", "b", "c"][rng.randi() % 3])
	var box := mi.mesh.get_aabb()
	var k := h / box.size.y
	mi.scale = Vector3(k * wide, k, k * wide)
	mi.rotation.y = rng.randf() * TAU
	mi.position = at - Vector3(0, box.position.y * k + 0.08, 0)
	if mi.mesh.surface_get_material(0) == null:
		mi.material_override = load("res://assets/models/jungle/rock/rock_moss_material.tres")
	parent.add_child(mi)


## Vành khuyên phẳng: UV.x = mét dọc vòng (số nguyên lần lặp ảnh), UV.y = 0 trong → 1 ngoài
func _ring(r0: float, r1: float, seg: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in seg + 1:
		var a := TAU * i / float(seg)
		for j in 3:
			var r := lerpf(r0, r1, j * 0.5)
			v.append(Vector3(sin(a) * r, 0, cos(a) * r))
			n.append(Vector3.UP)
			uv.append(Vector2(200.0 * i / float(seg), j * 0.5))
	for i in seg:
		for j in 2:
			var b := i * 3 + j
			idx.append_array(PackedInt32Array([b, b + 4, b + 1, b, b + 3, b + 4]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _dragon() -> void:
	_open("dragon", "res://levels/mountain/mountain_boss.tscn")
	var boss := _take("Gameplay/RedDragon", Vector3(0, 0, -6))
	# sân 18 m thay cho sàn 45 m: rồng nhỏ lại (tầm đánh nhân theo), tầm lửa / gió / sét vẫn phủ khắp sân
	boss.set("model_scale", 0.68)
	boss.set("arena_radius", 12.0)
	boss.set("hover_height", 10.5)
	boss.set("hover_distance", 9.5)
	boss.set("fire_range", 50.0)
	boss.set("soft_fire", true)
	boss.set("wind_length", 50.0)
	boss.set("roar_strike_radius", 23.5)
	boss.set("air_fire_patch_radius", 3.2)
	boss.set("air_side", Vector3(0, 0, -1))
	boss.set("warn_clip_radius", 18.2)
	var ctrl := _take("BossController")
	ctrl.set("in_arena", true)
	ctrl.set("boss_path", NodePath("../RedDragon"))
	ctrl.set("hud_path", NodePath(""))
	ctrl.set("arena_trigger_path", NodePath(""))
	ctrl.set("rocks_parent_path", NodePath(".."))
	ctrl.set("land_point", Vector3(0, 0, -6))
	ctrl.set("floor_radius", 18.0)
	ctrl.set("gun_aim_radius", 22.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var basalt := Node3D.new()
	basalt.name = "Basalt"
	_set.add_child(basalt)
	for i in 26:
		var a := TAU * i / 26.0 + rng.randf_range(-0.05, 0.05)
		var south := cos(a) < -0.3
		var n := (load("res://entities/objects/mountain/basalt_column_cluster.tscn") as PackedScene).instantiate() as Node3D
		n.name = "Basalt_%d" % i
		basalt.add_child(n)
		n.position = Vector3(sin(a), 0, -cos(a)) * rng.randf_range(20.2, 21.2) + Vector3.DOWN * 0.3
		n.rotation.y = rng.randf() * TAU
		var k := rng.randf_range(0.8, 1.1)
		n.scale = Vector3(k, k * (0.35 if south else rng.randf_range(0.6, 1.0)), k)
	var lava := MeshInstance3D.new()
	lava.name = "Lava"
	lava.mesh = _ring(18.75, 21.5, 64)
	lava.position.y = 0.05
	lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/arena_moat.gdshader")
	m.set_shader_parameter("foam_tex", load("res://assets/textures/swamp/water_foam.png"))
	m.set_shader_parameter("deep", Color(0.55, 0.10, 0.02))
	m.set_shader_parameter("shallow", Color(1.0, 0.38, 0.06))
	m.set_shader_parameter("foam", Color(1.0, 0.75, 0.25))
	m.set_shader_parameter("flow", 0.5)
	m.set_shader_parameter("glow", 0.55)
	lava.material_override = m
	_set.add_child(lava)
	_save("dragon")
