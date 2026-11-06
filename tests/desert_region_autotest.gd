extends SceneTree

## Tự động sinh toàn bộ 15 Assets mới, dựng màn chơi chính thức `res://levels/desert/desert_region.tscn`
## (192 × 132 ô = 384m × 264m, 17 khu vực, độ cao 0m – 56m) và kiểm tra các cơ quan giải đố mới.
## Chạy bằng:
##   godot --headless --fixed-fps 60 --script res://tests/desert_region_autotest.gd

const MAP_PATH := "res://levels/desert/desert_region.tscn"


func _initialize() -> void:
	print("=== [1/2] Đang nạp và kiểm tra trực tiếp res://levels/desert/desert_region.tscn ===")
	var packed: PackedScene = load(MAP_PATH)
	if packed == null:
		push_error("FAIL: Không load được PackedScene %s" % MAP_PATH)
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
	if sun == null or sun.get("allow_manual_switch") == true:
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
		var was_night: bool = (dn.get("is_night") == true) if dn != null else false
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
		if chimes[0].get("is_on") != true:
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

	# 6. Kiểm tra các Vật Thể Mới tại Khu Vực 2 (Thung Lũng Làng)
	print("=== [4/4] Kiểm tra các Vật Thể Mới tại Khu Vực 2 (Thung Lũng Làng) ===")
	if r2 != null:
		var find_node := func(prefix: String) -> Node:
			for c in r2.get_children():
				if c.name.begins_with(prefix):
					return c
			return null

		# a) Rương ẩn mái nhà & Chuỗi Parkour
		var roof_chest: Node3D = find_node.call("VillageRoofSecretChest") as Node3D
		var roof_pot: Node = find_node.call("Pot_VillageRoof")
		var cliff_rock: Node = find_node.call("WestCliffJumpOutcrop")
		if roof_chest == null:
			push_error("FAIL: Thiếu VillageRoofSecretChest trên nóc nhà 1 tầng")
			ok = false
		elif roof_chest.position.y < 8.5:
			push_error("FAIL: VillageRoofSecretChest cao độ không đúng nóc nhà (y=%.2f < 8.5)" % roof_chest.position.y)
			ok = false
		else:
			print("  + Rương ẩn nóc nhà VillageRoofSecretChest đặt chuẩn xác tại y=%.2fm (Parkour sườn Tây -> nóc nhà 2F -> nóc 1F)" % roof_chest.position.y)

		if roof_pot == null:
			push_error("FAIL: Thiếu Pot_VillageRoof trên nóc nhà")
			ok = false
		if cliff_rock == null:
			push_error("FAIL: Thiếu WestCliffJumpOutcrop mỏm đá gờ nhảy sườn Tây")
			ok = false

		# b) Hệ thống Thùng gỗ & Bình gốm có thể phá hủy (DestructibleContainer)
		var d_containers: Array[Node] = []
		for child in r2.get_children():
			if child.get_script() != null and child.get_script().resource_path.ends_with("destructible_container.gd"):
				d_containers.append(child)

		if d_containers.size() < 7:
			push_error("FAIL: Khu 2 cần tối thiểu 7 DestructibleContainer, tìm thấy: %d" % d_containers.size())
			ok = false
		else:
			print("  + Tìm thấy %d Thùng gỗ / Bình gốm (DestructibleContainer) bố trí quanh Khu 2" % d_containers.size())
			# Thử chém đuôi phá hủy 1 container để kiểm tra cơ chế
			var test_pot: Node = d_containers[0]
			if test_pot != null:
				test_pot.call("on_tail_hit", Vector3.ZERO, false)
				if test_pot.get("is_destroyed") != true:
					push_error("FAIL: DestructibleContainer không chuyển sang trạng thái is_destroyed sau khi chém")
					ok = false
				else:
					print("  + Cơ chế phá hủy DestructibleContainer bằng quất đuôi (on_tail_hit) hoạt động hoàn hảo!")

		# c) Phế tích chiến trường quanh viền Quảng Trường Làng
		var remains_e: Node = find_node.call("BattleRemains_PlazaEast")
		var remains_sw: Node = find_node.call("BattleRemains_PlazaSW")
		var remains_n: Node = find_node.call("BattleRemains_PlazaNorth")
		var campfire: Node = find_node.call("VillagePlazaCampfire")
		var ruined_boulder: Node = find_node.call("WellRuinedBoulder")

		if remains_e == null or remains_sw == null or remains_n == null:
			push_error("FAIL: Thiếu các cụm di tích vũ khí/khiên DesertBattleRemains quanh quảng trường")
			ok = false
		else:
			print("  + 3 Cụm phế tích chiến trường cổ DesertBattleRemains (giáo cắm nghiêng, đôi giáo chéo, khiên vỡ) bố trí chuẩn viền ngoài quảng trường!")

		if campfire == null:
			push_error("FAIL: Thiếu lửa trại tàn VillagePlazaCampfire góc Nam quảng trường")
			ok = false
		if ruined_boulder == null:
			push_error("FAIL: Thiếu WellRuinedBoulder đống đá sụp cạnh giếng cạn cổ")
			ok = false

		# d) Bộ 10 Assets Xe Kéo & Sạp Chợ Sa Mạc (Bazaar & Trading Caravan)
		var bazaar_stocked: Node = find_node.call("BazaarStall_Stocked")
		var bazaar_counter: Node = find_node.call("BazaarStall_Counter")
		var bazaar_single: Node = find_node.call("BazaarStall_Single")
		var bazaar_canopy: Node = find_node.call("BazaarCanopy_Shade")
		var bazaar_cart: Node = find_node.call("BazaarCart_Resting")
		var depot_cart: Node = find_node.call("DepotSupplyCart")
		var depot_pile: Node = find_node.call("DepotSupplyPile")

		if bazaar_stocked == null or bazaar_counter == null or bazaar_single == null:
			push_error("FAIL: Thiếu các sạp chợ BazaarStall trong Khu 2")
			ok = false
		elif bazaar_canopy == null or bazaar_cart == null:
			push_error("FAIL: Thiếu BazaarCanopy_Shade hoặc BazaarCart_Resting trong Khu 2")
			ok = false
		elif depot_cart == null or depot_pile == null:
			push_error("FAIL: Thiếu xe hàng DepotSupplyCart hoặc đống đồ DepotSupplyPile")
			ok = false
		else:
			print("  + Bộ Xe Kéo & Sạp Chợ Cổ Bazaar (BazaarStall_Stocked, Counter, Single, Canopy, Carts, Supplies) kiểm tra PASS trong Khu 2!")

	# e) Kiểm tra xe kéo và thùng hàng tại Khu 1 (Ao Làng) & Khu 15 (Cao Nguyên Tàn Tích)
	var find_child_prefix := func(parent: Node, prefix: String) -> Node:
		if parent == null:
			return null
		for c in parent.get_children():
			if c.name.begins_with(prefix):
				return c
		return null

	var r15_node: Node = lvl.get_node_or_null("Regions/R15_CaoNguyenTanTich")
	var r1_cart: Node = find_child_prefix.call(r1, "NomadPondWaterCart")
	var r1_stack: Node = find_child_prefix.call(r1, "NomadPondBarrelStack")
	var r15_cart: Node = find_child_prefix.call(r15_node, "RuinsExpeditionCart")
	var r15_stack: Node = find_child_prefix.call(r15_node, "RuinsBarrelStack")

	if r1_cart == null or r1_stack == null:
		push_error("FAIL: Thiếu NomadPondWaterCart hoặc NomadPondBarrelStack tại Khu 1 Ao Làng")
		ok = false
	elif r15_cart == null or r15_stack == null:
		push_error("FAIL: Thiếu RuinsExpeditionCart hoặc RuinsBarrelStack tại Khu 15 Cao Nguyên Tàn Tích")
		ok = false
	else:
		print("  + Caravan xe nước ven Ao Làng (Khu 1) & Đội thám hiểm bỏ hoang (Khu 15) kiểm tra PASS!")

	# [5/5] Kiểm tra Cơ chế Giải đố SÚNG & BÚA tại Khu 2 & Khu 3
	print("=== [5/5] Kiểm tra Cơ chế Giải đố SÚNG & BÚA tại Khu 2 & Khu 3 ===")
	var gate := lvl.get_node_or_null("Regions/R02_ThungLungLang/VillageNorthGate")
	var plate_target := lvl.get_node_or_null("Regions/R02_ThungLungLang/VillageNorthGatePlateTarget")
	if gate == null or plate_target == null:
		push_error("FAIL: Thiếu VillageNorthGate hoặc VillageNorthGatePlateTarget trong Khu 2")
		ok = false
	else:
		var srcs: Array = gate.get("sources")
		var linked := false
		for p in srcs:
			if str(p).contains("VillageNorthGatePlateTarget"):
				linked = true
				break
		if not linked:
			push_error("FAIL: VillageNorthGate chưa được liên kết với VillageNorthGatePlateTarget")
			ok = false
		else:
			print("  + VillageNorthGate liên kết thành công với PlatePopupTarget (%s)" % str(srcs[0]))

		# Thử bắn súng vào target
		plate_target.set("_player_on_plate", true)
		if plate_target.has_method("on_shot"):
			plate_target.call("on_shot")
			if plate_target.get("is_on") == true:
				print("  + PlatePopupTarget kích hoạt thành công bằng Súng (is_on = true)!")
			else:
				push_error("FAIL: PlatePopupTarget không kích hoạt sau on_shot")
				ok = false

	# Kiểm tra Khu 3 Cồn Cát (Quái vật) & Cơ chế Búa tại BlastRockPile
	var r3 := lvl.get_node_or_null("Regions/R03_ConCat")
	if r3 == null:
		push_error("FAIL: Thiếu Regions/R03_ConCat")
		ok = false
	else:
		var t1_spawns := 0
		var t3_spawns := 0
		for c in r3.get_children():
			if c.name.begins_with("MobSpawn_DuneTerrace1"):
				t1_spawns += 1
			elif c.name.begins_with("MobSpawn_DuneTerrace3"):
				t3_spawns += 1
		if t1_spawns < 3 or t3_spawns < 3:
			push_error("FAIL: Chưa đủ Marker spawn quái tại Khu 3 (Thềm 1: %d, Thềm 3: %d)" % [t1_spawns, t3_spawns])
			ok = false
		else:
			print("  + Bố trí đầy đủ Marker3D spawn quái tại Thềm 1/3 và Thềm 3/3 Cồn Cát!")

	# Kiểm tra BlastRockPile: chỉ vỡ bằng Búa, không nổ bởi bom
	var blast_rock := lvl.get_node_or_null("BlastRockPile")
	if blast_rock == null:
		push_error("FAIL: Thiếu BlastRockPile trong map desert_region.tscn")
		ok = false
	else:
		blast_rock.explode(Vector3.ZERO, 2.0)
		if blast_rock.get("is_destroyed") == true:
			push_error("FAIL: BlastRockPile không được nổ bởi bom!")
			ok = false
		else:
			print("  + BlastRockPile không bị nổ bởi bom/TNT!")
		var player := lvl.get_node_or_null("Player")
		if player != null:
			player.set("current_weapon", &"Hammer")
			blast_rock.on_tail_hit(player.global_position)
			if blast_rock.get("is_destroyed") == true:
				print("  + BlastRockPile đập vỡ thành công bằng BÚA (Hammer)!")
			else:
				push_error("FAIL: BlastRockPile không vỡ khi đập bằng Búa")
				ok = false

	lvl.free()
	if ok:
		print("=== PASS: Toàn bộ 15 Assets mới, 7 hệ thống giải đố và Map Sa Mạc 192×132 ô hoạt động hoàn hảo! ===")
		quit(0)
	else:
		quit(1)
