extends SceneTree
## Kiểm tra tự động bộ tài nguyên 3D Sa mạc và màn chơi thử nghiệm `res://levels/test/desert_test.tscn`.
## Chạy: godot --script res://tests/desert_test_autotest.gd -- build


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := args[0] if args.size() > 0 else "all"

	if mode == "build" or mode == "all":
		var asset_builder: Script = load("res://tools/desert_asset_builder.gd")
		var err1: Error = asset_builder.build_all()
		if err1 != OK:
			push_error("DesertAssetBuilder failed: %d" % err1)
			quit(1)
			return
		var test_builder: Script = load("res://tools/desert_test_builder.gd")
		var err2: Error = test_builder.new().build()
		if err2 != OK:
			push_error("DesertTestBuilder failed: %d" % err2)
			quit(1)
			return
		if mode == "build":
			await process_frame
			print("BUILD_OK")
			quit(0)
			return

	var ps: PackedScene = load("res://levels/test/desert_test.tscn")
	if ps == null:
		push_error("Không load được res://levels/test/desert_test.tscn")
		quit(1)
		return

	var lvl: Node3D = ps.instantiate()
	get_root().add_child(lvl)
	current_scene = lvl
	await _frames(15)

	var p: CharacterBody3D = lvl.get_node("Player")
	var terrain: GridMap = lvl.get_node("Terrain")
	var flora: Node3D = lvl.get_node("DesertFlora")
	var rocks: Node3D = lvl.get_node("DesertRocksAndRuins")
	var border: Node3D = lvl.get_node("DesertBorder")
	var dn := get_root().get_node("DayNight")

	if mode == "screenshot" and args.size() > 1:
		var out_dir := args[1]
		await _frames(10)
		get_root().get_texture().get_image().save_png(out_dir + "/desert_spawn.png")
		# Chụp Ngôi Làng Bỏ Hoang (Nhà lắp ghép theo khối 2×2×2m chuẩn tỉ lệ Player, Giếng nước cạn, Chum vỡ, Hàng rào gãy)
		p.global_position = Vector3(6.8 * 2.0, 3.2, 9.0 * 2.0)
		p.velocity = Vector3.ZERO
		await _frames(20)
		get_root().get_texture().get_image().save_png(out_dir + "/desert_village_square.png")
		# Chụp Khu Trại Lều Du Mục Rách (Lều lớn rách, Lều nhỏ gãy cọc chuẩn chiều cao Player, Đống lửa trại tắt)
		p.global_position = Vector3(7.8 * 2.0, 3.2, 13.8 * 2.0)
		p.velocity = Vector3.ZERO
		await _frames(20)
		get_root().get_texture().get_image().save_png(out_dir + "/desert_nomad_tents.png")
		p.global_position = Vector3(15.5 * 2.0, 3.2, 10.5 * 2.0)
		await _frames(10)
		get_root().get_texture().get_image().save_png(out_dir + "/desert_oasis.png")
		p.global_position = Vector3(28.5 * 2.0, 9.2, 5.5 * 2.0)
		await _frames(10)
		get_root().get_texture().get_image().save_png(out_dir + "/desert_temple.png")
		# Chụp ngoại thất Đại Kim Tự Tháp 3 Phòng (đứng trước cổng đại điện, mái 7 tầng hiển thị đầy đủ)
		p.global_position = Vector3(44.5 * 2.0, 5.2, 14.5 * 2.0)
		p.velocity = Vector3.ZERO
		await _frames(35)
		get_root().get_texture().get_image().save_png(out_dir + "/desert_pyramid_outside.png")
		# Đi vào bên trong Đại Kim Tự Tháp 3 Phòng (mái tự ẩn Cutaway lộ rõ 3 phòng, mở rương kho báu)
		p.global_position = Vector3(43.8 * 2.0, 5.3, 9.2 * 2.0)
		p.velocity = Vector3.ZERO
		for cname in ["RoyalTreasureChest_5", "WestTreasureChest1_6", "EastShrineChest_8"]:
			var ch_node := lvl.get_node_or_null("PyramidComplex/InteriorProps/" + cname)
			if ch_node and ch_node.has_method("on_tail_hit"):
				ch_node.on_tail_hit(p.global_position)
		await _frames(45)
		get_root().get_texture().get_image().save_png(out_dir + "/desert_pyramid_inside.png")
		lvl.free()
		await process_frame
		quit(0)
		return

	var fails := 0

	# 1. Kiểm tra GridMap sa mạc và Foxy đứng vững trên mặt đất h=1 (y=3.0)
	var ok_spawn := p.is_on_floor() and absf(p.global_position.y - 3.0) < 0.8 and terrain.get_used_cells().size() > 400
	print("RESULT spawn ", "PASS" if ok_spawn else "FAIL", " pos=", p.global_position.snapped(Vector3.ONE * 0.05), " cells=", terrain.get_used_cells().size())
	if not ok_spawn:
		fails += 1

	# 2. Kiểm tra số lượng thực vật, đá/tàn tích & Ngôi Làng Bỏ Hoang 3D trong màn
	var village := lvl.get_node_or_null("AbandonedVillage") as Node3D
	var ok_assets := flora.get_child_count() >= 30 and rocks.get_child_count() >= 15 and border.get_child_count() >= 100 and village != null and village.get_child_count() >= 20
	print("RESULT assets ", "PASS" if ok_assets else "FAIL", " flora=", flora.get_child_count(), " rocks=", rocks.get_child_count(), " village=", village.get_child_count() if village else 0, " border=", border.get_child_count())
	if not ok_assets:
		fails += 1

	# 3. Kiểm tra cơ chế Ngày/Đêm trên ốc đảo sa mạc (Hoa Mặt Trời & Cầu Ánh Trăng)
	var sun_flower := lvl.get_node("Gameplay/DesertSunFlower")
	var moon_bridge := lvl.get_node("Gameplay/OasisMoonBridge")
	var day_ok: bool = sun_flower.get("is_active") == true and moon_bridge.get("is_active") == false
	dn.set_night(true)
	await _frames(150)
	var night_ok: bool = sun_flower.get("is_active") == false and moon_bridge.get("is_active") == true
	dn.set_night(false)
	await _frames(150)
	var ok_daynight := day_ok and night_ok
	print("RESULT day_night ", "PASS" if ok_daynight else "FAIL", " day_ok=", day_ok, " night_ok=", night_ok)
	if not ok_daynight:
		fails += 1

	# 4. Kiểm tra Đại Kim Tự Tháp 3 Phòng: Cutaway mái đá + Camera + Rương kho báu + 3 phòng
	var pyr := lvl.get_node_or_null("PyramidComplex")
	var roof := lvl.get_node_or_null("PyramidComplex/RoofShell") as Node3D
	var in_props := lvl.get_node_or_null("PyramidComplex/InteriorProps") as Node3D
	var cam := p.get_node_or_null("Camera3D") as Camera3D
	p.global_position = Vector3(44.5 * 2.0, 5.2, 15.0 * 2.0)
	p.velocity = Vector3.ZERO
	await _frames(25)
	var outside_ok := roof != null and roof.visible == true and cam != null and absf(cam.position.y - 30.0) < 1.0

	# Bước vào bên trong Đại Kim Tự Tháp 3 Phòng (cx=44.5, cz=9.2)
	p.global_position = Vector3(43.8 * 2.0, 5.3, 9.2 * 2.0)
	p.velocity = Vector3.ZERO
	await _frames(45)
	var inside_cutaway_ok := roof != null and roof.visible == false and cam != null and cam.position.y < 26.0 and cam.fov < 27.5

	# Thử quất đuôi mở rương kho báu bên trong Kim Tự Tháp
	var chest := lvl.get_node_or_null("PyramidComplex/InteriorProps/RoyalTreasureChest_5")
	if chest and chest.has_method("on_tail_hit"):
		chest.on_tail_hit(p.global_position)
	await _frames(20)
	var chest_ok: bool = chest != null and bool(chest.get("is_open")) and in_props.get_child_count() >= 30

	# Đi ra ngoài lại -> Mái Kim Tự Tháp hiện lại & Camera trả về góc nhìn (0, 30, 30)
	p.global_position = Vector3(44.5 * 2.0, 5.2, 15.0 * 2.0)
	p.velocity = Vector3.ZERO
	await _frames(45)
	var exit_restore_ok: bool = roof.visible == true and absf(cam.position.y - 30.0) < 1.0
	var ok_pyramid: bool = pyr != null and outside_ok and inside_cutaway_ok and chest_ok and exit_restore_ok
	print("RESULT pyramid ", "PASS" if ok_pyramid else "FAIL",
		" outside=", outside_ok, " cutaway=", inside_cutaway_ok,
		" chest=", chest_ok, " restore=", exit_restore_ok,
		" props=", in_props.get_child_count() if in_props else 0)
	if not ok_pyramid:
		fails += 1

	# 5. Kiểm tra di chuyển lên Đền Cổ Sa Mạc (h=4, y=9.0) và chạm LevelGoal
	var goal_reached := [false]
	lvl.connect("level_completed", func(): goal_reached[0] = true)
	p.global_position = Vector3(30.5 * 2.0, 9.5, 4.5 * 2.0)
	p.velocity = Vector3.ZERO
	await _frames(20)
	var ok_goal: bool = goal_reached[0] and p.is_on_floor()
	print("RESULT temple_goal ", "PASS" if ok_goal else "FAIL", " reached=", goal_reached[0], " pos=", p.global_position.snapped(Vector3.ONE * 0.05))
	if not ok_goal:
		fails += 1

	lvl.free()
	await process_frame
	print("DONE fails=", fails)
	quit(0 if fails == 0 else 1)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
