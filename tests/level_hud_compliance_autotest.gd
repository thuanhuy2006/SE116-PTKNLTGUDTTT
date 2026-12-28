extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tuân thủ HUD chuẩn (ADR 0005) trên toàn bộ các màn chơi được:
## - Mười hai màn chơi chính (forest, forest_night, forest_night_2, forest_boss, desert, pyramid_boss_room,
##   swamp, swamp_boss, mountain_region, mountain_caves, mountain_boss, endless_arena) phải dùng
##   HUD/GameHud + HudHost (có node_paths), tắt show_passive_hud trên Player, không sinh
##   CanvasLayer HUD trùng lặp (BossHealthHUD, PassiveHUD, PassiveStackHUD, PuzzleHUD, HUD cũ),
##   và màn boss phải nối controller/arena tới GameHud.
## - Scene thử nghiệm tests/hud_host_test.tscn phải tắt show_passive_hud và đặt nhãn Controls
##   không giao cắt với BossBar, PlayerCluster hay DayNightIndicator.
## - Các builder tools/build_pyramid_boss_room.gd và tools/jungle_builder.gd giữ đủ cấu hình HUD.

const GAME_HUD_SCENE := "res://ui/hud/game_hud.tscn"
const HUD_HOST_TEST_SCENE := "res://tests/hud_host_test.tscn"
const BUILD_PYRAMID_GD := "res://tools/build_pyramid_boss_room.gd"
const BUILD_JUNGLE_GD := "res://tools/jungle_builder.gd"

const PLAYABLE_MAPS := [
	{"path": "res://levels/forest/forest.tscn", "boss_ctrl": ""},
	{"path": "res://levels/forest/forest_night.tscn", "boss_ctrl": ""},
	{"path": "res://levels/forest/forest_night_2.tscn", "boss_ctrl": ""},
	{"path": "res://levels/forest/forest_boss.tscn", "boss_ctrl": "Gameplay/BossArena", "boss_hud_prop": "hud"},
	{"path": "res://levels/desert/desert.tscn", "boss_ctrl": ""},
	{"path": "res://levels/desert/pyramid_boss_room.tscn", "boss_ctrl": "PyramidBossRoomController", "boss_hud_prop": "hud"},
	{"path": "res://levels/swamp/swamp.tscn", "boss_ctrl": ""},
	{"path": "res://levels/swamp/swamp_boss.tscn", "boss_ctrl": "Gameplay/BossArena", "boss_hud_prop": "hud"},
	{"path": "res://levels/mountain/mountain_region.tscn", "boss_ctrl": ""},
	{"path": "res://levels/mountain/mountain_caves.tscn", "boss_ctrl": ""},
	{"path": "res://levels/mountain/mountain_boss.tscn", "boss_ctrl": "BossController", "boss_hud_prop": "hud_path"},
	{"path": "res://levels/endless/endless_arena.tscn", "boss_ctrl": ""},
]

const FORBIDDEN_HUD_NODE_NAMES := [
	"BossHealthHUD",
	"PassiveHUD",
	"PassiveStackHUD",
	"PuzzleHUD",
]

const FORBIDDEN_HUD_SCRIPTS := [
	"passive_stack_hud.gd",
	"jungle_hud.gd",
	"forest_hud.gd",
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	load("res://components/pickups/amber_pickup.gd").set("total", 0)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = Vector2i(1152, 648)
	await frames(2)

	var sm := root.get_node_or_null("SaveManager")
	var saved_checkpoint: Variant = null
	var saved_cleared: Array = []
	if sm != null and sm.has_method("get_value"):
		saved_checkpoint = sm.call("get_value", "resume", "checkpoint", null)
		saved_cleared = (sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).duplicate()
		sm.call("set_value", "resume", "checkpoint", null)
		sm.call("set_value", "progress_world", "cleared_nodes", [])
	var erm := root.get_node_or_null("EndlessRunManager")
	var saved_erm_active: bool = false
	if erm != null:
		saved_erm_active = bool(erm.get("is_active"))
		erm.set("is_active", false)

	print("[1] Kiểm tra tuân thủ HUD trên %d màn chơi được" % PLAYABLE_MAPS.size())
	for entry: Dictionary in PLAYABLE_MAPS:
		await _check_playable_map(String(entry["path"]), String(entry["boss_ctrl"]), String(entry.get("boss_hud_prop", "hud")))

	print("[2] Kiểm tra scene thử nghiệm tests/hud_host_test.tscn")
	await _check_hud_host_test_scene()

	print("[3] Kiểm tra tĩnh các script builder")
	_check_builders()

	if sm != null and sm.has_method("set_value"):
		sm.call("set_value", "resume", "checkpoint", saved_checkpoint)
		sm.call("set_value", "progress_world", "cleared_nodes", saved_cleared)
	if erm != null:
		erm.set("is_active", saved_erm_active)

	_report_and_quit()


func _check_playable_map(scene_path: String, boss_ctrl_path: String, boss_hud_prop: String = "hud") -> void:
	print("  -> %s" % scene_path)
	var tscn_text := FileAccess.get_file_as_string(scene_path)
	check(tscn_text != "", "%s: đọc được file scene" % scene_path)
	if tscn_text != "":
		check(_has_hud_host_node_paths(tscn_text),
			"%s: HudHost khai báo node_paths=PackedStringArray(\"hud\", \"player\")" % scene_path)
		check(not tscn_text.contains("jungle_hud.gd") and not tscn_text.contains("forest_hud.gd"),
			"%s: không tham chiếu script HUD cũ" % scene_path)

	var packed := ResourceLoader.load(scene_path) as PackedScene
	check(packed != null, "%s: load được PackedScene" % scene_path)
	if packed == null:
		return

	var level := packed.instantiate() as Node
	root.add_child(level)
	await frames(4)
	for _i in 2:
		await physics_frame

	var hud_layer := level.get_node_or_null("HUD")
	var game_hud := level.get_node_or_null("HUD/GameHud") as Control
	var hud_host := level.get_node_or_null("HudHost")
	var player := level.get_node_or_null("Player")

	check(hud_layer is CanvasLayer, "%s: có HUD là CanvasLayer" % scene_path)
	check(game_hud != null and game_hud.scene_file_path == GAME_HUD_SCENE,
		"%s: HUD/GameHud là instance game_hud.tscn" % scene_path)
	check(hud_host != null and _script_ends_with(hud_host, "hud_host.gd"),
		"%s: có HudHost gắn hud_host.gd" % scene_path)
	if hud_host != null:
		check(hud_host.is_in_group("hud"), "%s: HudHost tham gia group \"hud\"" % scene_path)
		check(hud_host.get("hud") == game_hud and hud_host.get("player") == player,
			"%s: HudHost giải đúng export hud và player" % scene_path)
		check(bool(hud_host.get("_bound")) == true,
			"%s: HudHost đã tự bind() thành công" % scene_path)

	check(player != null and bool(player.get("show_passive_hud")) == false,
		"%s: Player đặt show_passive_hud = false" % scene_path)

	var subtree_audit := _audit_hud_subtree(level)
	check(subtree_audit["game_hud_count"] == 1,
		"%s: có đúng 1 GameHud trong cây (thực tế %d)" % [scene_path, subtree_audit["game_hud_count"]])
	check((subtree_audit["bad_nodes"] as Array).is_empty(),
		"%s: không có node HUD trùng lặp/cũ (%s)" % [scene_path, str(subtree_audit["bad_nodes"])])
	check((subtree_audit["bad_scripts"] as Array).is_empty(),
		"%s: không có script HUD trùng lặp/cũ (%s)" % [scene_path, str(subtree_audit["bad_scripts"])])

	if boss_ctrl_path != "":
		var boss_ctrl := level.get_node_or_null(boss_ctrl_path)
		check(boss_ctrl != null, "%s: tìm thấy node boss controller %s" % [scene_path, boss_ctrl_path])
		if boss_ctrl != null:
			var hud_np: NodePath = boss_ctrl.get(boss_hud_prop)
			check(not hud_np.is_empty() and boss_ctrl.get_node_or_null(hud_np) == game_hud,
				"%s: %s.%s trỏ đúng tới HUD/GameHud" % [scene_path, boss_ctrl_path, boss_hud_prop])

	root.remove_child(level)
	level.free()
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await frames(2)
	var dn := root.get_node_or_null("/root/DayNight")
	if dn != null:
		dn.set("is_night", false)
		dn.set("is_switching", false)


func _check_hud_host_test_scene() -> void:
	var tscn_text := FileAccess.get_file_as_string(HUD_HOST_TEST_SCENE)
	check(tscn_text != "", "hud_host_test.tscn: đọc được file scene")
	if tscn_text != "":
		check(_has_hud_host_node_paths(tscn_text),
			"hud_host_test.tscn: HudHost khai báo node_paths=PackedStringArray(\"hud\", \"player\")")
		check(tscn_text.contains("show_passive_hud = false"),
			"hud_host_test.tscn: Foxy3D author show_passive_hud = false")

	var packed := ResourceLoader.load(HUD_HOST_TEST_SCENE) as PackedScene
	check(packed != null, "hud_host_test.tscn: load được PackedScene")
	if packed == null:
		return

	var scene := packed.instantiate() as Node
	root.add_child(scene)
	await frames(4)
	for _i in 2:
		await physics_frame

	var game_hud := scene.get_node_or_null("HUD/GameHud") as Control
	var hud_host := scene.get_node_or_null("HudHost")
	var foxy := scene.get_node_or_null("Foxy3D")
	var controls := scene.get_node_or_null("HUD/Controls") as Label

	check(game_hud != null and game_hud.scene_file_path == GAME_HUD_SCENE,
		"hud_host_test.tscn: có HUD/GameHud")
	check(hud_host != null and bool(hud_host.get("_bound")) == true,
		"hud_host_test.tscn: HudHost đã tự bind()")
	check(foxy != null and bool(foxy.get("show_passive_hud")) == false,
		"hud_host_test.tscn: Foxy3D tắt show_passive_hud")

	var subtree_audit := _audit_hud_subtree(scene)
	check((subtree_audit["bad_nodes"] as Array).is_empty() and (subtree_audit["bad_scripts"] as Array).is_empty(),
		"hud_host_test.tscn: không sinh PassiveHUD hay HUD trùng lặp")

	var boss_bar := game_hud.get_node_or_null("BossBar") as Control if game_hud != null else null
	var cluster := game_hud.get_node_or_null("PlayerCluster") as Control if game_hud != null else null
	var indicator := game_hud.get_node_or_null("DayNightIndicator") as Control if game_hud != null else null
	check(controls != null and boss_bar != null and boss_bar.visible and cluster != null and indicator != null,
		"hud_host_test.tscn: resolve Controls, BossBar (đang hiện), PlayerCluster và DayNightIndicator")
	if all_valid([controls, boss_bar, cluster, indicator]):
		var ctrl_rect := controls.get_global_rect()
		check(not ctrl_rect.intersects(boss_bar.get_global_rect()),
			"hud_host_test.tscn: nhãn Controls không chồng BossBar (%s vs %s)" % [ctrl_rect, boss_bar.get_global_rect()])
		check(not ctrl_rect.intersects(cluster.get_global_rect()),
			"hud_host_test.tscn: nhãn Controls không chồng PlayerCluster (%s vs %s)" % [ctrl_rect, cluster.get_global_rect()])
		check(not ctrl_rect.intersects(indicator.get_global_rect()),
			"hud_host_test.tscn: nhãn Controls không chồng DayNightIndicator (%s vs %s)" % [ctrl_rect, indicator.get_global_rect()])

	root.remove_child(scene)
	scene.free()
	await frames(2)


func _check_builders() -> void:
	var pyramid_gd := FileAccess.get_file_as_string(BUILD_PYRAMID_GD)
	check(pyramid_gd != "", "đọc được " + BUILD_PYRAMID_GD)
	if pyramid_gd != "":
		check(pyramid_gd.contains("player.set(\"show_passive_hud\", false)"),
			"build_pyramid_boss_room.gd: đặt show_passive_hud = false cho Player")
		check(pyramid_gd.contains("ctrl.set(\"hud\", ctrl.get_path_to(game_hud))"),
			"build_pyramid_boss_room.gd: gán hud cho PyramidBossRoomController")

	var jungle_gd := FileAccess.get_file_as_string(BUILD_JUNGLE_GD)
	check(jungle_gd != "", "đọc được " + BUILD_JUNGLE_GD)
	if jungle_gd != "":
		check(jungle_gd.contains("player.set(\"show_passive_hud\", false)"),
			"jungle_builder.gd: đặt show_passive_hud = false cho Player")


func _has_hud_host_node_paths(tscn_text: String) -> bool:
	for line in tscn_text.split("\n"):
		if line.begins_with("[node name=\"HudHost\""):
			return line.contains("node_paths=PackedStringArray(\"hud\", \"player\")")
	return false


func _script_ends_with(node: Node, suffix: String) -> bool:
	var scr: Script = node.get_script()
	return scr != null and String(scr.resource_path).ends_with(suffix)


func _audit_hud_subtree(root_node: Node) -> Dictionary:
	var game_hud_count := 0
	var bad_nodes: Array[String] = []
	var bad_scripts: Array[String] = []
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur.scene_file_path == GAME_HUD_SCENE:
			game_hud_count += 1
		if String(cur.name) in FORBIDDEN_HUD_NODE_NAMES:
			bad_nodes.append(str(cur.get_path()))
		var scr: Script = cur.get_script()
		if scr != null:
			var spath := String(scr.resource_path)
			for forbidden_suffix in FORBIDDEN_HUD_SCRIPTS:
				if spath.ends_with(forbidden_suffix):
					bad_scripts.append("%s (%s)" % [str(cur.get_path()), spath])
		for child in cur.get_children():
			stack.append(child)
	return {
		"game_hud_count": game_hud_count,
		"bad_nodes": bad_nodes,
		"bad_scripts": bad_scripts,
	}
