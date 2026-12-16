extends SceneTree
# Kiểm tra 6 loài "kẻ xâm lấn" (12/2026) trong phòng thử phẳng tests/foxy_3d_test.tscn.
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/invaders_autotest.gd
# Kiểm: nạp model + file thông số (cỡ) · bảng rơi nguyên liệu · Nấm Phình nổ + đám bào tử làm chậm · Mắt Gai bắn mũi gai ·
#       Bọ Nhảy đè trúng / rời vòng thì trượt · Sứa Nắng giáng cột nắng / rời vòng thì trượt · Bọc Bùn tách đôi (con không tách) ·
#       Đèn Hồn hồi máu cho bầy, một mình thì mò tới giật.

var lvl: Node3D
var p: CharacterBody3D
var hp: PlayerHealth
var fails := 0
var _slot := 0


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func spawn(script_path: String, at: Vector3) -> ForestEnemy:
	var e: ForestEnemy = (load(script_path) as Script).new()
	e.sleep_distance = 0.0
	e.patrol_radius = 0.0
	e.heal_drop_chance = 0.0
	lvl.add_child(e)
	e.global_position = at
	e.home = at
	return e


## Mỗi bài một chỗ riêng trên sàn (cách nhau 40 m) để không dính quái / hiệu ứng của bài trước
func next_origin() -> Vector3:
	_slot += 1
	return Vector3(-60.0 + 40.0 * float(_slot % 4), 0.3, -60.0 + 40.0 * float(_slot / 4))


func put_player(at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO


func reset_player(at: Vector3) -> void:
	put_player(at)
	await frames(75)          # hết bất tử sau đòn trước
	hp.heal_full()
	put_player(at)


func clear_enemies() -> void:
	for e in get_nodes_in_group("enemy"):
		(e as Node).queue_free()
	await frames(3)


func _initialize() -> void:
	lvl = load("res://tests/foxy_3d_test.tscn").instantiate()
	for n in ["WaveSpawner", "TrainingDummy", "Wall", "Platform", "HighPlatform", "Pillar"]:
		var c := lvl.get_node_or_null(n)
		if c:
			lvl.remove_child(c)
			c.free()
	# sàn rộng cho mọi bài
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	cs.shape = box
	cs.position.y = -0.5
	ground.add_child(cs)
	lvl.add_child(ground)
	get_root().add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Foxy3D")
	p.set("max_health", 100)       # thang 100 máu như các map thật (phòng thử để mặc định 3)
	if not p.is_in_group("player"):
		p.add_to_group("player")
	p.set("camera_focus_enabled", false)
	hp = p.get_node("Health")
	await frames(10)
	await t_setup()
	await t_spore()
	await t_seer()
	await t_hopper()
	await t_jelly()
	await t_blob()
	await t_keeper()
	await t_spore_heal()
	await t_jelly_shield()
	await t_bars_roles()
	await t_counter_desert()
	await t_counter_swamp()
	await t_counter_mountain()
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func t_setup() -> void:
	print("— nạp model / thông số / bảng rơi")
	var o := next_origin()
	put_player(o + Vector3(0, 0, 30))
	var list := [
		["res://entities/enemies/forest/spore_puff.gd", 1.5, "amber", 2],
		["res://entities/enemies/forest/thorn_seer.gd", 1.45, "amber", 1],
		["res://entities/enemies/desert/desert_glass_hopper.gd", 1.5, "sand_gem", 2],
		["res://entities/enemies/desert/desert_sun_jelly.gd", 1.6, "sand_gem", 1],
		["res://entities/enemies/swamp/swamp_mire_blob.gd", 1.6, "swamp_scale", 3],
		["res://entities/enemies/swamp/swamp_lantern_keeper.gd", 1.35, "swamp_scale", 3],
	]
	for i in list.size():
		var it: Array = list[i]
		var e := spawn(it[0], o + Vector3(i * 4.0, 0, 0))
		e.detect_radius = 0.0
		await frames(2)
		var clips_ok := e.anim != null
		for c in [&"Idle", &"Move", &"Alert", &"Telegraph", &"Attack", &"Hurt", &"Stun", &"Faint", &"Flee"]:
			clips_ok = clips_ok and e.anim.has_animation(c)
		check(e.model != null and clips_ok, "%s: model + đủ 9 clip" % e.display_name)
		check(is_equal_approx(e.total_scale(), it[1]), "%s: cỡ theo file thông số (%.2f)" % [e.display_name, e.total_scale()])
		var drop := GameMaterials.enemy_drop(e)
		check(drop[0] == it[2] and int(drop[1]) == it[3], "%s: rơi %s × %d (%s)" % [e.display_name, it[2], it[3], drop])
	await clear_enemies()


func t_spore() -> void:
	print("— Nấm Phình")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 1.6))
	var e: ForestSporePuff = spawn("res://entities/enemies/forest/spore_puff.gd", o)
	var hp0 := hp.hp
	var saw_ring := false
	for i in 400:
		await physics_frame
		p.velocity = Vector3.ZERO
		if e.state == ForestEnemy.State.WINDUP and e._ring.visible:
			saw_ring = true
		if hp.hp < hp0:
			break
	check(saw_ring, "phình mũ có vòng đỏ báo tầm nổ")
	check(hp.hp == hp0 - e.damage, "nổ bào tử trúng Foxy đứng sát (máu %d → %d)" % [hp0, hp.hp])
	await frames(2)
	var cloud := lvl.get_node_or_null("SporeCloud")
	check(cloud != null, "để lại đám bào tử")
	check(p.call("is_slowed"), "Foxy bị chậm")
	# đứng ngoài tầm nổ thì không dính
	await reset_player(o + Vector3(0, 0, 30))
	e.global_position = o
	await frames(120)
	put_player(o + Vector3(0, 0, 1.6))
	hp0 = hp.hp
	var dodged := false
	for i in 400:
		await physics_frame
		if e.state == ForestEnemy.State.WINDUP and e.windup_locked() and not dodged:
			dodged = true
			put_player(e.global_position + Vector3(0, 0.3, e.burst_reach() + 1.6))
		if dodged and e.state == ForestEnemy.State.RECOVER:
			break
		p.velocity = Vector3.ZERO
	check(dodged and hp.hp == hp0, "lùi ra khỏi vòng trước khi nổ thì không mất máu (%d → %d)" % [hp0, hp.hp])
	await clear_enemies()


func t_seer() -> void:
	print("— Mắt Gai")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 6.0))
	var e: ForestThornSeer = spawn("res://entities/enemies/forest/thorn_seer.gd", o)
	var hp0 := hp.hp
	var saw_lane := false
	var saw_pose := false
	var saw_bolt := false
	for i in 500:
		await physics_frame
		p.velocity = Vector3.ZERO
		if e.state == ForestEnemy.State.WINDUP and e._warn_lane != null and e._warn_lane.visible:
			saw_lane = true
		if e.state == ForestEnemy.State.WINDUP and e._pose != null and e._pose.rotation.x < -0.05:
			saw_pose = true
		if lvl.get_node_or_null("ThornBolt") != null:
			saw_bolt = true
		if hp.hp < hp0:
			break
	check(not saw_lane and saw_pose, "báo đòn bằng động tác lấy đà, không vẽ vệt đỏ (vệt %s, ngả người %s)" % [saw_lane, saw_pose])
	check(saw_bolt and hp.hp == hp0 - e.damage, "mũi gai trúng Foxy đứng yên (máu %d → %d)" % [hp0, hp.hp])
	await clear_enemies()


func t_hopper() -> void:
	print("— Bọ Nhảy Thủy Tinh")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 5.0))
	var e: DesertGlassHopper = spawn("res://entities/enemies/desert/desert_glass_hopper.gd", o)
	var hp0 := hp.hp
	var saw_mark := false
	var top := 0.0
	for i in 500:
		await physics_frame
		p.velocity = Vector3.ZERO
		if e.state == ForestEnemy.State.WINDUP and e._mark != null and e._mark.visible:
			saw_mark = saw_mark or e._mark.global_position.distance_to(p.global_position) < 1.0
		top = maxf(top, e.global_position.y)
		if hp.hp < hp0:
			break
	check(saw_mark, "vòng đỏ hiện ở chỗ Foxy đứng")
	check(top > 1.2, "bật nhảy theo cung (cao nhất %.1f m)" % top)
	check(hp.hp == hp0 - e.damage and e.global_position.distance_to(p.global_position) < 2.0,
		"đáp xuống đè trúng Foxy (máu %d → %d)" % [hp0, hp.hp])
	# rời vòng khi đã khóa → trượt
	await reset_player(o + Vector3(0, 0, 40))
	e.global_position = o
	e.velocity = Vector3.ZERO
	await frames(150)
	put_player(o + Vector3(0, 0, 5.0))
	hp0 = hp.hp
	var dodged := false
	for i in 500:
		await physics_frame
		if e.state == ForestEnemy.State.WINDUP and e.windup_locked() and not dodged:
			dodged = true
			put_player(p.global_position + Vector3(5.0, 0, 0))
		if dodged and e.state == ForestEnemy.State.RECOVER:
			break
		p.velocity = Vector3.ZERO
	check(dodged and hp.hp == hp0, "rời vòng lúc đã khóa thì không mất máu (%d → %d)" % [hp0, hp.hp])
	check(e._mark == null or not e._mark.visible, "đáp xong vòng đỏ tắt")
	await clear_enemies()


func t_jelly() -> void:
	print("— Sứa Nắng")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 6.0))
	var e: DesertSunJelly = spawn("res://entities/enemies/desert/desert_sun_jelly.gd", o)
	var hp0 := hp.hp
	var saw_mark := false
	for i in 600:
		await physics_frame
		p.velocity = Vector3.ZERO
		if e.state == ForestEnemy.State.WINDUP and e._mark != null and e._mark.visible:
			saw_mark = saw_mark or e._mark.global_position.distance_to(p.global_position) < 1.0
		if hp.hp < hp0:
			break
	check(saw_mark, "vòng đỏ hiện ở chỗ Foxy")
	check(hp.hp == hp0 - e.damage, "cột nắng trúng Foxy đứng yên (máu %d → %d)" % [hp0, hp.hp])
	check(e.global_position.distance_to(p.global_position) > 3.0, "sứa giữ khoảng cách (%.1f m)" % e.global_position.distance_to(p.global_position))
	await reset_player(o + Vector3(0, 0, 40))
	e.global_position = o
	await frames(150)
	put_player(o + Vector3(0, 0, 6.0))
	hp0 = hp.hp
	var dodged := false
	for i in 600:
		await physics_frame
		if e.state == ForestEnemy.State.WINDUP and e.windup_locked() and not dodged:
			dodged = true
			put_player(p.global_position + Vector3(4.0, 0, 0))
		if dodged and e.state == ForestEnemy.State.RECOVER:
			break
		p.velocity = Vector3.ZERO
	check(dodged and hp.hp == hp0, "rời vòng lúc đã khóa thì không mất máu (%d → %d)" % [hp0, hp.hp])
	await clear_enemies()


func _blobs() -> Array:
	return get_nodes_in_group("enemy").filter(func(n): return n is SwampMireBlob and not (n as SwampMireBlob).is_dead())


func t_blob() -> void:
	print("— Bọc Bùn")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 30))
	var e: SwampMireBlob = spawn("res://entities/enemies/swamp/swamp_mire_blob.gd", o)
	await frames(5)
	var big := e.total_scale()
	e.take_hit(999.0, Vector3(0, 0, -1))
	await frames(5)
	var kids := _blobs()
	check(kids.size() == e.split_count, "bị hạ thì tách thành %d con (%d)" % [e.split_count, kids.size()])
	var ok_small := kids.size() > 0
	for k in kids:
		var c := k as SwampMireBlob
		ok_small = ok_small and c.generation == 1 and c.total_scale() < big * 0.75 and is_equal_approx(c.max_hp, e.child_hp) \
			and c.material_drop == 0
	check(ok_small, "con nhỏ hơn, ít máu, không rơi nguyên liệu")
	await frames(40)
	var spread := kids.size() >= 2 and (kids[0] as Node3D).global_position.distance_to((kids[1] as Node3D).global_position) > 1.0
	check(spread, "hai con văng ra hai bên")
	for k in kids:
		(k as SwampMireBlob).take_hit(999.0, Vector3(0, 0, -1))
	await frames(5)
	check(_blobs().is_empty(), "con nhỏ bị hạ thì không tách nữa")
	# đòn táp
	await clear_enemies()
	await reset_player(o + Vector3(0, 0, 1.8))
	var b2: SwampMireBlob = spawn("res://entities/enemies/swamp/swamp_mire_blob.gd", o)
	var hp0 := hp.hp
	for i in 400:
		await physics_frame
		p.velocity = Vector3.ZERO
		if hp.hp < hp0:
			break
	check(hp.hp == hp0 - b2.damage, "lao táp trúng Foxy (máu %d → %d)" % [hp0, hp.hp])
	await clear_enemies()


func t_keeper() -> void:
	print("— Đèn Hồn (dây linh hồn, 12/2026)")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 9.0))
	var e: SwampLanternKeeper = spawn("res://entities/enemies/swamp/swamp_lantern_keeper.gd", o)
	var ally := spawn("res://entities/enemies/forest/boar.gd", o + Vector3(2.5, 0, -1.0))
	ally.detect_radius = 0.0       # đứng yên làm bia
	await frames(5)
	ally.hp = 10.0
	var hp0 := hp.hp
	var tethered := false
	var fast := false
	for i in 300:
		await physics_frame
		p.velocity = Vector3.ZERO
		tethered = tethered or e._tethers.has(ally)
		fast = fast or ally._buff_t > 0.0
		if ally.hp > 25.0:
			break
	check(tethered and ally.hp > 25.0, "nối dây linh hồn hồi máu liên tục (10 → %.0f)" % ally.hp)
	check(fast, "quái được nối dây tăng tốc")
	check(hp.hp == hp0, "Foxy đứng xa không bị giật")
	await frames(40)
	check(not e._orbs.is_empty() or e._orb_t > 0.0, "đốm sáng chạy dọc dây")
	# Không bị ngắt: đánh trúng Đèn Hồn dây vẫn giữ; chỉ chết mới đứt
	e.take_hit(5.0, Vector3(0, 0, -1))
	await frames(20)
	check(e._tethers.has(ally), "trúng đòn vẫn giữ dây (không ngắt)")
	var h1 := ally.hp
	e.take_hit(999.0, Vector3(0, 0, -1))
	await frames(60)
	check(ally.hp - h1 < 2.0 and e._tethers.is_empty(), "Đèn Hồn chết → dây đứt, ngừng hồi")
	await clear_enemies()


func t_spore_heal() -> void:
	print("— Nấm Hồi (sương hồi máu)")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 12.0))
	var e: ForestSporePuff = spawn("res://entities/enemies/forest/spore_puff.gd", o + Vector3(0, 0, -3.0))
	var ally := spawn("res://entities/enemies/forest/boar.gd", o + Vector3(1.5, 0, 0.0))
	var ally2 := spawn("res://entities/enemies/forest/rabbit.gd", o + Vector3(-1.5, 0, 0.0))
	ally.detect_radius = 0.0
	ally2.detect_radius = 0.0
	e.detect_radius = 20.0
	await frames(150)
	var fog: Node3D = e._fog
	check(fog != null and fog.healing(), "Nấm Hồi tỏa sương (đã tụ đủ)")
	check(e.global_position.distance_to(o) < 2.0, "nấm đi về giữa bầy (cách tâm %.1f m)" % e.global_position.distance_to(o))
	ally.hp = 10.0
	ally2.hp = 10.0
	await frames(60)
	check(ally.hp > 12.0 and ally2.hp > 12.0, "quái trong sương được hồi (%.1f / %.1f)" % [ally.hp, ally2.hp])
	var self_hp := e.hp
	e.hp = 20.0
	await frames(30)
	check(is_equal_approx(e.hp, 20.0), "nấm không tự hồi")
	e.hp = self_hp
	# Quạt thổi tan sương → ngừng hồi một lúc, rồi tụ lại
	p.call("ambush_probe", &"fan", fog.global_position + Vector3(2, 0, 0), 1.0)
	await frames(40)
	var h1 := ally.hp
	await frames(120)
	check(not fog.healing() and ally.hp - h1 < 0.5, "Quạt thổi tan sương → ngừng hồi (%.1f → %.1f)" % [h1, ally.hp])
	await frames(60 * 7)
	check(fog.healing(), "sau ~6 s sương tụ lại")
	# Nấm chết → sương tan
	e.take_hit(999.0, Vector3(0, 0, -1))
	await frames(70)
	check(not is_instance_valid(fog), "nấm chết → sương tan")
	await clear_enemies()


func t_jelly_shield() -> void:
	print("— Sứa Khiên (có đồng đội)")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 10.0))
	var e: DesertSunJelly = spawn("res://entities/enemies/desert/desert_sun_jelly.gd", o)
	var ally := spawn("res://entities/enemies/forest/boar.gd", o + Vector3(2.0, 0, -1.0))
	ally.detect_radius = 0.0
	e._shield_t = 0.0
	await frames(5)
	for i in 400:
		await physics_frame
		p.velocity = Vector3.ZERO
		if ally.shield_hp > 0.0:
			break
	check(ally.shield_hp > 0.0 and ally.has_shield_from(e), "nối tia sáng → quái nhận khiên (%.0f)" % ally.shield_hp)
	await frames(5)
	check(e._tethers.has(ally), "tia nối giữ nguyên khi khiên còn")
	var hp_a := ally.hp
	var pos := ally.global_position
	p.set("current_weapon", &"Sword")
	ally.take_hit(10.0, Vector3(0, 0, -1))
	check(is_equal_approx(ally.hp, hp_a), "Kiếm đánh vào khiên không mất máu")
	p.apply_enemy_displacement(ally, Vector3(0, 0, -12), 0.4, &"fan_push")
	p.apply_enemy_displacement(ally, Vector3(0, 9, -6), 0.5, &"hammer_slam")
	await frames(2)
	check(ally._knock.length() < 0.1 and not ally._airborne and ally.state != ForestEnemy.State.STUN, "còn khiên thì không bị đẩy / choáng (đẩy %.2f, st %d, khiên %.0f)" % [ally._knock.length(), ally.state, ally.shield_hp])
	e.take_hit(999.0, Vector3(0, 0, -1))
	await frames(3)
	check(ally.shield_hp <= 0.0, "sứa chết → khiên vỡ ngay")
	await clear_enemies()


func t_bars_roles() -> void:
	print("— Thanh máu mở rộng + vai trò")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 12.0))
	var g := spawn("res://entities/enemies/desert/desert_sandstone_golem.gd", o)
	var b := spawn("res://entities/enemies/forest/armored_beetle.gd", o + Vector3(3, 0, 0))
	g.detect_radius = 0.0
	b.detect_radius = 0.0
	await frames(5)
	g.take_hit(5.0, Vector3(0, 0, -1))
	b.take_hit(5.0, Vector3(0, 0, -1))
	await frames(12)
	var segs := 0
	for s in g._armor_segs:
		if (s as Node3D).visible:
			segs += 1
	check(g._armor_segs.size() == 6 and segs >= 5, "Golem: thanh giáp 6 ô trên thanh máu (%d ô sáng)" % segs)
	check(b._icons.has(&"armor") and (b._icons[&"armor"] as Node3D).visible, "Bọ giáp: biểu tượng khiên cạnh thanh máu")
	await clear_enemies()
	# Nhện (tầm xa): Foxy áp sát → nhảy lùi
	await reset_player(o + Vector3(0, 0, 12.0))
	var sp := spawn("res://entities/enemies/forest/spider.gd", o)
	await frames(30)
	put_player(sp.global_position + Vector3(0, 0, 2.0))
	await frames(2)
	var d0 := sp.global_position.distance_to(p.global_position)
	for i in 60:
		await physics_frame
		p.velocity = Vector3.ZERO
	check(sp.global_position.distance_to(p.global_position) > d0 + 1.5, "Nhện: Foxy áp sát thì lùi (%.1f → %.1f m)" % [d0, sp.global_position.distance_to(p.global_position)])
	# Bọ giáp (hộ vệ) đứng chắn giữa Foxy và Nhện
	var gb := spawn("res://entities/enemies/forest/armored_beetle.gd", o + Vector3(4, 0, -3))
	put_player(sp.global_position + Vector3(0, 0, 9.0))
	sp.detect_radius = 0.0
	sp.set("ranged_flee", 0.0)
	gb.detect_radius = 20.0
	for i in 300:
		await physics_frame
		p.velocity = Vector3.ZERO
	var to_p := (p.global_position - sp.global_position)
	var to_b := (gb.global_position - sp.global_position)
	check(to_b.length() < 4.5 and to_p.normalized().dot(to_b.normalized()) > 0.6, "Bọ giáp đứng chắn trước Nhện (cách %.1f m, dot %.2f)" % [to_b.length(), to_p.normalized().dot(to_b.normalized())])
	await clear_enemies()
	# Bầy Bọ hung: mỗi lúc tối đa 1 con lao vào
	await reset_player(o + Vector3(0, 0, 6.0))
	var pack: Array = []
	for i in 5:
		pack.append(spawn("res://entities/enemies/desert/desert_scarab.gd", o + Vector3(i - 2, 0, 0)))
	var max_att := 0
	for i in 600:
		await physics_frame
		p.velocity = Vector3.ZERO
		hp.hp = 100
		var n := 0
		for e in pack:
			if is_instance_valid(e) and (e.state == ForestEnemy.State.WINDUP or e.state == ForestEnemy.State.ATTACK):
				n += 1
		max_att = maxi(max_att, n)
	check(max_att == 1, "Bầy vây quanh, từng con lần lượt lao vào (tối đa cùng lúc: %d)" % max_att)
	await clear_enemies()


func weapon(w: StringName) -> void:
	p.set("current_weapon", w)


## Đánh 1 đòn `amount` bằng vũ khí `w`, trả về máu quái mất
func hit_with(e: ForestEnemy, w: StringName, amount := 10.0, dir := Vector3(0, 0, -1)) -> float:
	weapon(w)
	var h0 := e.hp
	e.take_hit(amount, dir)
	weapon(&"Sword")
	return h0 - e.hp


func t_counter_desert() -> void:
	print("— Khắc chế Sa mạc (Kiếm yếu, cần Quạt)")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 2.0))
	# Bọ Nhảy: Kiếm chỉ 35% + mảnh thủy tinh dội lại; Quạt lật ngửa → x1,5
	var h: DesertGlassHopper = spawn("res://entities/enemies/desert/desert_glass_hopper.gd", o)
	h.detect_radius = 0.0
	await frames(3)
	var hp0 := hp.hp
	check(is_equal_approx(hit_with(h, &"Sword"), 10.0 * h.sword_mult), "Bọ Nhảy: Kiếm chỉ gây %d%%" % int(h.sword_mult * 100))
	check(hp.hp < hp0, "Bọ Nhảy: chém sát bị mảnh thủy tinh dội lại (%d → %d)" % [hp0, hp.hp])
	hit_with(h, &"Fan")
	check(h.state == ForestEnemy.State.STUN, "Bọ Nhảy: đòn Quạt lật ngửa (choáng)")
	check(is_equal_approx(hit_with(h, &"Sword"), 10.0 * h.flipped_mult), "Bọ Nhảy: lật ngửa nhận x%.1f" % h.flipped_mult)
	await clear_enemies()
	# Linh thể bão cát: gió Quạt thổi tan bão
	var w: DesertSandstormWraith = spawn("res://entities/enemies/desert/desert_sandstorm_wraith.gd", o + Vector3(0, 0, -6))
	w.detect_radius = 0.0
	await frames(3)
	w.apply_wind_impulse(Vector3(0, 0, -5))
	check(not w.storm_active, "Linh thể bão cát: gió Quạt thổi tan bão")
	await clear_enemies()
	# Bọ Khiên Gương: mặt gương 10% + lóa; sau lưng đủ; Quạt bật gương → x1,6
	await reset_player(o + Vector3(0, 0, 2.0))
	var m: DesertMirrorMite = spawn("res://entities/enemies/desert/desert_mirror_mite.gd", o)
	m.detect_radius = 0.0
	m.face(Vector3(0, 0, 1))
	await frames(20)
	hp0 = hp.hp
	check(m.foxy_in_front() and is_equal_approx(hit_with(m, &"Sword"), 10.0 * m.front_mult), "Bọ Khiên Gương: chém vào gương chỉ %d%%" % int(m.front_mult * 100))
	check(hp.hp == hp0 - m.glare_damage, "Bọ Khiên Gương: chém gương bị lóa / dội (%d → %d)" % [hp0, hp.hp])
	put_player(o + Vector3(0, 0, -2.0))
	await frames(2)
	m.face(Vector3(0, 0, 1))
	m.visual.rotation.y = m._facing
	check(not m.foxy_in_front() and is_equal_approx(hit_with(m, &"Sword"), 10.0), "Bọ Khiên Gương: đánh sau lưng đủ sát thương")
	hit_with(m, &"Fan")
	check(m.is_exposed() and m.state == ForestEnemy.State.STUN, "Bọ Khiên Gương: đòn Quạt thổi bật gương (ngã ngửa)")
	check(is_equal_approx(hit_with(m, &"Sword"), 10.0 * m.exposed_mult), "Bọ Khiên Gương: lộ bụng nhận x%.1f" % m.exposed_mult)
	await clear_enemies()
	# Bọ Khiên Gương lao đập
	await reset_player(o + Vector3(0, 0, 3.0))
	var m2: DesertMirrorMite = spawn("res://entities/enemies/desert/desert_mirror_mite.gd", o)
	hp0 = hp.hp
	for i in 500:
		await physics_frame
		p.velocity = Vector3.ZERO
		if hp.hp < hp0:
			break
	check(hp.hp == hp0 - m2.damage, "Bọ Khiên Gương: lao đập gương trúng Foxy (%d → %d)" % [hp0, hp.hp])
	await clear_enemies()
	# Miệng Cồn Cát: còn gò cát Kiếm 15%; Quạt thổi bay cát → choáng, x1,5, hết giờ cát phủ lại
	await reset_player(o + Vector3(0, 0, 30))
	var d: DesertDuneMaw = spawn("res://entities/enemies/desert/desert_dune_maw.gd", o)
	d.detect_radius = 0.0
	await frames(3)
	check(d.is_covered() and is_equal_approx(hit_with(d, &"Sword"), 10.0 * d.covered_mult), "Miệng Cồn Cát: vùi cát Kiếm chỉ %d%%" % int(d.covered_mult * 100))
	d.apply_wind_impulse(Vector3(0, 0, -5))
	check(not d.is_covered() and d.state == ForestEnemy.State.STUN, "Miệng Cồn Cát: gió Quạt thổi bay gò cát (choáng)")
	check(is_equal_approx(hit_with(d, &"Sword"), 10.0 * d.exposed_mult), "Miệng Cồn Cát: lộ thân nhận x%.1f" % d.exposed_mult)
	await frames(int((d.exposed_time + d.exposed_stun + 0.5) * 60.0))
	check(d.is_covered(), "Miệng Cồn Cát: hết %.0f s cát phủ lại" % d.exposed_time)
	await clear_enemies()
	# Miệng Cồn Cát: đớp khi sát, phun cát khi xa
	await reset_player(o + Vector3(0, 0, 2.0))
	var d2: DesertDuneMaw = spawn("res://entities/enemies/desert/desert_dune_maw.gd", o)
	hp0 = hp.hp
	for i in 500:
		await physics_frame
		p.velocity = Vector3.ZERO
		if hp.hp < hp0:
			break
	check(hp.hp == hp0 - d2.damage, "Miệng Cồn Cát: đớp từ gò cát khi Foxy sát (%d → %d)" % [hp0, hp.hp])
	await reset_player(o + Vector3(0, 0, 7.0))
	hp0 = hp.hp
	var saw_orb := false
	for i in 600:
		await physics_frame
		p.velocity = Vector3.ZERO
		saw_orb = saw_orb or lvl.get_node_or_null("SandOrb") != null
		if hp.hp < hp0:
			break
	check(saw_orb and hp.hp < hp0, "Miệng Cồn Cát: phun cầu cát khi Foxy ở xa (%d → %d)" % [hp0, hp.hp])
	await clear_enemies()


func t_counter_swamp() -> void:
	print("— Khắc chế Đầm lầy (Kiếm + Quạt yếu, cần Súng)")
	var o := next_origin()
	# Bọc Bùn: bị Súng hạ thì không tách
	await reset_player(o + Vector3(0, 0, 30))
	var b: SwampMireBlob = spawn("res://entities/enemies/swamp/swamp_mire_blob.gd", o)
	await frames(3)
	hit_with(b, &"Gun", 999.0)
	await frames(5)
	check(_blobs().is_empty(), "Bọc Bùn: bị Súng hạ thì nổ gọn, không tách")
	# Bọc Bùn: chém sát bị bùn té chậm
	await reset_player(o + Vector3(0, 0, 1.5))
	var b2: SwampMireBlob = spawn("res://entities/enemies/swamp/swamp_mire_blob.gd", o)
	b2.detect_radius = 0.0
	await frames(3)
	hit_with(b2, &"Sword")
	check(p.call("is_slowed"), "Bọc Bùn: chém sát bị bùn té – Foxy chậm")
	await clear_enemies()
	# Túi Độc Trôi: chém nổ sát người → ăn vụ nổ; bắn Súng từ xa → không sao, quái khác dính
	await reset_player(o + Vector3(0, 0, 1.5))
	var t: SwampBloatDrifter = spawn("res://entities/enemies/swamp/swamp_bloat_drifter.gd", o)
	t.detect_radius = 0.0
	await frames(3)
	var hp0 := hp.hp
	var blast := t.blast_damage
	var fuse := t.fuse
	hit_with(t, &"Sword", 999.0)
	await frames(int(fuse * 60.0) + 15)
	check(hp.hp == hp0 - blast, "Túi Độc Trôi: chém nổ đứng sát ăn trọn vụ nổ (%d → %d)" % [hp0, hp.hp])
	await clear_enemies()
	await reset_player(o + Vector3(0, 0, 10.0))
	var t2: SwampBloatDrifter = spawn("res://entities/enemies/swamp/swamp_bloat_drifter.gd", o)
	t2.detect_radius = 0.0
	var victim := spawn("res://entities/enemies/forest/boar.gd", o + Vector3(1.5, 0, 0))
	victim.detect_radius = 0.0
	await frames(3)
	var v0 := victim.hp
	hp0 = hp.hp
	hit_with(t2, &"Gun", 999.0)
	await frames(int(fuse * 60.0) + 15)
	check(hp.hp == hp0, "Túi Độc Trôi: bắn Súng từ xa thì không dính nổ")
	check(victim.hp < v0, "Túi Độc Trôi: vụ nổ làm mất máu quái đứng gần (%.0f → %.0f)" % [v0, victim.hp])
	await clear_enemies()
	# Túi Độc Trôi tự nổ khi tới gần
	await reset_player(o + Vector3(0, 0, 4.0))
	var t3: SwampBloatDrifter = spawn("res://entities/enemies/swamp/swamp_bloat_drifter.gd", o)
	hp0 = hp.hp
	var saw_ring := false
	for i in 900:
		await physics_frame
		p.velocity = Vector3.ZERO
		if is_instance_valid(t3) and t3.state == ForestEnemy.State.WINDUP and t3._ring.visible:
			saw_ring = true
		if hp.hp < hp0:
			break
	check(saw_ring and hp.hp == hp0 - 15, "Túi Độc Trôi: phồng (vòng đỏ) rồi tự nổ trúng Foxy (%d → %d)" % [hp0, hp.hp])
	await clear_enemies()
	# Bóng Rêu: Foxy áp sát → hóa sương (đòn xuyên qua), bỏ chạy; trói chân từ xa
	await reset_player(o + Vector3(0, 0, 2.0))
	var g: SwampMossPhantom = spawn("res://entities/enemies/swamp/swamp_moss_phantom.gd", o)
	for i in 120:
		await physics_frame
		p.velocity = Vector3.ZERO
		if g.is_phased():
			break
	check(g.is_phased(), "Bóng Rêu: Foxy áp sát thì hóa sương")
	check(is_equal_approx(hit_with(g, &"Sword"), 0.0), "Bóng Rêu: hóa sương – đòn Kiếm xuyên qua")
	await frames(int(g.phase_time * 60.0) + 10)
	check(g.global_position.distance_to(p.global_position) > 5.0, "Bóng Rêu: vụt ra xa (%.1f m)" % g.global_position.distance_to(p.global_position))
	check(is_equal_approx(hit_with(g, &"Gun"), 10.0), "Bóng Rêu: hết hóa sương – Súng đủ sát thương")
	await clear_enemies()
	await reset_player(o + Vector3(0, 0, 7.0))
	var g2: SwampMossPhantom = spawn("res://entities/enemies/swamp/swamp_moss_phantom.gd", o)
	hp0 = hp.hp
	for i in 700:
		await physics_frame
		p.velocity = Vector3.ZERO
		if hp.hp < hp0:
			break
	check(hp.hp == hp0 - g2.damage and p.call("is_slowed"), "Bóng Rêu: rễ rêu trói chân – mất máu + chậm (%d → %d)" % [hp0, hp.hp])
	await clear_enemies()


func t_counter_mountain() -> void:
	print("— Khắc chế Núi (Kiếm + Quạt + Súng yếu, cần Búa)")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 30))
	# Rùa Lăng Kính
	var r: MountainPrismTortoise = spawn("res://entities/enemies/mountain/mountain_prism_tortoise.gd", o)
	r.detect_radius = 0.0
	await frames(3)
	var ok := true
	for w in [&"Sword", &"Fan", &"Gun"]:
		ok = ok and is_equal_approx(hit_with(r, w), 10.0 * r.shell_mult)
	check(ok, "Rùa Lăng Kính: Kiếm / Quạt / Súng chỉ %d%%" % int(r.shell_mult * 100))
	check(is_equal_approx(hit_with(r, &"Hammer", 30.0), 30.0) and r.is_flipped() and r.state == ForestEnemy.State.STUN, "Rùa Lăng Kính: Búa đủ sát thương + lật ngửa")
	check(is_equal_approx(hit_with(r, &"Sword"), 10.0 * r.flipped_mult), "Rùa Lăng Kính: lật ngửa nhận x%.1f" % r.flipped_mult)
	await clear_enemies()
	await reset_player(o + Vector3(0, 0, 8.0))
	var r2: MountainPrismTortoise = spawn("res://entities/enemies/mountain/mountain_prism_tortoise.gd", o)
	var hp0 := hp.hp
	for i in 700:
		await physics_frame
		p.velocity = Vector3.ZERO
		if hp.hp < hp0:
			break
	check(hp.hp == hp0 - r2.damage, "Rùa Lăng Kính: tia lăng kính trúng Foxy ở xa (%d → %d)" % [hp0, hp.hp])
	await clear_enemies()
	# Nhím Đá Cuộn
	await reset_player(o + Vector3(0, 0, 3.0))
	var s: MountainSpikeRoller = spawn("res://entities/enemies/mountain/mountain_spike_roller.gd", o)
	s.detect_radius = 0.0
	await frames(3)
	hit_with(s, &"Sword")
	check(s.is_curled(), "Nhím Đá Cuộn: bị chém thì cuộn tròn ngay")
	check(is_equal_approx(hit_with(s, &"Sword"), 10.0 * s.curled_mult), "Nhím Đá Cuộn: đang cuộn Kiếm chỉ %d%%" % int(s.curled_mult * 100))
	hit_with(s, &"Hammer", 30.0)
	check(s.state == ForestEnemy.State.STUN, "Nhím Đá Cuộn: Búa đập vỡ vảy (choáng)")
	check(is_equal_approx(hit_with(s, &"Sword"), 10.0 * s.cracked_mult), "Nhím Đá Cuộn: vỡ vảy nhận x%.1f" % s.cracked_mult)
	await clear_enemies()
	await reset_player(o + Vector3(0, 0, 5.0))
	var s2: MountainSpikeRoller = spawn("res://entities/enemies/mountain/mountain_spike_roller.gd", o)
	hp0 = hp.hp
	for i in 600:
		await physics_frame
		p.velocity = Vector3.ZERO
		if hp.hp < hp0:
			break
	check(hp.hp == hp0 - s2.damage, "Nhím Đá Cuộn: lăn húc trúng Foxy (%d → %d)" % [hp0, hp.hp])
	await clear_enemies()
	# Mạt Từ Thạch
	await reset_player(o + Vector3(0, 0, 30))
	var m: MountainLodestoneMite = spawn("res://entities/enemies/mountain/mountain_lodestone_mite.gd", o)
	m.detect_radius = 0.0
	await frames(3)
	ok = true
	for i in 3:
		ok = ok and is_equal_approx(hit_with(m, &"Gun"), 0.0)
	check(ok and m.charge() == 3, "Mạt Từ Thạch: hút đạn Súng – không mất máu, tích từ (%d)" % m.charge())
	check(is_equal_approx(hit_with(m, &"Sword"), 10.0 * m.blade_mult), "Mạt Từ Thạch: Kiếm chỉ %d%%" % int(m.blade_mult * 100))
	check(is_equal_approx(hit_with(m, &"Hammer", 30.0), 30.0 * m.hammer_mult) and m.charge() == 0, "Mạt Từ Thạch: Búa x%.1f + xả hết từ" % m.hammer_mult)
	await clear_enemies()
	await reset_player(o + Vector3(0, 0, 4.0))
	var m2: MountainLodestoneMite = spawn("res://entities/enemies/mountain/mountain_lodestone_mite.gd", o)
	var d0 := p.global_position.distance_to(o)
	var dmin := d0
	hp0 = hp.hp
	for i in 600:
		await physics_frame
		p.velocity = Vector3.ZERO
		dmin = minf(dmin, p.global_position.distance_to(m2.global_position))
		if hp.hp < hp0:
			break
	check(dmin < d0 - 0.8, "Mạt Từ Thạch: từ trường hút Foxy lại gần (%.1f → %.1f m)" % [d0, dmin])
	check(hp.hp == hp0 - m2.damage, "Mạt Từ Thạch: hút rồi đập trúng (%d → %d)" % [hp0, hp.hp])
	# tích từ rồi bắn trả
	await reset_player(o + Vector3(0, 0, 40.0))
	m2.global_position = o
	m2._charge = 4
	put_player(o + Vector3(0, 0, 8.0))
	var saw := false
	hp0 = hp.hp
	for i in 700:
		await physics_frame
		p.velocity = Vector3.ZERO
		saw = saw or lvl.get_node_or_null("ChargeShard") != null
		if hp.hp < hp0:
			break
	check(saw and hp.hp == hp0 - m2.shard_damage, "Mạt Từ Thạch: đã tích từ thì bắn trả mảnh sắt (%d → %d)" % [hp0, hp.hp])
	await clear_enemies()
