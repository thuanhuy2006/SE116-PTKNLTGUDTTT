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
	var fight := _take("Gameplay/BossArena", Vector3(0, 0, 0)) as Area3D
	fight.set("boss", NodePath("../Elderroot"))
	fight.set("gates", [] as Array[NodePath])
	fight.set("defeat_text", "")      # Vô Tận đã có dòng "Đã hạ Elderroot!"
	fight.set("goal", NodePath(""))
	fight.set("hud", NodePath("../../HUD/GameHud"))
	fight.monitoring = false      # vào trận do cảnh gọi (elderroot_set.gd), không chờ bước vào vùng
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


func _root(parent: Node3D, kind: String, at: Vector3, yaw: float, k: float) -> void:
	var n := (load("res://assets/models/swamp/mangrove/%s.tscn" % kind) as PackedScene).instantiate() as Node3D
	n.name = "Root_%d" % parent.get_child_count()
	parent.add_child(n)
	n.position = at
	n.rotation.y = yaw
	n.scale = Vector3(1.05, k, 1.0)
