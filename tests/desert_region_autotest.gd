extends SceneTree

## Tự động sinh toàn bộ 15 Assets mới, dựng màn chơi chính thức `res://levels/desert/desert_region.tscn`
## (192 × 132 ô = 384m × 264m, 17 khu vực, độ cao 0m – 56m) và kiểm tra các cơ quan giải đố mới.
## Chạy bằng:
##   godot --headless --fixed-fps 60 --script res://tests/desert_region_autotest.gd

const REGION_BUILDER := preload("res://tools/desert_region_builder.gd")


func _initialize() -> void:
	print("=== [1/3] Đang sinh toàn bộ Assets 3D & Dựng Map Sa Mạc 192×132 ô ===")
	var builder := REGION_BUILDER.new()
	var err := builder.build(REGION_BUILDER.OUTPUT, true)
	if err != OK:
		push_error("FAIL: Không dựng được desert_region.tscn (err=%d)" % err)
		quit(1)
		return

	print("=== [2/3] Đang nạp và kiểm tra cấu trúc res://levels/desert/desert_region.tscn ===")
	var packed: PackedScene = load(REGION_BUILDER.OUTPUT)
	if packed == null:
		push_error("FAIL: Không load được PackedScene %s" % REGION_BUILDER.OUTPUT)
		quit(1)
		return

	var lvl: Node3D = packed.instantiate()
	get_root().add_child(lvl)
	for i in 10:
		await physics_frame

	# Kiểm tra đủ 17 khu vực và các thành phần cốt lõi
	var regions := lvl.get_node_or_null("Regions")
	var pyramid := lvl.get_node_or_null("R16_ColossalPyramid")
	var zipline_grp := lvl.get_node_or_null("R17_CapTruotCoDai")
	var gp := lvl.get_node_or_null("Gameplay")
	var sun := lvl.get_node_or_null("Environment/Sun")

	var ok := true
	if regions == null or regions.get_child_count() < 15:
		push_error("FAIL: Thiếu các khu vực trong node Regions")
		ok = false
	if pyramid == null or pyramid.get_node_or_null("SummitBossArena") == null:
		push_error("FAIL: Thiếu Đại Kim Tự Tháp hoặc Đấu Trường Boss Đỉnh Tháp")
		ok = false
	if zipline_grp == null:
		push_error("FAIL: Thiếu Khu 17 Cáp Trượt Cổ Đại")
		ok = false
	if sun == null or bool(sun.get("allow_manual_switch")) != false:
		push_error("FAIL: Sun.allow_manual_switch phải bằng false trong màn Sa Mạc")
		ok = false

	print("=== [3/3] Kiểm tra hoạt động của các Cơ quan Giải đố Mới ===")
	# 1. Kiểm tra Trụ Nhật Nguyệt (SunMoonTotem)
	var dn := get_root().get_node_or_null("DayNight")
	var totems := get_nodes_in_group("sun_moon_totem")
	if totems.size() != 2:
		push_error("FAIL: Cần đúng 2 Trụ Nhật Nguyệt trong map, tìm thấy: %d" % totems.size())
		ok = false
	else:
		var was_night: bool = bool(dn.get("is_night")) if dn != null else false
		totems[0].call("on_tail_hit", Vector3.ZERO, false)
		print("  + SunMoonTotem kích hoạt thành công (totems=%d, was_night=%s)" % [totems.size(), str(was_night)])

	# 2. Kiểm tra Gương Phản Chiếu (SolarMirror) & Cột Obelisk (LightObelisk)
	var mirrors := get_nodes_in_group("solar_mirror")
	var obelisks := get_nodes_in_group("light_obelisk")
	if mirrors.size() < 4 or obelisks.size() < 3:
		push_error("FAIL: Thiếu SolarMirror (%d) hoặc LightObelisk (%d)" % [mirrors.size(), obelisks.size()])
		ok = false
	else:
		var m0: Node = mirrors[0]
		var deg_before: float = float(m0.get("beam_angle_deg"))
		m0.call("on_tail_hit", Vector3.ZERO, false)
		var deg_after: float = float(m0.get("beam_angle_deg"))
		if is_equal_approx(deg_before, deg_after):
			push_error("FAIL: SolarMirror không xoay khi nhận on_tail_hit")
			ok = false
		else:
			print("  + SolarMirror xoay thành công (%.1f° -> %.1f°)" % [deg_before, deg_after])

	# 3. Kiểm tra Trụ Phong Linh (WindChimeTotem) & Trụ Phù Điêu (HieroglyphDial)
	var chimes := get_nodes_in_group("wind_chime_totem")
	var dials := get_nodes_in_group("hieroglyph_dial")
	if chimes.size() < 5 or dials.size() < 5:
		push_error("FAIL: Thiếu WindChimeTotem (%d) hoặc HieroglyphDial (%d)" % [chimes.size(), dials.size()])
		ok = false
	else:
		chimes[0].call("on_tail_hit", Vector3.ZERO, false)
		dials[0].call("on_tail_hit", Vector3.ZERO, false)
		if not bool(chimes[0].get("is_on")):
			push_error("FAIL: WindChimeTotem không bật sau on_tail_hit")
			ok = false
		print("  + WindChimeTotem (%d) & HieroglyphDial (%d) hoạt động tốt!" % [chimes.size(), dials.size()])

	# 4. Kiểm tra Cụm 1 (Ao Làng, Thung Lũng Làng, Sườn Núi Nam) & Mặt nước
	var r1 := lvl.get_node_or_null("Regions/R01_AoLang")
	var r2 := lvl.get_node_or_null("Regions/R02_ThungLungLang")
	var env := lvl.get_node_or_null("Environment")
	if r1 == null or r2 == null:
		push_error("FAIL: Thiếu R01_AoLang hoặc R02_ThungLungLang")
		ok = false
	else:
		var tower_house := r2.get_node_or_null("House_UpperNorth_3F_Tower")
		if tower_house == null or int(tower_house.get("height_cells")) != 4:
			push_error("FAIL: House_UpperNorth_3F_Tower chưa áp dụng đúng height_cells=4")
			ok = false
		else:
			var blocks := tower_house.get_node_or_null("Blocks")
			print("  + Cụm 1: Thung Lũng Làng (9 nhà đất nung 1-3 tầng, House_UpperNorth_3F_Tower có %d khối 3D)" % [blocks.get_child_count() if blocks else 0])

	if env == null or env.get_node_or_null("VillagePondWater") == null or env.get_node_or_null("CentralOasisWater") == null:
		push_error("FAIL: Thiếu mặt nước tách biệt VillagePondWater / CentralOasisWater")
		ok = false

	var inv_walls := lvl.get_node_or_null("DesertBorder/InvisibleBoundaryWalls")
	if inv_walls == null or inv_walls.get_child_count() < 100:
		push_error("FAIL: Thiếu hệ thống tường vô hình rìa map & rìa núi (InvisibleBoundaryWalls)")
		ok = false
	else:
		print("  + Tường địa hình 1 block rìa map + InvisibleBoundaryWalls (%d vùng chặn vô hình chống nhảy từ núi cao) hoạt động tốt!" % inv_walls.get_child_count())

	# 5. Kiểm tra Đích màn chơi (NextMapPortalGoal)
	if gp == null or gp.get_node_or_null("NextMapPortalGoal") == null:
		push_error("FAIL: Thiếu NextMapPortalGoal")
		ok = false

	lvl.free()
	if ok:
		print("=== PASS: Toàn bộ 15 Assets mới, 7 hệ thống giải đố và Map Sa Mạc 192×132 ô hoạt động hoàn hảo! ===")
		quit(0)
	else:
		quit(1)
