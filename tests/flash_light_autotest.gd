extends SceneTree

## Sân Vô Tận: đèn chớp của chiêu chỉ chiếu lên sàn, Foxy và thân quái (`FlashLight.LAYER`) – hiệu ứng khác không cần biến
## thể shader "có đèn điểm" (vào sân nhanh hơn, chiêu đầu tiên không khựng). Màn khác giữ nguyên.
##   godot --headless --fixed-fps 60 --path . --script res://tests/flash_light_autotest.gd

const FlashLight := preload("res://components/perf/flash_light.gd")
const Warm := preload("res://components/perf/shader_warmup.gd")

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func marked(g: GeometryInstance3D) -> bool:
	return (g.layers & FlashLight.LAYER) != 0


func mats_of(g: GeometryInstance3D) -> Array:
	var mesh: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g is MultiMeshInstance3D else null)
	var out: Array = [g.material_override, g.material_overlay]
	if mesh != null:
		for i in mesh.get_surface_count():
			out.append(g.get_active_material(i) if g is MeshInstance3D else mesh.surface_get_material(i))
	return out


func _run() -> void:
	var outside := OmniLight3D.new()
	root.add_child(outside)
	check(outside.light_cull_mask != FlashLight.LAYER, "ngoài sân Vô Tận: đèn chiếu mọi thứ như cũ")
	outside.free()

	# đèn trời thứ hai (không đổ bóng) hoặc kiểu sương khác = biến thể khác cho MỌI vật liệu → vào phòng Boss phải dịch lại hết
	var erm := root.get_node("EndlessRunManager")
	for path: String in ["res://levels/endless/endless_arena.tscn"] + Array(erm.BOSS_SCENES) + ["res://levels/desert/pyramid_boss_room.tscn"]:
		var src := FileAccess.get_file_as_string(path)
		check(src.count('type="DirectionalLight3D"') == 1 and src.contains("\nfog_mode = 1\n"), "%s: 1 đèn trời, sương theo độ sâu" % path.get_file())
	erm.start_new_run(3)
	erm.unlocked_weapons.assign([&"Sword", &"Hammer"])
	erm.state = erm.RunState.SHOP
	change_scene_to_file("res://levels/endless/endless_arena.tscn")
	await frames(30)
	var a: Node = current_scene
	paused = false

	var flash := OmniLight3D.new()
	a.add_child(flash)
	check(flash.light_cull_mask == FlashLight.LAYER, "trong sân: đèn chớp chỉ chiếu lớp đã đánh dấu")
	flash.free()
	# (ngọn lửa, quầng sáng tự phát sáng – unshaded – không cần đèn)
	var ground: Array = a.view.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return Warm._is_lit(m.get_active_material(0)))
	check(not ground.is_empty() and ground.all(marked), "sàn + đất quanh sân vẫn sáng lên (%d mặt)" % ground.size())
	check(ground.all(func(g: GeometryInstance3D) -> bool: return (g.layers & 1) != 0), "vẫn giữ lớp vẽ cũ")
	var skins: Array = a.player.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.skin != null)
	check(not skins.is_empty() and skins.all(marked), "Foxy vẫn sáng lên (%d mảnh)" % skins.size())
	var e: Node3D = a.director._spawn(a.director.pool.of_tier(0)[0], Vector3(0, 0.3, 3))
	await frames(2)
	check(e.find_children("*", "MeshInstance3D", true, false).any(marked), "thân quái vẫn sáng lên")
	e.free()
	var fx := MeshInstance3D.new()
	a.add_child(fx)
	check(not marked(fx), "hiệu ứng sinh lúc đánh không nhận đèn")
	fx.free()

	# --- màn tải: chỉ vật đã đánh dấu mới vẽ thêm bản có đèn
	var w: Node = Warm.new()
	a.add_child(w)
	w._future_lights = [[Vector3.ZERO, 40.0]]
	w._collect(a)
	var lit := 0
	var stray: Array = []
	var ok_mats := {}
	for g: GeometryInstance3D in a.find_children("*", "GeometryInstance3D", true, false):
		if marked(g):
			for m: Material in mats_of(g):
				ok_mats[m] = true
	for it: Dictionary in w._items:
		if it.get("omni", false):
			lit += 1
			if not ok_mats.has(it.get("mat")):
				stray.append(w._describe(it))
	check(lit > 0 and stray.is_empty(), "%d vật liệu vẽ bản có đèn, thừa %s" % [lit, stray.slice(0, 4)])

	# --- bụi của tảng đá Búa (CPUParticles3D, có tính sáng) có trong phần vẽ trước, đúng bản instancing + đổ bóng
	var dust: Material = load("res://entities/bosses/mountain/dragon_rock_wall.gd").dust_mesh().material
	var hit: Array = w._items.filter(func(it: Dictionary) -> bool: return it.get("mat") == dust and it.inst)
	check(hit.size() == 1 and hit[0].shadow, "bụi đá của Búa được vẽ trước")
	w.free()
	Warm.warm(a, Callable(), "", false, [], [[Vector3.ZERO, 40.0]])
	await process_frame
	var lamp := root.find_children("WarmLamp", "OmniLight3D", true, false)
	check(lamp.size() == 1 and (lamp[0].light_cull_mask & 1) != 0, "đèn của màn tải chiếu được lên ô mẫu (lớp 1)")
	await frames(120)

	change_scene_to_packed(load("res://ui/title/title_screen.tscn") if ResourceLoader.exists("res://ui/title/title_screen.tscn") else PackedScene.new())
	await frames(5)
	var after := OmniLight3D.new()
	root.add_child(after)
	check(after.light_cull_mask != FlashLight.LAYER, "rời sân: đèn chiếu mọi thứ trở lại")
	after.free()

	# --- màn tải của sân chuẩn bị luôn phần làm mờ vật che, kể cả tảng đá Búa chỉ mọc lên giữa trận
	set_meta("warmup_test", true)
	erm.state = erm.RunState.SHOP
	change_scene_to_file("res://levels/endless/endless_arena.tscn")
	await frames(10)
	for i in 600:
		if not Warm.is_running():
			break
		await process_frame
	var occ: Node = current_scene.player.get_node("CameraOcclusionController")
	check(occ.get_node_or_null("FadeWarmup") != null, "vào sân: phần làm mờ vật che dựng ở màn tải")
	var rock: Node = load("res://entities/objects/mountain/mountain_slate_boulder.tscn").instantiate()
	var stones: Array = rock.find_children("*", "MeshInstance3D", true, false)
	check(not stones.is_empty() and stones.all(func(m: MeshInstance3D) -> bool: return m.mesh.has_meta(&"occ_tri")), "lưới của tảng đá Búa dựng sẵn (khỏi đọc ngược GPU giữa trận)")
	rock.free()

	# --- phòng Elderroot (không đặt sẵn đèn điểm): đòn rễ chớp sáng chỉ chiếu mặt đất, Foxy, Boss
	remove_meta("warmup_test")
	erm.is_active = false
	change_scene_to_file("res://levels/forest/forest_boss.tscn")
	await frames(20)
	var room: Node = current_scene
	var spark := OmniLight3D.new()
	room.add_child(spark)
	check(spark.light_cull_mask == FlashLight.LAYER, "phòng Elderroot: đèn chớp chỉ chiếu lớp đã đánh dấu")
	spark.free()
	var land: Array = room.find_children("*", "ForestTerrain", true, false)
	check(land.size() > 0 and land[0].find_children("*", "MeshInstance3D", true, false).all(marked), "mặt đất vẫn sáng lên")
	var body: Array = get_first_node_in_group("boss").find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.skin != null)
	check(body.size() > 0 and body.all(marked), "thân Boss vẫn sáng lên")
	print("KẾT QUẢ: %d FAIL" % fails)
	quit(1 if fails > 0 else 0)
