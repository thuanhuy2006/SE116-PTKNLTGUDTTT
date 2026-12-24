extends SceneTree

## Dựng cảnh Boss trong Đấu trường Vô Tận (levels/endless/bosses/<loại>_set.tscn) từ màn Boss cốt truyện: chép đúng Boss
## (mọi số), vật dụng cần cho trận, đặt lại chỗ cho sân tròn. GHI ĐÈ các file đó. Đổi số Boss ở màn → chạy lại.
##   godot --headless --path . --script res://tools/build_endless_boss_sets.gd

const DIR := "res://levels/endless/bosses/"

var _set: Node3D
var _room: Node


func _initialize() -> void:
	_pharaoh()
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
