extends SceneTree

## Kiểm tra tự động Scene Hang Động hợp nhất v6 (`levels/mountain/mountain_caves.tscn`)
## + Kiểm thử chuyển scene hai chiều `RegionTravel` qua lại với `levels/mountain/mountain_region.tscn`.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/mountain_caves_autotest.gd

const CAVES_SCENE := "res://levels/mountain/mountain_caves.tscn"
const EXTERIOR_SCENE := "res://levels/mountain/mountain_region.tscn"
const CAVES_TERRAIN_DATA := "res://levels/mountain/mountain_caves_terrain.res"

var scene: Node3D
var foxy: Foxy3D
var passes := 0
var failures: Array[String] = []
var _saved_cleared_nodes: Array = []
var _saved_opened_chests: Array = []
var _saved_resume_cp: Variant = null


func _initialize() -> void:
	CameraFocus.ON_SCREEN_DIST
	var sm := root.get_node_or_null("SaveManager")
	if sm != null and sm.has_method("get_value") and sm.has_method("set_value"):
		var prev: Array = sm.call("get_value", "progress_world", "cleared_nodes", [])
		_saved_cleared_nodes = prev.duplicate()
		sm.call("set_value", "progress_world", "cleared_nodes", [])
		var prev_chests: Array = sm.call("get_value", "progress_chests", "opened", [])
		_saved_opened_chests = prev_chests.duplicate()
		sm.call("set_value", "progress_chests", "opened", [])
		_saved_resume_cp = sm.call("get_value", "resume", "checkpoint", null)
		sm.call("set_value", "resume", "checkpoint", null)
	var packed := ResourceLoader.load(CAVES_SCENE) as PackedScene
	if packed == null:
		push_error("Cannot load " + CAVES_SCENE)
		quit(1)
		return
	scene = packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	foxy = scene.get_node_or_null("Player") as Foxy3D
	_run.call_deferred()


## Bộ đếm quái của đấu trường MỞ (không khóa cổng): bỏ dở rồi sang hang khác thì HUD thôi hiện và lời thoại không bị hoãn;
## quay lại thì hiện tiếp. Hai bãi gần nhau cùng dở → hiện bãi gần Foxy nhất.
func _check_abandoned_arena_counter() -> void:
	print("=== 5b. Bộ đếm HUD của đấu trường bỏ dở ===")
	var host := get_first_node_in_group("hud")
	var counter := (host.get("hud") as Node).get_node("%Counter") as Label
	var health := foxy.get_node("Health")
	health.set("immune", true)
	var m1 := scene.get_node("Gameplay/Cave1_Mine1/Arena_Mine1_Main") as Node3D
	var cry := scene.find_child("Arena_Crystal_Main", true, false) as Node3D
	var cry_e := scene.find_child("Arena_Crystal_Elite", true, false) as Node3D
	var hub2 := (scene.find_child("CP_Cave3_Hub", true, false) as Node3D)
	await _stand_at(m1, 120)
	check(bool(m1.get("running")) and counter.visible and counter.text.contains(str(m1.get("title"))),
		"Open arena shows enemy counter while Foxy fights in it (text='%s')" % counter.text)
	check(_dialogue_busy(), "Dialogue is postponed while Foxy fights in the arena")
	await _stand_at(hub2, 30)
	check(bool(m1.get("running")) and not counter.visible,
		"Counter hides after Foxy leaves the unfinished open arena for another cave (text='%s')" % counter.text)
	check(not _dialogue_busy(), "Unfinished arena in another cave no longer postpones dialogue")
	await _stand_at(m1, 30)
	check(counter.visible and counter.text.contains(str(m1.get("title"))),
		"Counter returns when Foxy comes back to the unfinished arena (text='%s')" % counter.text)
	await _stand_at(cry_e, 120)
	await _stand_at(cry, 120)
	var t_main := counter.text
	await _stand_at(cry_e, 20)
	var t_elite := counter.text
	check(bool(cry.get("running")) and bool(cry_e.get("running"))
		and t_main.contains(str(cry.get("title"))) and t_elite.contains(str(cry_e.get("title"))),
		"Two unfinished arenas close together -> counter shows the nearest one ('%s' / '%s')" % [t_main, t_elite])
	health.set("immune", false)


func _stand_at(n: Node3D, wait: int) -> void:
	foxy.velocity = Vector3.ZERO
	foxy.global_position = n.global_position + Vector3(0, 0.6, 0)
	await frames(wait)


## Hỏi DialogueManager như lúc chơi thật (test chạy bằng --script bình thường bị tắt lời thoại)
func _dialogue_busy() -> bool:
	var dm := root.get_node("DialogueManager")
	var old_key: Variant = dm.get("map_key")
	var old_scene: Variant = dm.get("_scene")
	set_meta("dialogue_test", true)
	dm.set("map_key", "mountain")
	dm.set("_scene", scene)
	var busy := bool(dm.call("_busy"))
	dm.set("map_key", old_key)
	dm.set("_scene", old_scene)
	remove_meta("dialogue_test")
	return busy


## Cú nhảy xa nhất của người chơi có qua được khe không: chạy thật tới mép bờ `edge` (điểm trên mặt bờ), nhảy giữ nút, lướt
## trên không ở mấy nhịp tốt nhất, với Quạt (bay xa nhất) và Kiếm. `dir`: hướng qua khe, `gap`: bề rộng khe.
func _best_jump_crosses(edge: Vector3, action: String, dir: Vector3, gap: float, run_up := 4.5) -> bool:
	var best := -INF
	for wp: StringName in [Foxy3D.WEAPON_FAN, Foxy3D.WEAPON_SWORD]:
		for launch: float in [-0.15, 0.3]:
			for dash_at: int in [40, 46, 50]:
				for a: String in ["jump", "dash", action]:
					Input.action_release(a)
				foxy.knockback_timer = 0.0
				foxy.velocity = Vector3.ZERO
				foxy.fsm.change_state(foxy.fsm.states.idle)
				foxy.switch_weapon(wp)
				foxy.global_position = edge - dir * run_up + Vector3(0.0, 0.1, 0.0)
				await frames(45)
				Input.action_press(action)
				for _i in 90:
					await physics_frame
					if (foxy.global_position - edge).dot(dir) >= launch:
						break
				Input.action_press("jump")
				for i in 110:
					if i == 30:
						Input.action_release("jump")
					if i == dash_at:
						Input.action_press("dash")
					elif i == dash_at + 3:
						Input.action_release("dash")
					await physics_frame
					if foxy.global_position.y < edge.y - 0.6:
						break
					var d := (foxy.global_position - edge).dot(dir)
					best = maxf(best, d)
					if i > 5 and foxy.is_on_floor():
						break
				for a: String in ["jump", "dash", action]:
					Input.action_release(a)
	print("  nhảy xa nhất từ ", edge, " → ", snappedf(best, 0.01), " m / khe ", gap, " m")
	foxy.velocity = Vector3.ZERO
	return best >= gap - 0.3


## Không còn tường / màn chắn nào trên các khe (đã bỏ `ChasmCurtain`)
func _no_gap_walls() -> bool:
	for pat: String in ["ChasmBlocker*", "*ChasmBarrier*"]:
		for n in scene.find_children(pat, "", true, false):
			print("  còn tường chắn khe: ", scene.get_path_to(n))
			return false
	return true


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", label)
	else:
		failures.append(label)
		print("  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _face_dir(dir: Vector3) -> void:
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length_squared() < 0.0001:
		return
	var yaw := atan2(d.x, d.z)
	foxy.visual_root.rotation.y = yaw
	foxy._target_yaw = yaw


func _walk_north(n_frames: int) -> void:
	Input.action_press("up")
	await frames(n_frames)
	Input.action_release("up")


func _ride_lift_to_top_and_step_off(lift: Node3D, expect_top_y: float) -> bool:
	foxy.knockback_timer = 0.0
	foxy.velocity = Vector3.ZERO
	if foxy.fsm != null and foxy.fsm.states.has("idle"):
		foxy.fsm.change_state(foxy.fsm.states.idle)
	foxy.global_position = lift.global_position + Vector3(0.0, 0.55, 0.0)
	_face_dir(Vector3(0.0, 0.0, -1.0))
	var reached_top := false
	for _i in 200:
		await physics_frame
		if absf(foxy.global_position.y - expect_top_y) <= 0.65:
			reached_top = true
			break
	if not reached_top:
		print("  Lift ride failed to reach top: lift=", lift.name,
			" foxy_pos=", foxy.global_position, " expect=", expect_top_y,
			" unlocked=", lift.get("is_unlocked"), " h=", lift.get("current_height"),
			" target=", lift.get("_target_height"))
		return false
	await _walk_north(36)
	var dz := lift.global_position.z - foxy.global_position.z
	if dz < 1.9 or absf(foxy.global_position.y - expect_top_y) > 0.75:
		print("  Step-off upper floor failed: lift=", lift.name, " pos=", foxy.global_position, " dz=", dz)
		return false
	return true


func _release_moves() -> void:
	for a: String in ["left", "right", "up", "down", "jump"]:
		Input.action_release(a)


## Đi bộ thật (Input analog) qua lần lượt các điểm XZ. `jump_lava`: đang đứng mà 1,2 m phía trước là dung nham / hố
## thì nhấn nhảy. Trả về true khi tới điểm cuối (trong 0,6 m). `_walk_min_x` = x nhỏ nhất đã đi tới.
var _walk_min_x := INF


func _walk_to(pts: Array, secs: float, tdata: ForestTerrainData = null, jump_lava := false) -> bool:
	var idx := 0
	_walk_min_x = foxy.global_position.x
	for _f in int(secs * 60.0):
		if idx >= pts.size():
			break
		var tgt: Vector2 = pts[idx]
		var d := Vector2(tgt.x - foxy.global_position.x, tgt.y - foxy.global_position.z)
		if d.length() < 0.6:
			idx += 1
			continue
		d = d.normalized()
		_release_moves()
		if d.x > 0.0:
			Input.action_press("right", d.x)
		elif d.x < 0.0:
			Input.action_press("left", -d.x)
		if d.y > 0.0:
			Input.action_press("down", d.y)
		elif d.y < 0.0:
			Input.action_press("up", -d.y)
		if jump_lava and tdata != null and foxy.is_on_floor():
			var ahead := Vector2(foxy.global_position.x, foxy.global_position.z) + d * 1.2
			if tdata.height_at(ahead.x, ahead.y) < foxy.global_position.y - 1.0:
				Input.action_press("jump")
		await physics_frame
		_walk_min_x = minf(_walk_min_x, foxy.global_position.x)
	_release_moves()
	await frames(2)
	return idx >= pts.size()


## Nhảy thật bằng phím: đặt Foxy ở `start`, chạy theo `action` 0,5 s, nhảy, (`dash`: lướt trên không ở gần đỉnh),
## chờ rơi xong. Trả về vị trí cuối.
func _run_jump(start: Vector3, action: String, dash: bool) -> Vector3:
	_place_foxy(start)
	Input.action_release("dash")
	await frames(10)
	Input.action_press(action)
	await frames(30)
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	if dash:
		await frames(22)
		Input.action_press("dash")
		await frames(3)
		Input.action_release("dash")
	await frames(70)
	Input.action_release(action)
	await frames(5)
	return foxy.global_position


func _place_foxy(pos: Vector3) -> void:
	_release_moves()
	foxy.knockback_timer = 0.0
	foxy.velocity = Vector3.ZERO
	if foxy.fsm != null and foxy.fsm.states.has("idle"):
		foxy.fsm.change_state(foxy.fsm.states.idle)
	foxy.global_position = pos


## Đặt Foxy (đang cầm Quạt) đứng sau lò `from_b` 1,4 m, quay mặt về `to_b`, chém (strike_objects) rồi chờ lửa bén.
func _jet_from(from_b: Node3D, to_b: Node3D) -> void:
	var dv := to_b.global_position - from_b.global_position
	dv.y = 0.0
	var dn := dv.normalized()
	_place_foxy(from_b.global_position - dn * 1.4 + Vector3(0.0, 0.3, 0.0))
	_face_dir(dn)
	await frames(6)
	_face_dir(dn)
	foxy.strike_objects()
	await frames(36)


func _has_south_boundary_near(sb: Node, pt: Vector2, pad: float) -> bool:
	if sb == null:
		return false
	for c in sb.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.disabled or not (cs.shape is BoxShape3D):
			continue
		var sz := (cs.shape as BoxShape3D).size
		var half_x := sz.x * 0.5 + pad
		var half_z := sz.z * 0.5 + pad
		if absf(pt.x - cs.global_position.x) <= half_x and absf(pt.y - cs.global_position.z) <= half_z:
			return true
	return false


func wait_scene(path: String, not_this: Node = null, limit := 5.0) -> bool:
	for i in int(limit * 60):
		await physics_frame
		if current_scene and current_scene.scene_file_path == path and current_scene != not_this and not RegionTravel.busy:
			return true
	return false


func _run() -> void:
	await frames(8)
	if foxy != null and "camera_focus_enabled" in foxy:
		foxy.set("camera_focus_enabled", false)

	print("=== 1. Kiểm tra Địa hình 7 Hang Cách Ly v6 (961x641), Mở Nóc & Tường Nam Cắt Thấp ===")
	check(scene != null, "MountainCaves scene instantiated")
	await frames(16)
	check(foxy != null and foxy.is_on_floor(), "Foxy3D exists and stands on Cave1 South entry floor")
	check(root.get_tree().get_nodes_in_group("cave_roof_fader").is_empty(), "Zero CaveRoofFader roofs (caves are open-top cutaway)")

	var tdata := ResourceLoader.load(CAVES_TERRAIN_DATA) as ForestTerrainData
	check(tdata != null and tdata.width == 961 and tdata.depth == 641, "Cave terrain data dimensions 961x641")

	var gap_1 := tdata.height_at(-85.0, -50.0) if tdata else 0.0
	var gap_2 := tdata.height_at(85.0, -50.0) if tdata else 0.0
	var gap_ns := tdata.height_at(0.0, 0.0) if tdata else 0.0
	check(gap_1 <= -8.0 and gap_2 <= -8.0 and gap_ns <= -8.0, "Void gaps isolate all 7 cave islands (g1=%.1f, g2=%.1f, ns=%.1f)" % [gap_1, gap_2, gap_ns])

	var c1_south_wall := tdata.height_at(-165.0, -27.5) if tdata else 0.0
	var c1_north_wall := tdata.height_at(-160.0, -96.5) if tdata else 0.0
	var c2_south_wall := tdata.height_at(-6.0, -31.0) if tdata else 0.0
	var c2_north_wall := tdata.height_at(36.0, -91.5) if tdata else 0.0
	var c4_south_wall := tdata.height_at(-171.0, 86.5) if tdata else 0.0
	var c4_north_wall := tdata.height_at(-165.0, 19.5) if tdata else 0.0
	check(
		c1_south_wall >= 3.8 and c1_south_wall <= 5.2 and c1_north_wall >= 15.0
		and c2_south_wall >= 3.8 and c2_south_wall <= 5.2 and c2_north_wall >= 18.0
		and c4_south_wall >= 3.8 and c4_south_wall <= 5.2 and c4_north_wall >= 10.5,
		"South cutaway walls stay low (%.1f, %.1f, %.1f) while North walls stay tall (%.1f, %.1f, %.1f)" % [c1_south_wall, c2_south_wall, c4_south_wall, c1_north_wall, c2_north_wall, c4_north_wall]
	)
	var interior_sightline_ok := true
	var south_checks := [
		["UpperExit_S", Vector2(-160.0, -72.5), 9.0],
		["CartGallery_S", Vector2(-124.0, -65.5), 3.0],
		["Secret03_S", Vector2(-63.0, -73.5), 3.0],
		["ResonanceCore_S", Vector2(30.0, -68.5), 11.0],
		["SummitCore_S", Vector2(155.0, -85.0), 9.0],
		["CartChamber_S", Vector2(195.0, -79.0), 3.0],
	]
	for sc: Array in south_checks:
		var pt: Vector2 = sc[1]
		var fy := float(sc[2])
		var wy := tdata.height_at(pt.x, pt.y) if tdata else 999.0
		if wy > fy + 2.6:
			interior_sightline_ok = false
			print("  Interior south sightline blocked at ", sc[0], " wy=", wy, " floor_y=", fy)
	check(interior_sightline_ok, "Interior cave south walls cut down <= floor_y + 2.6m (clear south camera)")

	var cave_liquids_aligned := true
	for lgrp_name: String in ["CaveWater", "CaveLava"]:
		var lgrp := scene.get_node_or_null(lgrp_name)
		if lgrp != null:
			for ch in lgrp.get_children():
				var mi := ch as MeshInstance3D
				if mi == null or mi.mesh == null:
					continue
				for s_idx in mi.mesh.get_surface_count():
					var arrs := mi.mesh.surface_get_arrays(s_idx)
					var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
					for v: Vector3 in verts:
						if tdata != null and tdata.height_at(v.x, v.z) <= -8.0:
							cave_liquids_aligned = false
							print("  Liquid vertex over K_VOID in ", mi.name, " at ", v)
							break
					if not cave_liquids_aligned:
						break
				if not cave_liquids_aligned:
					break
	check(cave_liquids_aligned, "All CaveWater & CaveLava mesh vertices sit strictly inside carved cave bounds (0 K_VOID overhang)")

	print("=== 1B. Kiểm tra Chống Nhảy Tắt / Đi Vòng Vật Chặn & Viền Nam Kín ===")
	var south_boundary := scene.get_node_or_null("SouthCutawayBoundary")
	check(south_boundary != null and south_boundary.get_child_count() >= 30,
		"SouthCutawayBoundary auto-generated airtight rim strips (count=%d)" % (south_boundary.get_child_count() if south_boundary else 0))

	# Quét ngang SuoiNgam_Mine1 (giữa suối x = -181, z = -67..-42): không tồn tại đường đất khô đi vòng
	var stream_bypass := false
	for step_i in 50:
		var tz := -67.0 + float(step_i) * 0.5
		var ty := tdata.height_at(-181.0, tz)
		if ty > 2.2 and ty < 3.6:
			stream_bypass = true
			print("  Stream bypass height at (-181, %.1f) = %.2f" % [tz, ty])
			break
	check(not stream_bypass, "Cave 1 SuoiNgam_Mine1 seals wall-to-wall with zero dry bypass")

	# Quét ngang SuoiNgam_CrystalMid (x = -18.5..-3.5, z = -70.5..-45.5): rộng 15m, thông suốt không tường chắn tia pha lê
	var cry_stream_wall := false
	for check_x: float in [-17.5, -11.5, -5.5]:
		for step_i in 50:
			var tz := -70.5 + float(step_i) * 0.5
			var ty := tdata.height_at(check_x, tz)
			if ty > 2.2:
				cry_stream_wall = true
				print("  CrystalMid water blockage at (%.1f, %.1f) = %.2f" % [check_x, tz, ty])
				break
		if cry_stream_wall:
			break
	check(not cry_stream_wall, "Cave 2 15m SuoiNgam_CrystalMid stays below beam height from z=-70.5 to -45.5")
	var cry_water_mi := scene.get_node_or_null("CaveWater/SuoiNgam_CrystalMid") as MeshInstance3D
	var cry_aabb := cry_water_mi.mesh.get_aabb() if (cry_water_mi != null and cry_water_mi.mesh != null) else AABB()
	check(cry_water_mi != null and cry_aabb.position.x <= -18.95 and (cry_aabb.position.x + cry_aabb.size.x) >= -3.05,
		"Cave 2 SuoiNgam_CrystalMid water mesh tucks cleanly into both West & East stone banks (x=%.2f..%.2f)" % [cry_aabb.position.x, cry_aabb.position.x + cry_aabb.size.x])

	# Quét ngang KheDungNham_Hang3 (z = -50.5, x = 144..166) & KheDungNham_Ray (x = 189.5, z = -100..-78)
	var lava_bypass := false
	for step_i in 45:
		var tx := 144.0 + float(step_i) * 0.5
		var ty := tdata.height_at(tx, -50.5)
		if ty > 1.8 and ty < 4.2:
			lava_bypass = true
			print("  Lava bypass height at (%.1f, -50.5) = %.2f" % [tx, ty])
			break
	for step_j in 45:
		var tz := -100.0 + float(step_j) * 0.5
		var ty := tdata.height_at(189.5, tz)
		if ty > 1.8 and ty < 4.2:
			lava_bypass = true
			print("  Ray lava bypass height at (189.5, %.1f) = %.2f" % [tz, ty])
			break
	check(not lava_bypass, "Cave 3 KheDungNham_Hang3 & KheDungNham_Ray seal wall-to-wall with zero dry bypass")

	# Quét thông hành lang đã sửa & hốc Bia Súng Hang 3
	var corridors_open := true
	for step_i in 12:
		var tx := -195.0 + float(step_i) * 0.5
		if absf(tdata.height_at(tx, -54.0) - 3.0) > 0.3:
			corridors_open = false
			print("  Cave 1 West corridor blocked at x=%.1f y=%.2f" % [tx, tdata.height_at(tx, -54.0)])
			break
	for step_i in 18:
		var tx := -34.0 + float(step_i) * 0.5
		if absf(tdata.height_at(tx, -52.0) - 3.0) > 0.3:
			corridors_open = false
			print("  Cave 2 WestArena<->Gallery blocked at x=%.1f y=%.2f" % [tx, tdata.height_at(tx, -52.0)])
			break
	# Quét liền từ hành lang Tây (x 132) vào tận sảnh (x 148) – trước đây chỉ tới 139.5, sót gờ vách x 140.5..142.5
	for step_i in 33:
		var tx := 132.0 + float(step_i) * 0.5
		if absf(tdata.height_at(tx, -66.0) - 3.0) > 0.3:
			corridors_open = false
			print("  Cave 3 West doorway blocked at x=%.1f y=%.2f" % [tx, tdata.height_at(tx, -66.0)])
			break
	for step_j in 22:
		var tz := -84.0 + float(step_j) * 0.5
		if absf(tdata.height_at(200.0, tz) - 3.0) > 0.3:
			corridors_open = false
			print("  Cave 3 Cart East doorway blocked at z=%.1f y=%.2f" % [tz, tdata.height_at(195.5, tz)])
			break
	if absf(tdata.height_at(144.5, -74.8) - 3.0) > 0.3 or tdata.height_at(144.5, -71.5) > 1.2:
		corridors_open = false
		print("  Cave 3 GunTarget alcove bad floor/lava at north=%.2f, lava=%.2f" % [tdata.height_at(144.5, -74.8), tdata.height_at(144.5, -71.5)])
	check(corridors_open, "All cave corridors (C1 West, C2 West, C3 West, C3 Cart East) & C3 GunTarget alcove verified")

	# Kiểm tra độ sâu suối ngầm <= -1.5m & tồn tại 5 WaterHazard_*
	var deep_water_ok := (
		tdata.height_at(-181.0, -54.0) <= -1.5
		and tdata.height_at(0.0, -42.8) <= -1.5
		and tdata.height_at(-11.5, -59.5) <= -2.0
		and tdata.height_at(-64.5, 69.0) <= -1.5
	)
	var wh_names := [
		"Gameplay/Cave1_Mine1/WaterHazard_Mine1",
		"Gameplay/Cave2_CrystalCore/WaterHazard_CrystalVestibule",
		"Gameplay/Cave2_CrystalCore/WaterHazard_CrystalMid",
		"Gameplay/Cave5_PocketWaterfall/WaterHazard_PocketWF",
	]
	for wn in wh_names:
		if scene.get_node_or_null(wn) == null:
			deep_water_ok = false
			print("  Missing WaterHazard ", wn)
	check(deep_water_ok, "All 4 underground streams have deep un-jumpable beds (<= -1.5m) with WaterHazard return zones")

	# Kiểm tra không có prop nào bị đẩy lên vách đá (12m) ở cả 7 hang
	var no_floating_props := true
	var gp_node := scene.get_node_or_null("Gameplay")
	if gp_node != null:
		for cave_grp in gp_node.get_children():
			for child in cave_grp.get_children():
				var n3d := child as Node3D
				if n3d == null:
					continue
				if n3d is Area3D or n3d.name.begins_with("CorridorPatrol") or n3d.name.begins_with("Patrol_") or n3d.name.begins_with("ResonanceCore_Guards") or n3d.name.begins_with("ChasmBarrier_"):
					continue
				if "StepStone" in n3d.name or "ForgeLift" in n3d.name or "Walkway" in n3d.name or "Ramp" in n3d.name:
					continue
				var ty := tdata.height_at(n3d.global_position.x, n3d.global_position.z)
				if absf(n3d.global_position.y - ty) > 0.45 or not (absf(ty - 3.0) < 0.25 or absf(ty - 4.2) < 0.25 or absf(ty - 9.0) < 0.25 or absf(ty - 11.0) < 0.25):
					no_floating_props = false
					print("  Prop on cliff/bad height: ", cave_grp.name, "/", n3d.name, " pos=", n3d.global_position, " ty=", ty)
	check(no_floating_props, "Zero props perched on 12m walls across all 7 caves")

	# Kiểm tra 3 CrackedBoulders cổ chai có AntiJumpCol bật sẵn
	var boulder_specs := [
		["Gameplay/Cave2_CrystalCore/HiddenTunnel_CrackedWall", Vector3(0, 0, 1), 3.0],
		["Gameplay/Cave2_CrystalCore/Secret03_CrackedBoulder", Vector3(1, 0, 0), 3.0],
		["Gameplay/Cave3_MagmaMine/MagmaCave_CrackedBoulder", Vector3(1, 0, 0), 3.0],
	]
	var boulders_sealed := true
	for bs: Array in boulder_specs:
		var bnode := scene.get_node_or_null(String(bs[0])) as StaticBody3D
		var aj := bnode.get_node_or_null("AntiJumpCol") as CollisionShape3D if bnode else null
		if bnode == null or aj == null or aj.disabled:
			boulders_sealed = false
			print("  Missing/disabled AntiJumpCol on ", bs[0])
			break
		var perp: Vector3 = bs[1]
		var floor_y := float(bs[2])
		var pt_a := Vector2(bnode.global_position.x + perp.x * 2.1, bnode.global_position.z + perp.z * 2.1)
		var pt_b := Vector2(bnode.global_position.x - perp.x * 2.1, bnode.global_position.z - perp.z * 2.1)
		var y_a := tdata.height_at(pt_a.x, pt_a.y)
		var y_b := tdata.height_at(pt_b.x, pt_b.y)
		var ok_a := y_a >= floor_y + 4.5 or (y_a >= floor_y + 1.0 and _has_south_boundary_near(south_boundary, pt_a, 1.6))
		var ok_b := y_b >= floor_y + 4.5 or (y_b >= floor_y + 1.0 and _has_south_boundary_near(south_boundary, pt_b, 1.6))
		var top_y := aj.global_position.y + (aj.shape as BoxShape3D).size.y * 0.5 * bnode.scale.y
		if top_y < floor_y + 6.5 or not ok_a or not ok_b:
			boulders_sealed = false
			print("  Boulder choke leak on ", bs[0], " top_y=", top_y, " flanks=(", y_a, ", ", y_b, ") ok=(", ok_a, ", ", ok_b, ")")
			break
	check(boulders_sealed, "All 3 bottleneck CrackedBoulders are pinched inside narrow rock chokes with active AntiJumpCol")

	# Kiểm tra các RuneGate kẹp vách kín (đã bỏ 2 cổng tắt)
	var gate_specs := [
		["Gameplay/Cave2_CrystalCore/CrystalCaveVaultGate", Vector3(0, 0, 1), 3.0, false],
		["Gameplay/Cave2_CrystalCore/CoreExitRuneGate", Vector3(0, 0, 1), 11.0, false],
		["Gameplay/Cave3_MagmaMine/MagmaCave_InnerGate", Vector3(0, 0, 1), 3.0, false],
		["Gameplay/Cave3_MagmaMine/MagmaExitRuneGate", Vector3(0, 0, 1), 9.0, false],
		["Gameplay/Cave4_Secret01/Secret01_Gate", Vector3(1, 0, 0), 3.0, false],
	]
	var gates_sealed := true
	for gs: Array in gate_specs:
		var gnode := scene.get_node_or_null(String(gs[0])) as Node3D
		if gnode == null:
			gates_sealed = false
			print("  Missing gate ", gs[0])
			break
		var perp: Vector3 = gs[1]
		var floor_y := float(gs[2])
		var need_tall := bool(gs[3])
		var pt_a := Vector2(gnode.global_position.x + perp.x * 3.2, gnode.global_position.z + perp.z * 3.2)
		var pt_b := Vector2(gnode.global_position.x - perp.x * 3.2, gnode.global_position.z - perp.z * 3.2)
		var y_a := tdata.height_at(pt_a.x, pt_a.y)
		var y_b := tdata.height_at(pt_b.x, pt_b.y)
		var ok_a := y_a >= floor_y + 5.0 if need_tall else (y_a >= floor_y + 5.0 or (y_a >= floor_y + 1.0 and _has_south_boundary_near(south_boundary, pt_a, 2.0)))
		var ok_b := y_b >= floor_y + 5.0 if need_tall else (y_b >= floor_y + 5.0 or (y_b >= floor_y + 1.0 and _has_south_boundary_near(south_boundary, pt_b, 2.0)))
		if not ok_a or not ok_b:
			gates_sealed = false
			print("  Gate flank leak on ", gs[0], " flanks=(", y_a, ", ", y_b, ") ok=(", ok_a, ", ", ok_b, ")")
			break
	check(gates_sealed, "All 5 MountainRuneGates embed cleanly into flanking rock walls with zero walk-around gaps")

	check(
		scene.get_node_or_null("Gameplay/Cave1_Mine1/Mine1_EastShortcutGate") == null
		and scene.get_node_or_null("Gameplay/Cave2_CrystalCore/CrystalShortcutRamp") == null
		and scene.get_node_or_null("Gameplay/Cave3_MagmaMine/Magma_EastShortcutGate") == null
		and scene.get_node_or_null("Gameplay/Cave1_Mine1/Mine1_BranchCrackedWall") == null
		and scene.get_node_or_null("Gameplay/Cave1_Mine1/Mine1_BranchStake") == null,
		"All pointless cave shortcut gates/ramps and redundant Cave 1 branch props removed"
	)

	var ramp1 := scene.get_node_or_null("Gameplay/Cave1_Mine1/MountainHingedRamp_SE1") as Node3D
	var ramp3 := scene.get_node_or_null("Gameplay/Cave3_MagmaMine/Magma_RailRamp") as Node3D
	var ramps_up := ramp1 != null and ramp3 != null
	for r: Node3D in [ramp1, ramp3]:
		if r == null:
			continue
		var r_dc := r.get_node_or_null("RampPivot/RampDeck/DeckCol") as CollisionShape3D
		ramps_up = ramps_up and r_dc != null and r_dc.disabled and float(r.get("raised_angle_deg")) <= 25.0
	check(ramps_up, "Both cave HingedRamps start raised (<= 25 deg) with their DeckCol disabled")
	check(_no_gap_walls(), "No ChasmBlocker / ChasmBarrier wall remains over any cave gap")

	print("=== 2. Kiểm tra 10 Cổng Trở Ra MountainRegion ===")
	var portals := scene.get_node_or_null("CavePortals")
	check(portals != null and portals.get_child_count() == 10, "All 10 return MountainCavePortals present (got %d)" % (portals.get_child_count() if portals else 0))
	var portals_ok := portals != null and portals.get_child_count() == 10
	if portals_ok:
		for pnode in portals.get_children():
			var p := pnode as MountainCavePortal
			if p == null or not p.enabled or p.target_scene != EXTERIOR_SCENE or p.target_portal == "":
				portals_ok = false
				break
			var at := p.arrive_transform()
			var ty := tdata.height_at(at.origin.x, at.origin.z) if tdata else -999.0
			if ty <= -8.0 or absf(ty - (at.origin.y - 0.3)) > 1.2:
				portals_ok = false
				print("  Bad cave arrival for ", p.name, " arrive=", at.origin, " terrain_y=", ty)
				break
	check(portals_ok, "All 10 CavePortals point to mountain_region.tscn and arrive on flat walkable cave floor")

	print("=== 3. Kiểm tra Hang 1 (Hub+CP, Arena Chính, Xe Goòng + Blocker, Bệ Nâng & Nhánh Tây) ===")
	var c1 := scene.get_node_or_null("Gameplay/Cave1_Mine1")
	var cp1 := c1.get_node_or_null("CP_Cave1_Hub") if c1 else null
	var m1_main := c1.get_node_or_null("Arena_Mine1_Main") if c1 else null
	var m1_tboulder := c1.get_node_or_null("Mine1_TrackBoulder") as StaticBody3D if c1 else null
	var m1_cart := c1.get_node_or_null("Mine1_Minecart") as Node3D if c1 else null
	var m1_lift := c1.get_node_or_null("Mine1_ForgeLift") as Node3D if c1 else null
	var ramp := c1.get_node_or_null("MountainHingedRamp_SE1") as Node3D if c1 else null
	var m1_elite := c1.get_node_or_null("Arena_Mine1_Elite") if c1 else null
	check(cp1 != null and m1_main != null and m1_tboulder != null and m1_cart != null and m1_lift != null and ramp != null and m1_elite != null,
		"Cave 1 Hub Checkpoint, Main/Elite Arenas, TrackBoulder, MinecartPuzzle, ForgeLift & HingedRamp exist")
	check(scene.get_node_or_null("CaveDecor/Decor_Cave1/Inkcap_Stream") == null,
		"Cave 1 obstructing Inkcap_Stream mushroom removed next to bridge")

	if m1_cart != null and m1_tboulder != null and m1_lift != null:
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		check(not bool(m1_lift.get("is_unlocked")), "Mine1_ForgeLift starts locked before Minecart docks")
		# Thử phóng khi đá nứt còn chắn ray -> bị bật lùi, chưa khóa chốt
		m1_cart.call("on_part_hit", &"cart", foxy.global_position, false)
		await frames(60)
		check(not bool(m1_cart.get("is_on")), "Mine1_Minecart rebounds when TrackBoulder still blocks rail")
		# Phá đá nứt rồi phóng xe -> khớp chốt, mở ForgeLift
		m1_tboulder.on_tail_hit(foxy.global_position, false)
		await frames(6)
		m1_cart.call("on_part_hit", &"cart", foxy.global_position, false)
		await frames(70)
		check(bool(m1_cart.get("is_on")) and bool(m1_lift.get("is_unlocked")),
			"Mine1_Minecart docks after clearing TrackBoulder -> unlocks ForgeLift")
		var c1_ride_ok := await _ride_lift_to_top_and_step_off(m1_lift, 9.0)
		check(c1_ride_ok, "Foxy rides Mine1_ForgeLift to y=9.0m without force_go_to_top and steps onto upper floor")

	var m1_gold := c1.get_node_or_null("Chest_Mine1EliteGold") as StaticBody3D if c1 else null
	if ramp != null:
		var wedge_mi_c1 := ramp.get_node_or_null("CrackedWedge/Mesh") as MeshInstance3D
		var wedge_h_c1 := (wedge_mi_c1.mesh.get_aabb().size.y * wedge_mi_c1.scale.y) if (wedge_mi_c1 != null and wedge_mi_c1.mesh != null) else 0.0
		check(wedge_h_c1 >= 2.0, "Cave 1 HingedRamp CrackedWedge mesh height >= 2.0m to reach raised bridge underside (h=%.2fm)" % wedge_h_c1)
		var hp_node_c1 := foxy.get_node("Health")
		var hp_before_ramp := int(hp_node_c1.hp)
		var pivot := ramp.get_node_or_null("RampPivot") as Node3D
		var deck_col := ramp.get_node_or_null("RampPivot/RampDeck/DeckCol") as CollisionShape3D
		# Suối 15 m, cầu còn dựng: cú nhảy xa nhất (Quạt) cũng rơi xuống nước → về checkpoint, không mất máu
		var se1_cross := await _best_jump_crosses(Vector3(-173.2, 3.0, -54.0), "left", Vector3.LEFT, 15.3, 8.0)
		check(not se1_cross and int(hp_node_c1.hp) == hp_before_ramp,
			"Cave 1 15 m stream cannot be jumped without the bridge and falling in costs no HP (hp=%d/%d)" % [int(hp_node_c1.hp), hp_before_ramp])
		# Đứng trên bờ Đông khô thực tế (-170.9, -54.0) vung búa về hướng Tây (-X)
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(-170.9, 3.05, -54.0)
		_face_dir(Vector3(-1.0, 0.0, 0.0))
		await frames(4)
		foxy.strike_objects()
		var min_ramp_drop_y := foxy.global_position.y
		for _f in 45:
			await physics_frame
			min_ramp_drop_y = minf(min_ramp_drop_y, foxy.global_position.y)
		check(bool(ramp.get("is_on")) and absf(pivot.rotation_degrees.x) < 1.0
			and deck_col != null and not deck_col.disabled,
			"Cave 1 HingedRamp drops from East dry bank via real strike_objects() & enables DeckCol")
		check(min_ramp_drop_y >= 2.7 and foxy.global_position.y >= 3.0 and foxy.global_position.y <= 5.0 and int(hp_node_c1.hp) == hp_before_ramp,
			"Foxy does not fall through floor or hit WaterHazard when MountainHingedRamp_SE1 drops (min_y=%.2f, end_y=%.2f, hp=%d)" % [min_ramp_drop_y, foxy.global_position.y, int(hp_node_c1.hp)])
		# Đi bộ từ bờ Đông sang Tây qua cầu vừa hạ -> tới bờ Tây an toàn
		Input.action_press("left")
		for _w in 240:
			await physics_frame
			if foxy.global_position.x <= -191.5:
				break
		Input.action_release("left")
		check(foxy.global_position.x <= -191.5 and foxy.global_position.y >= 2.8 and int(hp_node_c1.hp) == hp_before_ramp,
			"Foxy walks across dropped MountainHingedRamp_SE1 to West bank safely (pos=%s, hp=%d)" % [str(foxy.global_position), int(hp_node_c1.hp)])
		var r_gates: Array = m1_elite.get("reward_gates") if m1_elite != null else []
		check(m1_gold != null and bool(m1_gold.get("is_locked")) and r_gates.size() == 1,
			"Chest_Mine1EliteGold stays locked until Arena_Mine1_Elite reward_gates unlocks it")

	# Kiểm tra tất cả ArenaEncounter không có đợt rỗng trong _waves, và hạ Wave1 ở Arena_Mine1_Elite mở khóa & mở được rương vàng
	var arenas_have_valid_waves := true
	for ar in root.get_tree().get_nodes_in_group("arena"):
		var ar_waves: Array = ar.get("_waves")
		if ar_waves.is_empty():
			arenas_have_valid_waves = false
			print("  Arena with 0 waves: ", ar.name)
			break
		for wn in ar_waves:
			var has_fe := false
			for ch in wn.get_children():
				if ch is ForestEnemy:
					has_fe = true
					break
			if not has_fe:
				arenas_have_valid_waves = false
				print("  Arena ", ar.name, " registered empty wave ", wn.name)
				break
	check(arenas_have_valid_waves, "All ArenaEncounters in MountainCaves exclude empty Wave nodes")

	if m1_elite != null and m1_gold != null:
		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(-202.0, 3.05, -54.0)
		await frames(60)
		var w1_elite := m1_elite.get_node_or_null("Wave1")
		if w1_elite != null:
			for _pass in 3:
				var killed_any := false
				for ch in w1_elite.get_children():
					if ch is ForestEnemy:
						var fe := ch as ForestEnemy
						if not fe.is_dead():
							fe.take_hit(9999.0, Vector3.ZERO)
							killed_any = true
				if not killed_any:
					break
				await frames(4)
		await frames(95)
		check(bool(m1_elite.get("done")) and not bool(m1_elite.get("running")) and not bool(m1_gold.get("is_locked")),
			"Clearing Wave1 of Arena_Mine1_Elite completes arena & unlocks Chest_Mine1EliteGold")
		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(-209.0, 3.05, -54.0)
		await frames(4)
		m1_gold.on_tail_hit(foxy.global_position, false)
		await frames(10)
		check(bool(m1_gold.get("is_open")), "Unlocked Chest_Mine1EliteGold opens when struck by Foxy")

	print("=== 4. Kiểm tra Hang 2 (Mạch 3 Pha Lê, Sông 14m, Mũi Đá Chắn, ForgeLift, Secret03 & Lõi Skill [E]) ===")
	var c2 := scene.get_node_or_null("Gameplay/Cave2_CrystalCore")
	var cp2 := c2.get_node_or_null("CP_Cave2_Hub") if c2 else null
	var c2_main := c2.get_node_or_null("Arena_Crystal_Main") if c2 else null
	var p1 := c2.get_node_or_null("CrystalReflectorPillar_1") as StaticBody3D if c2 else null
	var p2 := c2.get_node_or_null("CrystalReflectorPillar_2") as StaticBody3D if c2 else null
	var p3 := c2.get_node_or_null("CrystalReflectorPillar_3") as StaticBody3D if c2 else null
	var rec := c2.get_node_or_null("CrystalReceiverPedestal") as StaticBody3D if c2 else null
	var vgate := c2.get_node_or_null("CrystalCaveVaultGate") as Node3D if c2 else null
	var c2_lift := c2.get_node_or_null("Crystal_ForgeLift") as Node3D if c2 else null
	var tunnel_wall := c2.get_node_or_null("HiddenTunnel_CrackedWall") as StaticBody3D if c2 else null
	var c2_elite := c2.get_node_or_null("Arena_Crystal_Elite") if c2 else null
	var s3_seal := c2.get_node_or_null("Secret03_SwordSeal") as StaticBody3D if c2 else null
	var s3_chest := c2.get_node_or_null("Chest_Secret03") as StaticBody3D if c2 else null
	check(cp2 != null and c2_main != null and p1 != null and p2 != null and p3 != null and rec != null and vgate != null and c2_lift != null and tunnel_wall != null and c2_elite != null and s3_seal != null and s3_chest != null,
		"Cave 2 Hub Checkpoint, West Arena, 3-Pillar Crystal puzzle, ForgeLift, Elite & Secret03 exist")
	# Mọi trụ pha lê chỉ quay 4 hướng Bắc / Tây / Nam / Đông: bước 90°, hướng đầu là bội số 90°
	var cardinal_ok := true
	var crystal_count := 0
	for n in get_nodes_in_group("crystal_reflector"):
		crystal_count += 1
		var st := float(n.get("step_angle_deg"))
		var ang := float(n.get("beam_angle_deg"))
		if absf(st - 90.0) > 0.01 or absf(fposmod(ang, 90.0)) > 0.01:
			cardinal_ok = false
			print("  trụ chéo: %s step=%.1f angle=%.1f" % [n.name, st, ang])
	check(crystal_count >= 5 and cardinal_ok, "All %d crystal pillars rotate only N/W/S/E (step 90°, start on a cardinal)" % crystal_count)
	if cp2 != null and p1 != null:
		var cp2_3d := cp2 as Node3D
		var cp2_respawn: Vector3 = cp2.call("get_respawn_position")
		check(
			cp2_3d.global_position.z >= -38.5
			and absf(tdata.height_at(cp2_3d.global_position.x, cp2_3d.global_position.z) - 3.0) < 0.25
			and absf(tdata.height_at(cp2_respawn.x, cp2_respawn.z) - 3.0) < 0.25
			and cp2_3d.global_position.z > -41.4 + 3.5
			and cp2_3d.global_position.distance_to(p1.global_position) >= 15.0,
			"CP_Cave2_Hub relocated to dry HangPhaLe_Vestibule away from water and crystal puzzle (pos=%s, d_p1=%.1fm)" % [str(cp2_3d.global_position), cp2_3d.global_position.distance_to(p1.global_position)]
		)
	if rec != null and vgate != null and c2_lift != null:
		await frames(12)
		check(not bool(rec.get("is_on")) and not bool(vgate.get("is_open")) and not bool(c2_lift.get("is_unlocked")) and tdata.height_at(6.5, -59.5) >= 8.0,
			"Cave 2 rock peninsula (>=8m) blocks P1 beam at 0 deg; Receiver, VaultGate & ForgeLift start LOCKED")
	if p1 != null and p2 != null and p3 != null:
		var p1_beam := p1.get_node_or_null("BeamRoot/BeamMesh") as MeshInstance3D
		var p1_halo := p1.get_node_or_null("BeamRoot/BeamHalo") as MeshInstance3D
		var p1_orig := p1.get_node_or_null("BeamOriginFlare") as MeshInstance3D
		var p1_imp := p1.get_node_or_null("BeamImpactFlare") as MeshInstance3D
		var p1_bmat := p1_beam.material_override as StandardMaterial3D if p1_beam else null
		var p1_hmat := p1_halo.material_override as Material if p1_halo else null
		var p1_sky_core := p1.get_node_or_null("SkylightCore") as MeshInstance3D
		var p1_sky_shaft := p1.get_node_or_null("SkylightShaft") as MeshInstance3D
		var sky_core_cyl := p1_sky_core.mesh as CylinderMesh if p1_sky_core else null
		var sky_shaft_cyl := p1_sky_shaft.mesh as CylinderMesh if p1_sky_shaft else null
		var p1_beam_h := float(p1.get("beam_height"))
		check(
			p1_beam != null and p1_halo != null and p1_halo.visible and p1_orig != null and p1_orig.visible and p1_imp != null and p1_imp.visible
			and p1_bmat != null and p1_bmat.render_priority >= 4 and p1_hmat != null and p1_hmat.render_priority >= 4
			and p1_bmat.albedo_color.r > 0.9 and p1_bmat.albedo_color.r > p1_bmat.albedo_color.b + 0.15
			and sky_core_cyl != null and not sky_core_cyl.cap_top and not sky_core_cyl.cap_bottom and sky_core_cyl.bottom_radius < sky_core_cyl.top_radius
			and absf((p1_sky_core.position.y - sky_core_cyl.height * 0.5) - p1_beam_h) < 0.05
			and sky_shaft_cyl != null and not sky_shaft_cyl.cap_top and not sky_shaft_cyl.cap_bottom and sky_shaft_cyl.bottom_radius < sky_shaft_cyl.top_radius
			and absf((p1_sky_shaft.position.y - sky_shaft_cyl.height * 0.5) - p1_beam_h) < 0.05
			and p2.get_node_or_null("SkylightShaft") == null and p3.get_node_or_null("SkylightShaft") == null,
			"CrystalPillar_1 emits contrasting golden beam + halo + flares and focuses open Skylight beam directly onto crystal origin"
		)
	# Kiểm tra rào chắn sông 14m chặn Foxy nhảy qua nhưng không chặn tia pha lê
	var hp_cry := int(foxy.get_node("Health").get("hp"))
	var cry_cross := await _best_jump_crosses(Vector3(-3.2, 3.0, -56.5), "left", Vector3.LEFT, 15.5, 4.0)
	check(not cry_cross and int(foxy.get_node("Health").get("hp")) == hp_cry,
		"Cave 2 15 m river cannot be jumped and falling in costs no HP (hp=%d/%d)" % [int(foxy.get_node("Health").get("hp")), hp_cry])
	if p1 != null and p2 != null and p3 != null and rec != null and vgate != null and c2_lift != null:
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		# Mỗi nhát 90°: P1 270 -> 0 -> 90; P2 180 -> 270 -> 0; P3 90 -> 180 -> 270
		for _i in 2:
			p1.on_tail_hit(foxy.global_position, false)
		for _i in 2:
			p2.on_tail_hit(foxy.global_position, false)
		for _i in 2:
			p3.on_tail_hit(foxy.global_position, false)
		await frames(40)
		var p2_pivot := p2.get_node_or_null("TurntablePivot") as Node3D
		check(bool(rec.get("is_on")) and bool(vgate.get("is_open")) and bool(c2_lift.get("is_unlocked"))
			and p2_pivot != null and absf(fposmod(p2_pivot.rotation_degrees.y, 360.0)) < 1.5,
			"3-pillar Crystal relay (P1->P2->P3->Receiver) solves circuit smoothly & unlocks VaultGate + Crystal_ForgeLift")
		var p1_br := p1.get_node_or_null("BeamRoot") as Node3D
		var p3_br := p3.get_node_or_null("BeamRoot") as Node3D
		var p1_imp_after := p1.get_node_or_null("BeamImpactFlare") as MeshInstance3D
		check(p1_br != null and absf(p1_br.scale.z - p1.global_position.distance_to(p2.global_position)) < 0.25
			and p1_imp_after != null and not p1_imp_after.visible
			and p3_br != null and absf(p3_br.scale.z - p3.global_position.distance_to(rec.global_position)) < 0.25,
			"Relay beams snap cleanly to receiving crystal centers (P1->P2, P3->Receiver) with no duplicate impact flare")
		var c2_ride_ok := await _ride_lift_to_top_and_step_off(c2_lift, 11.0)
		check(c2_ride_ok, "Foxy rides Crystal_ForgeLift to y=11.0m without force_go_to_top and steps onto ResonanceCore floor")
	if s3_seal != null and s3_chest != null:
		foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
		s3_seal.on_tail_hit(foxy.global_position, false)
		await frames(10)
		check(bool(s3_seal.get("is_on")) and not bool(s3_chest.get("is_locked")), "Secret03_SwordSeal activates with Sword and unlocks Chest_Secret03")

	# Lõi Cộng Hưởng: 2 trụ pha lê (phát + phản chiếu) dẫn tia vào Bệ Thu
	var cb_emit := c2.get_node_or_null("CoreBeamEmitter") as StaticBody3D if c2 else null
	var cb_refl := c2.get_node_or_null("CoreBeamReflector") as StaticBody3D if c2 else null
	var cb_recv := c2.get_node_or_null("CoreBeamReceiver") as StaticBody3D if c2 else null
	var exit_gate := c2.get_node_or_null("CoreExitRuneGate") as Node3D if c2 else null
	var core_chest := c2.get_node_or_null("Chest_ResonanceCore") as StaticBody3D if c2 else null
	check(cb_emit != null and cb_refl != null and cb_recv != null and exit_gate != null and core_chest != null,
		"t_core_beam: CoreBeamEmitter/Reflector/Receiver, CoreExitRuneGate & Chest_ResonanceCore exist")
	if cb_emit != null and cb_refl != null and cb_recv != null and exit_gate != null and core_chest != null:
		check(not bool(cb_recv.get("is_on")) and not bool(exit_gate.get("is_open")) and bool(core_chest.get("is_locked")),
			"t_core_beam: Receiver, CoreExitRuneGate & Chest_ResonanceCore start locked")
		var core_dais := c2.get_node_or_null("ResonanceCore_Dais") as Node3D
		check(core_dais != null and Vector2(core_chest.global_position.x - core_dais.global_position.x,
			core_chest.global_position.z - core_dais.global_position.z).length() < 1.0
			and core_chest.global_position.y >= core_dais.global_position.y,
			"t_core_beam: Chest_ResonanceCore sits on top of the centre dais (easy to see)")
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		for _i in 2:
			cb_emit.on_tail_hit(foxy.global_position, false)
		for _i in 2:
			cb_refl.on_tail_hit(foxy.global_position, false)
		await frames(60)
		check(bool(cb_recv.get("is_on")) and bool(exit_gate.get("is_open")) and not bool(core_chest.get("is_locked")),
			"t_core_beam: 2 Hammer hits on Emitter + 2 on Reflector -> Receiver on, CoreExitRuneGate open, chest unlocked")

	print("=== 5. Kiểm tra Hang 3 (Parkour, Arena Chính, Xe Goòng + Cầu Ray, Bia Súng Khe Nham, ForgeLift, Ấn Ký #3) & 4 Hang Phụ ===")
	var c3 := scene.get_node_or_null("Gameplay/Cave3_MagmaMine")
	var cp3 := c3.get_node_or_null("CP_Cave3_Hub") if c3 else null
	var m3_main := c3.get_node_or_null("Arena_Magma_Main") if c3 else null
	var m3_ramp := c3.get_node_or_null("Magma_RailRamp") as Node3D if c3 else null
	var m3_cart := c3.get_node_or_null("Magma_Minecart") as Node3D if c3 else null
	var m3_lift := c3.get_node_or_null("Magma_ForgeLift") as Node3D if c3 else null
	var mm_target := c3.get_node_or_null("MagmaCave_GunTarget") as StaticBody3D if c3 else null
	var mm_gate := c3.get_node_or_null("MagmaCave_InnerGate") as Node3D if c3 else null
	var mm_hz := c3.get_node_or_null("LavaHazardZone_CaveMagma") as Area3D if c3 else null
	var mm_elite := c3.get_node_or_null("Arena_Magma_Elite") if c3 else null
	var cf_src := c3.get_node_or_null("CoreFlame_Source") as Node3D if c3 else null
	var cf_a := c3.get_node_or_null("CoreFlame_ForgeA") as Node3D if c3 else null
	var cf_b := c3.get_node_or_null("CoreFlame_ForgeB") as Node3D if c3 else null
	var m3_exit := c3.get_node_or_null("MagmaExitRuneGate") as Node3D if c3 else null
	check(cp3 != null and m3_main != null and m3_ramp != null and m3_cart != null and m3_lift != null and mm_target != null and mm_gate != null and mm_hz != null and mm_elite != null and cf_src != null and cf_a != null and cf_b != null and m3_exit != null,
		"Cave 3 Hub CP, Main/Elite Arenas, RailRamp, MinecartPuzzle, ForgeLift, GunTarget & SummitCore forge braziers exist")

	# t_cave3_main_walk: đi bộ thật từ cổng Nam → đập Đá Nứt → nhảy qua khe dung nham trên 2 phiến bazan → sảnh (155, -66)
	var m3_boulder := c3.get_node_or_null("MagmaCave_CrackedBoulder") as StaticBody3D if c3 else null
	if m3_boulder != null:
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		_place_foxy(Vector3(155.0, tdata.height_at(155.0, -31.5) + 0.3, -31.5))
		await frames(8)
		var to_boulder := await _walk_to([Vector2(155.0, -37.4)], 3.0)
		_face_dir(Vector3(0.0, 0.0, -1.0))
		await frames(2)
		foxy.strike_objects()
		await frames(30)
		var main_ok := await _walk_to([Vector2(155.0, -44.0), Vector2(155.0, -57.0), Vector2(155.0, -66.0)], 12.0, tdata, true)
		var hub_d := Vector2(foxy.global_position.x - 155.0, foxy.global_position.z + 66.0).length()
		check(to_boulder and bool(m3_boulder.get("is_on")) and main_ok and hub_d <= 3.0 and absf(foxy.global_position.y - 3.0) < 0.6,
			"t_cave3_main_walk: walk South portal -> break boulder -> jump lava slot -> Hub (155,-66) (end=%s, d=%.2f)" % [str(foxy.global_position), hub_d])

	# t_cave3_east_walk: sảnh → đấu trường Đông → hành lang khung gỗ (từng bị tường vô hình chắn ở z -73) → bờ Đông khe Xe Goòng
	if m3_main != null:
		m3_main.set("monitoring", false)
		_place_foxy(Vector3(160.0, 3.1, -66.0))
		await frames(8)
		var east_ok := await _walk_to([Vector2(173.0, -66.0), Vector2(192.0, -71.0), Vector2(200.0, -71.5), Vector2(201.2, -78.0), Vector2(202.5, -88.0)], 14.0)
		check(east_ok, "t_cave3_east_walk: walk Hub -> East arena -> timber corridor -> East bank of the rail lava (end=%s)" % str(foxy.global_position))
		m3_main.set("monitoring", true)

	var m3_tboulder := c3.get_node_or_null("Magma_TrackBoulder") as StaticBody3D if c3 else null
	if m3_ramp != null and m3_tboulder != null and m3_cart != null and m3_lift != null:
		# Kiểm tra LavaHazardZone_CaveMagma KHÔNG đốt Foxy đứng trên bờ & 2 phiến đá nhảy
		var hp_node := foxy.get_node("Health")
		var hp_before := int(hp_node.hp)
		var safe_pts := [
			Vector3(155.0, 3.05, -44.5),
			Vector3(155.0, 3.45, -48.5),
			Vector3(155.0, 3.45, -52.5),
			Vector3(155.0, 3.05, -56.2),
		]
		var lava_safe_ok := true
		for sp: Vector3 in safe_pts:
			foxy.velocity = Vector3.ZERO
			foxy.global_position = sp
			await frames(8)
			if int(hp_node.hp) < hp_before or foxy.global_position.distance_to(sp) > 1.0:
				lava_safe_ok = false
				print("  Lava hazard burned Foxy at safe pos=", sp, " new_pos=", foxy.global_position, " hp=", hp_node.hp)
				break
		check(lava_safe_ok, "LavaHazardZone_CaveMagma does NOT burn Foxy on safe banks or stepping stones")

		# Khe dung nham Xe Goòng rộng 15 m: cú nhảy xa nhất (Quạt) từ bờ Đông không sang được bờ Tây; rơi dung nham thì mất máu
		var hp_node_l := foxy.get_node("Health")
		hp_node_l.set("hp", 100)
		var rail_cross := false
		for lane_z: float in [-88.5, -94.0]:
			hp_node_l.call("heal_full")
			if await _best_jump_crosses(Vector3(197.8, 3.0, lane_z), "left", Vector3.LEFT, 14.8, 4.5):
				rail_cross = true
		check(not rail_cross, "Cave 3 15 m rail lava gap cannot be jumped even with the Fan's longest air dash")
		hp_node_l.call("heal_full")
		hp_node_l.set("invincible_timer", 0.0)
		await frames(90)
		var hp_lava := int(hp_node_l.get("hp"))
		_place_foxy(Vector3(190.5, 2.0, -92.0))
		await frames(8)
		check(int(hp_node_l.get("hp")) == hp_lava - 15 and foxy.global_position.x > 198.0,
			"Falling into the rail lava costs 15 HP and returns Foxy to the East bank (hp=%d/%d, pos=%s)" % [int(hp_node_l.get("hp")), hp_lava, str(foxy.global_position)])
		foxy.get_node("Health").heal_full()
		hp_before = int(hp_node.hp)

		# Đường ray + đá chặn + bệ chốt nằm trọn trên nền đá (không vắt qua dung nham); vách phía nam cầu không che Foxy
		var rail_on_rock := true
		for rz in 20:
			for rx: float in [178.3, 179.2, 180.1]:
				var rh := tdata.height_at(rx, -86.3 - 0.5 * rz)
				if absf(rh - 3.0) > 0.15:
					rail_on_rock = false
					print("  Rail off rock at ", Vector2(rx, -86.3 - 0.5 * rz), " y=", rh)
		check(rail_on_rock, "Magma_Minecart rail lies entirely on the West bank rock floor (no lava under the track)")
		var rim_low := true
		for sx in 27:
			for sz in 10:
				var rim_h := tdata.height_at(184.0 + 0.5 * sx, -81.5 + 0.5 * sz)
				if rim_h > 5.2:
					rim_low = false
					print("  Tall rock blocks camera at ", Vector2(184.0 + 0.5 * sx, -81.5 + 0.5 * sz), " y=", rim_h)
		var arena_dry := true
		for ax in 27:
			arena_dry = arena_dry and tdata.height_at(181.0 + 0.5 * ax, -77.0) > 2.8
		check(arena_dry, "Rail lava trench does not spill into the North edge of Arena_Magma_Main")
		check(rim_low, "No tall rock South of Magma_RailRamp hides Foxy on the bridge")

		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		# Thử phóng xe khi đá nứt bờ Tây còn chắn ray -> bật lùi
		m3_cart.call("on_part_hit", &"cart", foxy.global_position, false)
		await frames(55)
		check(not bool(m3_cart.get("is_on")), "Magma_Minecart rebounds when Magma_TrackBoulder still blocks West rail")
		# Đập đá chêm cầu bản lề từ bờ Đông khô (200.6, -84.5) hướng Tây (-X)
		var hp_before_m3_ramp := int(hp_node.hp)
		_place_foxy(Vector3(200.6, 3.05, -84.5))
		_face_dir(Vector3(-1.0, 0.0, 0.0))
		await frames(4)
		foxy.strike_objects()
		var min_m3_ramp_y := foxy.global_position.y
		for _f in 45:
			await physics_frame
			min_m3_ramp_y = minf(min_m3_ramp_y, foxy.global_position.y)
		check(bool(m3_ramp.get("is_on")), "Magma_RailRamp drops when its CrackedWedge on the East bank is hit with the Hammer")
		check(min_m3_ramp_y >= 2.7 and foxy.global_position.y >= 3.0 and int(hp_node.hp) == hp_before_m3_ramp,
			"Foxy does not fall or take lava damage when Magma_RailRamp drops (min_y=%.2f, end_y=%.2f, hp=%d)" % [min_m3_ramp_y, foxy.global_position.y, int(hp_node.hp)])
		# Kiểm tra đứng trên mặt cầu Magma_RailRamp sau khi hạ KHÔNG bị LavaHazardZone_CaveMagmaRay đốt
		var hp_on_ramp_before := int(hp_node.hp)
		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(188.5, 4.70, -84.5)
		await frames(8)
		check(int(hp_node.hp) == hp_on_ramp_before and absf(foxy.global_position.x - 188.5) < 0.8 and foxy.global_position.y > 3.6,
			"Dropped Magma_RailRamp is safe from LavaHazardZone_CaveMagmaRay")
		# Đi bộ thật từ bờ Đông qua cầu 15 m sang bờ Tây
		_place_foxy(Vector3(202.0, 3.05, -84.5))
		await frames(6)
		Input.action_press("left")
		for _w in 260:
			await physics_frame
			if foxy.global_position.x <= 181.5:
				break
		Input.action_release("left")
		check(foxy.global_position.x <= 181.5 and foxy.global_position.y >= 2.8 and int(hp_node.hp) == hp_on_ramp_before,
			"Foxy walks across the dropped 15 m Magma_RailRamp from East to West bank (pos=%s, hp=%d)" % [str(foxy.global_position), int(hp_node.hp)])
		# Ngay bờ Tây: đi bộ vòng qua xe tới đá nứt, đập đá rồi quay lại đập đuôi xe bằng strike_objects()
		var at_boulder := await _walk_to([Vector2(181.6, -87.5), Vector2(181.6, -93.2)], 6.0)
		_face_dir(Vector3(-1.0, 0.0, 0.0))
		await frames(4)
		foxy.strike_objects()
		await frames(30)
		check(at_boulder and bool(m3_tboulder.get("is_on")), "Foxy walks past the cart on the West bank and breaks Magma_TrackBoulder (pos=%s)" % str(foxy.global_position))
		var at_cart := await _walk_to([Vector2(181.6, -87.5), Vector2(179.8, -84.9)], 6.0)
		_face_dir(Vector3(-0.15, 0.0, -1.0))
		await frames(4)
		foxy.strike_objects()
		await frames(110)
		check(at_cart and bool(m3_cart.get("is_on")), "Foxy launches Magma_Minecart from behind with the Hammer (pos=%s)" % str(foxy.global_position))
		check(bool(m3_ramp.get("is_on")) and bool(m3_tboulder.get("is_on")) and bool(m3_cart.get("is_on")) and bool(m3_lift.get("is_unlocked")),
			"Magma_RailRamp + Magma_TrackBoulder + Magma_Minecart dock cleanly -> unlocks Magma_ForgeLift (ramp=%s boulder=%s cart=%s lift=%s)" % [
				m3_ramp.get("is_on"), m3_tboulder.get("is_on"), m3_cart.get("is_on"), m3_lift.get("is_unlocked")])
		var c3_ride_ok := await _ride_lift_to_top_and_step_off(m3_lift, 9.0)
		check(c3_ride_ok, "Foxy rides Magma_ForgeLift to y=9.0m without force_go_to_top and steps onto SummitCore floor")

	# Lõi Nhiệt Đỉnh: lửa phụt hình quạt (jet_mode) + 2 trụ đá chắn lửa
	var cf_names := ["CoreFlame_Source", "CoreFlame_Relay1", "CoreFlame_ForgeA", "CoreFlame_Relay2", "CoreFlame_ForgeB", "CoreFlame_Decoy"]
	var cf := {}
	for cfn: String in cf_names:
		var bn := c3.get_node_or_null(cfn) as Node3D if c3 else null
		if bn != null:
			cf[cfn] = bn
	var pillars: Array[Node3D] = []
	for pn: String in ["CoreFlame_Pillar_1", "CoreFlame_Pillar_2"]:
		var pnode := c3.get_node_or_null(pn) as StaticBody3D if c3 else null
		if pnode != null and pnode.is_in_group("flame_blocker") and (pnode.collision_layer & 1) != 0:
			pillars.append(pnode)
	var cf_chest := c3.get_node_or_null("Chest_MagmaCore") as StaticBody3D if c3 else null
	check(c3 != null and c3.get_node_or_null("MagmaCore_Brazier_NW") == null and c3.get_node_or_null("MagmaCore_Brazier_SW") == null,
		"No decorative braziers (MagmaCore_Brazier_NW / _SW) on the Lõi Nhiệt Đỉnh puzzle floor")
	var layout_ok := cf.size() == 6 and pillars.size() == 2 and m3_exit != null and cf_chest != null
	if layout_ok:
		for cfn: String in cf_names:
			var bn: Node3D = cf[cfn]
			var lit_ok := bool(bn.get("is_on")) == (cfn == "CoreFlame_Source")
			var lt: NodePath = bn.get("linked_target")
			if not bool(bn.get("jet_mode")) or not lit_ok or not lt.is_empty():
				layout_ok = false
				print("  CoreFlame bad layout: ", cfn, " jet=", bn.get("jet_mode"), " on=", bn.get("is_on"), " linked=", lt)
		if bool(m3_exit.get("is_open")) or not bool(cf_chest.get("is_locked")):
			layout_ok = false
	check(layout_ok, "t_core_flame_layout: 6 jet-mode braziers (only Source lit, no linked_target), 2 flame_blocker pillars, exit gate closed, chest locked")

	if layout_ok:
		await frames(3)
		var pillar_r := 0.8
		# Đồ thị "X thắp được Y": khoảng cách ngang <= jet_length, line_clear của chính lò, chỗ đứng Foxy X - dir*1.4 đi được
		var edges := {}
		var blocked_pair := ""
		var space := foxy.get_world_3d().direct_space_state
		for xn: String in cf_names:
			edges[xn] = []
			var xb: Node3D = cf[xn]
			for yn: String in cf_names:
				if yn == xn:
					continue
				var yb: Node3D = cf[yn]
				var dv := Vector2(yb.global_position.x - xb.global_position.x, yb.global_position.z - xb.global_position.z)
				if dv.length() > float(xb.get("jet_length")):
					continue
				var clear := bool(xb.call("line_clear", yb))
				if not clear:
					for pl in pillars:
						var pp := Vector2(pl.global_position.x, pl.global_position.z)
						var a2 := Vector2(xb.global_position.x, xb.global_position.z)
						var seg_t := clampf((pp - a2).dot(dv) / dv.length_squared(), 0.0, 1.0)
						if (a2 + dv * seg_t).distance_to(pp) <= pillar_r + 0.05:
							blocked_pair += "%s%s->%s by %s" % [", " if blocked_pair != "" else "", xn, yn, pl.name]
					continue
				var dn := dv.normalized()
				var stand := Vector2(xb.global_position.x, xb.global_position.z) - dn * 1.4
				var stand_ok := absf(tdata.height_at(stand.x, stand.y) - xb.global_position.y) <= 0.5
				for pl in pillars:
					if stand.distance_to(Vector2(pl.global_position.x, pl.global_position.z)) <= pillar_r + 0.45:
						stand_ok = false
				var q := PhysicsShapeQueryParameters3D.new()
				var sph := SphereShape3D.new()
				sph.radius = 0.4
				q.shape = sph
				q.transform = Transform3D(Basis(), Vector3(stand.x, xb.global_position.y + 1.0, stand.y))
				q.collision_mask = 1
				if not space.intersect_shape(q, 4).is_empty():
					stand_ok = false
				if stand_ok:
					(edges[xn] as Array).append(yn)
		# BFS từ Source
		var dist := {"CoreFlame_Source": 0}
		var queue: Array[String] = ["CoreFlame_Source"]
		while not queue.is_empty():
			var cur: String = queue.pop_front()
			for nx: String in edges[cur]:
				if not dist.has(nx):
					dist[nx] = int(dist[cur]) + 1
					queue.append(nx)
		print("  CoreFlame graph edges=", edges, " dist=", dist, " blocked=", blocked_pair)
		var src_edges: Array = edges["CoreFlame_Source"]
		check(not src_edges.has("CoreFlame_ForgeA") and not src_edges.has("CoreFlame_ForgeB") and blocked_pair != ""
			and dist.has("CoreFlame_ForgeA") and dist.has("CoreFlame_ForgeB") and int(dist.get("CoreFlame_ForgeB", 0)) >= 4,
			"t_core_flame_graph: Source cannot light ForgeA/ForgeB directly, a pillar blocks an in-range pair (%s), both forges reachable, Source->ForgeB needs %s jets (>= 4)" % [blocked_pair, str(dist.get("CoreFlame_ForgeB", "-"))])

		foxy.switch_weapon(Foxy3D.WEAPON_FAN)
		# t_core_flame_decoy: phụt từ Source về Decoy -> Decoy cháy, ForgeA không
		await _jet_from(cf["CoreFlame_Source"], cf["CoreFlame_Decoy"])
		check(bool(cf["CoreFlame_Decoy"].get("is_on")) and not bool(cf["CoreFlame_ForgeA"].get("is_on")) and not bool(cf["CoreFlame_Relay1"].get("is_on")),
			"t_core_flame_decoy: Fan jet from Source toward Decoy lights Decoy only (ForgeA stays dark)")

		# t_core_flame_solve: Source -> Relay1 -> ForgeA -> Relay2 -> ForgeB
		var chain := ["CoreFlame_Source", "CoreFlame_Relay1", "CoreFlame_ForgeA", "CoreFlame_Relay2", "CoreFlame_ForgeB"]
		var chain_ok := true
		for ci in range(chain.size() - 1):
			await _jet_from(cf[chain[ci]], cf[chain[ci + 1]])
			if not bool(cf[chain[ci + 1]].get("is_on")):
				chain_ok = false
				print("  CoreFlame solve stuck at ", chain[ci], " -> ", chain[ci + 1], " foxy=", foxy.global_position)
				break
		await frames(20)
		check(chain_ok and bool(cf["CoreFlame_ForgeA"].get("is_on")) and bool(cf["CoreFlame_ForgeB"].get("is_on"))
			and bool(m3_exit.get("is_open")) and not bool(cf_chest.get("is_locked")),
			"t_core_flame_solve: Fan jets Source->Relay1->ForgeA->Relay2->ForgeB light both forges, open MagmaExitRuneGate & unlock Chest_MagmaCore")

		# t_core_walk: từ đầu Bệ Nâng trên sàn Lõi Đỉnh (y 9; bệ tự hạ khi Foxy rời đi) đi bộ tới trước cổng ra đang mở
		if m3_lift != null:
			_place_foxy(Vector3(m3_lift.global_position.x, 9.3, m3_lift.global_position.z - 2.5))
			await frames(8)
			var core_ok := await _walk_to([Vector2(155.0, -88.0), Vector2(155.0, -91.0), Vector2(160.0, -93.0), Vector2(165.5, -96.0)], 8.0)
			check(core_ok and absf(foxy.global_position.y - 9.0) < 0.6,
				"t_core_walk: walk from ForgeLift top to the open MagmaExitRuneGate (end=%s)" % str(foxy.global_position))

	# t_no_cave_stakes: cọc cộng hưởng trong hang chỉ còn cụm 3 cọc dạy Búa ở Hầm Thợ Rèn (Secret01)
	var stake_left := 0
	var c4_root := scene.get_node_or_null("Gameplay/Cave4_Secret01")
	for stake_n in root.get_tree().get_nodes_in_group("resonance_stake"):
		if scene.is_ancestor_of(stake_n) and not (c4_root != null and c4_root.is_ancestor_of(stake_n)):
			stake_left += 1
	check(stake_left == 0, "t_no_cave_stakes: no resonance_stake outside the Secret01 Hammer tutorial (found %d)" % stake_left)

	if mm_target != null and mm_gate != null:
		# t_west_branch_walk (1/2): cổng rune còn đóng -> đi bộ Tây từ sảnh bị chặn trước cổng (x >= 136)
		_place_foxy(Vector3(147.0, 3.3, -66.0))
		await frames(8)
		await _walk_to([Vector2(110.0, -66.0)], 4.0)
		var closed_min_x := _walk_min_x
		check(not bool(mm_gate.get("is_open")) and closed_min_x >= 136.0,
			"t_west_branch_walk: closed MagmaCave_InnerGate stops a westward walk at the gate (min_x=%.2f >= 136)" % closed_min_x)
		check(absf(mm_target.rotation.y) < 0.05, "Cave 3 GunTarget faces South across the lava slot")
		foxy.switch_weapon(Foxy3D.WEAPON_GUN)
		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(144.5, 3.05, -66.5)
		_face_dir(Vector3(0.0, 0.0, -1.0))
		await frames(4)
		var gun_los := bool(foxy.call("_has_gun_line_of_sight", mm_target))
		var aimed := foxy.aim_at_nearest_enemy() as Node3D
		foxy.spawn_gun_bullet(Vector3(0.0, 0.0, -1.0))
		await frames(30)
		var gun_ok := gun_los and aimed == mm_target and bool(mm_target.get("is_on")) and bool(mm_gate.get("is_open")) and not mm_target.is_in_group("tail_hittable") and not mm_target.is_in_group("weapon_switch")
		if not gun_ok:
			print("  DEBUG GunTarget: pos=%s los=%s aimed=%s is_on=%s gate=%s th=%s ws=%s" % [foxy.global_position, gun_los, aimed, mm_target.get("is_on"), mm_gate.get("is_open"), mm_target.is_in_group("tail_hittable"), mm_target.is_in_group("weapon_switch")])
		check(gun_ok,
			"MagmaCave GunTarget auto-aims & activates via real GunBullet across lava slot, opens InnerGate & leaves weapon_switch group")
		# t_west_branch_walk (2/2): cổng đã mở -> đi bộ thẳng Tây 8 s từ sảnh tới phòng Tinh Anh (x <= 125)
		mm_gate.call("reveal", true)
		_place_foxy(Vector3(147.0, 3.3, -66.0))
		await frames(8)
		await _walk_to([Vector2(110.0, -66.0)], 8.0)
		var open_min_x := _walk_min_x
		check(open_min_x <= 125.0,
			"t_west_branch_walk: open MagmaCave_InnerGate lets Foxy walk west from Hub into the Elite chamber (min_x=%.2f <= 125)" % open_min_x)
		_place_foxy(Vector3(155.0, 3.3, -62.0))
		await frames(4)

	# Hang 4 Secret01 = khu hướng dẫn Búa: Bãi Thử Búa (quái cơ bản + Tê tê / Golem pha lê) → cổng → 3 cọc mở rương; không checkpoint
	var c4 := scene.get_node_or_null("Gameplay/Cave4_Secret01")
	var s1_arena := c4.get_node_or_null("Arena_Secret01_Hammer") if c4 else null
	var s1_gate := c4.get_node_or_null("Secret01_Gate") as Node3D if c4 else null
	var s1_chest := c4.get_node_or_null("Chest_Secret01") if c4 else null
	var s1_stakes: Array = []
	for sn in ["Secret01_Stake_A", "Secret01_Stake_B", "Secret01_Stake_C"]:
		var sk := c4.get_node_or_null(sn) if c4 else null
		if sk != null:
			s1_stakes.append(sk)
	var s1_cps := 0
	if c4 != null:
		for n in c4.find_children("*", "", true, false):
			if n.is_in_group("checkpoint"):
				s1_cps += 1
	check(s1_arena != null and s1_gate != null and s1_chest != null and s1_stakes.size() == 3 and s1_cps == 0
		and c4.get_node_or_null("Patrol_Secret01") == null,
		"Cave 4 Secret01 tutorial: one Hammer arena (no extra patrol), vault gate, 3 stakes & chest, no checkpoint")
	check(tdata.height_at(-165.0, 68.5) >= 2.5 and tdata.height_at(-170.0, 68.5) >= 2.5,
		"Cave 4 Secret01 has no pit / stream right after the entrance")
	if s1_arena != null:
		var hammer_foes := 0
		var total_foes := 0
		for wn in ["Wave1", "Wave2"]:
			for e in s1_arena.get_node(wn).get_children():
				total_foes += 1
				if e is MountainPangolin or e is MountainCrystalGolem:
					hammer_foes += 1
		check(total_foes >= 5 and hammer_foes >= 3 and hammer_foes < total_foes,
			"Bãi Thử Búa mixes basic foes with Hammer-countered ones (Pangolin / Crystal Golem): %d/%d" % [hammer_foes, total_foes])
	if s1_gate != null and s1_arena != null:
		check(not bool(s1_gate.get("is_open")), "Secret01_Gate stays shut before Bãi Thử Búa is cleared")
		s1_arena.set("done", true)
		await frames(30)
		check(bool(s1_gate.get("is_open")), "Clearing Bãi Thử Búa opens Secret01_Gate to the vault")
	if s1_chest != null and s1_stakes.size() == 3:
		check(bool(s1_chest.get("is_locked")), "Chest_Secret01 starts sealed")
		foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
		s1_stakes[0].on_tail_hit(foxy.global_position, false)
		await frames(6)
		check(bool(s1_stakes[0].get("is_on")) and not bool(s1_stakes[0].get("is_latched")) and bool(s1_chest.get("is_locked")),
			"One lit stake alone does not latch or unlock the chest")
		s1_stakes[1].on_tail_hit(foxy.global_position, false)
		s1_stakes[2].on_tail_hit(foxy.global_position, false)
		await frames(30)
		var all_latched := true
		for sk in s1_stakes:
			all_latched = all_latched and bool(sk.get("is_latched"))
		check(all_latched and not bool(s1_chest.get("is_locked")), "All 3 stakes lit together latch and unlock Chest_Secret01")

	var wf_arena := scene.get_node_or_null("Gameplay/Cave5_PocketWaterfall/Arena_PocketWaterfall")
	var mc_arena := scene.get_node_or_null("Gameplay/Cave6_PocketMidCliff/Arena_PocketMidCliff")
	var vl_arena := scene.get_node_or_null("Gameplay/Cave7_PocketVolcano/Arena_PocketVolcano")
	var wf_chest := scene.get_node_or_null("Gameplay/Cave5_PocketWaterfall/Chest_PocketWaterfall")
	var mc_chest := scene.get_node_or_null("Gameplay/Cave6_PocketMidCliff/Chest_PocketMidCliff")
	var vl_chest := scene.get_node_or_null("Gameplay/Cave7_PocketVolcano/Chest_PocketVolcano")
	check(wf_arena != null and mc_arena != null and vl_arena != null and wf_chest != null and mc_chest != null and vl_chest != null,
		"All 3 expanded Pocket Caves contain ArenaEncounters guarding their chests")

	if cp1 != null and cp2 != null:
		var hp_w := foxy.get_node("Health")
		await frames(90)  # hết bất tử của các bài trước
		hp_w.set("hp", 60)
		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(-181.0, 2.35, -51.9)
		await frames(8)
		var cp1_rp: Vector3 = cp1.call("get_respawn_position")
		check(foxy.global_position.distance_to(cp1_rp) < 1.5,
			"Touching Cave 1 stream water teleports Foxy to nearest checkpoint CP_Cave1_Hub (pos=%s, cp=%s)" % [str(foxy.global_position), str(cp1_rp)])

		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(0.0, 3.05, -42.8)
		await frames(6)
		check(foxy.global_position.distance_to(Vector3(0.0, 3.05, -42.8)) < 1.0,
			"Walking on HangPhaLe_Walkway_Mid above water does not false-trigger WaterHazard_CrystalVestibule")

		foxy.velocity = Vector3.ZERO
		foxy.global_position = Vector3(-11.5, 2.35, -59.5)
		await frames(8)
		var cp2_rp: Vector3 = cp2.call("get_respawn_position")
		check(foxy.global_position.distance_to(cp2_rp) < 1.5,
			"Touching Cave 2 deep water teleports Foxy to nearest checkpoint CP_Cave2_Hub (pos=%s, cp=%s)" % [str(foxy.global_position), str(cp2_rp)])

		# Từng khung hình lúc rơi nước: máu không bao giờ tụt (checkpoint có thể hồi đầy sau đó)
		hp_w.set("hp", 60)
		var min_hp_w := 60
		for wpos: Vector3 in [Vector3(-181.0, 2.35, -51.9), Vector3(-11.5, 2.35, -59.5)]:
			foxy.velocity = Vector3.ZERO
			foxy.global_position = wpos
			for _f in 60:
				await physics_frame
				min_hp_w = mini(min_hp_w, int(hp_w.get("hp")))
		check(min_hp_w == 60, "Falling into cave water never costs HP (min hp=%d/60)" % min_hp_w)

	_check_water_zones()
	await _check_abandoned_arena_counter()

	print("=== 6. Kiểm tra Chuyển Cảnh Hai Chiều `RegionTravel` (MountainRegion <-> MountainCaves) ===")
	scene.queue_free()
	await frames(4)
	RegionTravel.clear_kept()
	var sm := root.get_node_or_null("SaveManager")
	if sm != null and sm.has_method("set_value"):
		sm.call("set_value", "progress_world", "cleared_nodes", [])
		sm.call("set_value", "resume", "checkpoint", null)

	var ext := (ResourceLoader.load(EXTERIOR_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(ext)
	current_scene = ext
	await frames(8)
	var ext_p := ext.get("player") as Foxy3D
	ext_p.set("camera_focus_enabled", false)
	ext_p.get_node("Health").set("hp", 77)
	var p_m1_south := ext.get_node("Gameplay/CavePortals/Portal_Mine1_South") as MountainCavePortal
	# Foxy đang có bong bóng nói lúc qua cổng: màn cũ bị tách khỏi cây → bong bóng phải được cất, không bám vào node đã rời cây
	var dbox := root.get_node("DialogueManager").call("_ensure_box") as Node
	dbox.call("show_toast", {"name": "Foxy", "color": Color.ORANGE}, "Thử bong bóng lúc qua cổng", 30.0, ext_p)
	await frames(4)
	var toast_before := bool(dbox.call("is_toast_visible"))
	p_m1_south.call("_on_body_entered", ext_p)
	var arrived_caves := await wait_scene(CAVES_SCENE, ext, 5.0)
	var cave_sc := current_scene
	var cave_p := cave_sc.get("player") as Foxy3D if arrived_caves else null
	check(arrived_caves and cave_p != null and absf(cave_p.global_position.y - 3.3) < 0.8 and int(cave_p.get_node("Health").hp) == 77,
		"RegionTravel Exterior -> MountainCaves arrived at Cave1 South floor (pos=%s, hp=%s)" % [str(cave_p.global_position) if cave_p else "null", str(cave_p.get_node("Health").hp) if cave_p else "?"])
	check(toast_before and not bool(dbox.call("is_toast_visible")), "Speech bubble is put away when its speaker's scene is detached by the portal")
	check(RegionTravel.kept_scene(EXTERIOR_SCENE) == ext, "MountainRegion stays kept in memory during cave exploration")

	if arrived_caves and cave_p != null:
		# Thoát qua Cửa Bắc Hang 1 lên Tầng 3
		var p_m1_exit := cave_sc.get_node("CavePortals/CavePortal_Mine1_North") as MountainCavePortal
		p_m1_exit.call("_on_body_entered", cave_p)
		var back_ext := await wait_scene(EXTERIOR_SCENE, cave_sc, 5.0)
		var ext2 := current_scene
		var ext2_p := ext2.get("player") as Foxy3D if back_ext else null
		check(back_ext and ext2 == ext and ext2_p != null and absf(ext2_p.global_position.y - 29.3) < 0.8,
			"RegionTravel Cave1 North -> Exterior returned to same kept MountainRegion at y≈29m (pos=%s)" % [str(ext2_p.global_position) if ext2_p else "null"])

	print("\n=== TỔNG KẾT MOUNTAIN CAVES: %d PASS / %d FAIL ===" % [passes, failures.size()])
	var had_failures := not failures.is_empty()
	if had_failures:
		print("FAILED: ", failures)
	RegionTravel.clear_kept()
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		await frames(2)
	if sm != null and sm.has_method("set_value"):
		sm.call("set_value", "progress_world", "cleared_nodes", _saved_cleared_nodes)
		sm.call("set_value", "progress_chests", "opened", _saved_opened_chests)
		sm.call("set_value", "resume", "checkpoint", _saved_resume_cp)
	quit(1 if had_failures else 0)


## Nước: 0 sát thương; dung nham: 15
func _check_water_zones() -> void:
	var ok := true
	var n_water := 0
	var n_lava := 0
	for hz in root.get_tree().get_nodes_in_group("lava_hazard"):
		var dmg := int(hz.get("damage_amount"))
		if String(hz.name).begins_with("Water"):
			n_water += 1
			ok = ok and dmg == 0 and bool(hz.get("return_to_nearest_checkpoint"))
		else:
			n_lava += 1
			ok = ok and dmg == 15
	check(ok and n_water == 4 and n_lava == 3, "4 water zones deal 0 damage and return to the nearest checkpoint; 3 lava zones deal 15 (water=%d, lava=%d)" % [n_water, n_lava])
