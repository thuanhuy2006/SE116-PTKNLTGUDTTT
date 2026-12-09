extends SceneTree

## Cổng Đại Lò Rèn → màn boss Núi (cùng cơ chế cổng boss Sa mạc): cổng khóa thì không chuyển; mở rồi đi bộ vào sảnh một
## đoạn ngắn mới chuyển sang `mountain_boss.tscn` ở SpawnPoint, giữ máu + vũ khí, map Núi được giải phóng, không tính là
## hoàn thành map (điểm lưu + trạng thái vật còn nguyên). Bước lên sân → vào trận; hết máu → nạp lại màn boss.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/mountain_boss_gate_autotest.gd

const MAP := "res://levels/mountain/mountain_region.tscn"
const BOSS := "res://levels/mountain/mountain_boss.tscn"
const CAVES := "res://levels/mountain/mountain_caves.tscn"
const CP := "Checkpoint_LowerQuarry"

var passes := 0
var fails := 0
var sm: Node


func _initialize() -> void:
	sm = root.get_node("SaveManager")
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  ", "PASS" if ok else "FAIL", "  ", what)
	if ok:
		passes += 1
	else:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func wait_scene(path: String, not_id: int, limit := 8.0) -> bool:
	for i in int(limit * 60):
		await physics_frame
		if current_scene and current_scene.scene_file_path == path and current_scene.get_instance_id() != not_id \
				and not load("res://components/region_travel.gd").get("busy"):
			return true
	return false


func _run() -> void:
	var key := MAP + "::Gameplay/TestMark"
	sm.call("set_value", "progress_world", "cleared_nodes", [key])
	sm.call("set_value", "resume", "checkpoint", [MAP, CP])
	var map := (load(MAP) as PackedScene).instantiate() as Node3D
	root.add_child(map)
	current_scene = map
	await frames(20)
	var map_id := map.get_instance_id()
	var fox := map.get("player") as CharacterBody3D
	fox.set("camera_focus_enabled", false)
	var gate := map.get_node("Gameplay/MainPuzzles/GreatForge") as Node3D
	var goal := gate.get_node("Goal") as Area3D
	var gt: Transform3D = gate.call("gate_transform")
	check(not goal.monitoring and not goal.is_in_group("level_goal"), "Locked gate: boss trigger is off and is not a level goal")
	fox.global_position = goal.global_position + Vector3.DOWN * 2.5
	fox.velocity = Vector3.ZERO
	await frames(30)
	check(current_scene == map, "Standing at the trigger while the gate is locked does nothing")
	fox.global_position = gt * Vector3(0, 0.3, 2.5)
	await frames(4)
	gate.call("reveal", true)
	await frames(30)
	check(current_scene == map and goal.monitoring, "Open gate: trigger on, standing in front of the doors does not travel")
	if current_scene != map:
		return _finish()
	var hp: Node = fox.get_node("Health")
	hp.set("hp", 63)
	fox.call("switch_weapon", &"Hammer")
	await frames(2)
	var weapon: Variant = fox.get("current_weapon")
	# giữ phím "up" – đi thẳng lên Bắc qua cửa
	var depth := 0.0
	var travel: Script = load("res://components/region_travel.gd")
	Input.action_press("up")
	for i in 240:
		await physics_frame
		if travel.get("busy"):
			break
		depth = -(gt.affine_inverse() * fox.global_position).z
	Input.action_release("up")
	check(bool(travel.get("busy")) and depth > 2.5 and depth < 6.0, "Walking in: travel starts %.1f m behind the gate front" % depth)
	var carried := []
	for i in 300:
		await process_frame
		if current_scene and current_scene.scene_file_path == BOSS:
			var bh: Node = (current_scene.get("player") as Node).get_node("Health")
			carried.append(int(bh.get("hp")))
			bh.connect("changed", func(v: int, _m: int) -> void: carried.append(v))
			break
	var ok := await wait_scene(BOSS, map_id)
	check(ok, "Arrived in mountain_boss.tscn (now %s)" % str(current_scene.scene_file_path if current_scene else "null"))
	if not ok:
		return _finish()
	var boss := current_scene
	var bf := boss.get("player") as CharacterBody3D
	var spawn := (boss.get_node("Gameplay/SpawnPoint") as Node3D).global_position
	check(bf.global_position.distance_to(spawn) < 1.5, "Foxy stands at the boss SpawnPoint (pos=%s)" % str(bf.global_position))
	check(bf.get("current_weapon") == weapon, "Weapon carried over (%s)" % str(bf.get("current_weapon")))
	# máu mang theo (63), rồi checkpoint cầu thang ngay chỗ xuất hiện hồi đầy
	var cp := boss.get_node("Gameplay/Checkpoint_Stairs")
	check(carried[0] == 63 and bool(cp.get("activated")) and int(bf.get_node("Health").get("hp")) == 100,
		"Health carried over, then the stairs checkpoint heals (first=%s, now=%s)" % [str(carried), str(bf.get_node("Health").get("hp"))])
	check(bf.call("forward").z < -0.9, "Foxy faces the stairs (north)")
	await frames(4)
	check(not is_instance_id_valid(map_id) and travel.call("kept_scene", MAP) == null and travel.call("kept_scene", CAVES) == null,
		"Mountain map is freed (one way)")
	# đi lên chạm checkpoint cầu thang: điểm lưu vẫn là checkpoint của map
	bf.global_position = (boss.get_node("Gameplay/Checkpoint_Stairs") as Node3D).global_position + Vector3(0, 0.3, 0)
	await frames(20)
	var r: Variant = sm.call("get_value", "resume", "checkpoint", null)
	check(r is Array and r[0] == MAP and r[1] == CP, "Saved checkpoint is still the map's (got %s)" % str(r))
	check((sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).has(key), "Map progress is kept: entering the boss is not 'map completed'")
	# bước lên sân → cắt cảnh / vào trận
	var ctl := boss.get_node("BossController")
	bf.global_position = Vector3(0, 0.3, 30)
	await frames(30)
	check(bool(ctl.get("_cutscene")) or bool(ctl.get("_fighting")), "Stepping onto the arena starts the dragon intro")
	for i in 60 * 40:
		await physics_frame
		if ctl.get("_fighting"):
			break
	check(bool(ctl.get("_fighting")), "Fight starts after the intro")
	var boss_id := boss.get_instance_id()
	bf.get_node("Health").set("immune", false)
	bf.get_node("Health").call("damage", 9999, bf.global_position + Vector3.FORWARD)
	ok = await wait_scene(BOSS, boss_id, 12.0)
	check(ok, "Losing reloads the boss scene")
	_finish()


func _finish() -> void:
	Input.action_release("up")
	print("=== MOUNTAIN BOSS GATE: %d PASS / %d FAIL ===" % [passes, fails])
	quit(1 if fails > 0 else 0)
