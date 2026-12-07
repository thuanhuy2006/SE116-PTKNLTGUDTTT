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
	var saw_bolt := false
	for i in 500:
		await physics_frame
		p.velocity = Vector3.ZERO
		if e.state == ForestEnemy.State.WINDUP and e._warn_lane != null and e._warn_lane.visible:
			saw_lane = true
		if lvl.get_node_or_null("ThornBolt") != null:
			saw_bolt = true
		if hp.hp < hp0:
			break
	check(saw_lane, "nhắm có vệt đỏ")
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
	print("— Đèn Hồn")
	var o := next_origin()
	await reset_player(o + Vector3(0, 0, 8.0))
	var e: SwampLanternKeeper = spawn("res://entities/enemies/swamp/swamp_lantern_keeper.gd", o)
	var ally := spawn("res://entities/enemies/forest/boar.gd", o + Vector3(2.5, 0, -1.0))
	ally.detect_radius = 0.0       # đứng yên làm bia
	await frames(5)
	ally.hp = 10.0
	var hp0 := hp.hp
	var saw_heal_ring := false
	for i in 600:
		await physics_frame
		p.velocity = Vector3.ZERO
		if e.state == ForestEnemy.State.WINDUP and e._heal_ring.visible:
			saw_heal_ring = true
		if ally.hp > 10.0:
			break
	check(saw_heal_ring, "giơ đèn có vòng xanh")
	check(is_equal_approx(ally.hp, 10.0 + e.heal_amount), "đèn lóe hồi máu cho quái khác (10 → %.0f)" % ally.hp)
	check(hp.hp == hp0, "Foxy đứng xa không bị giật")
	check(e.global_position.distance_to(p.global_position) > 3.5, "còn bầy thì giữ khoảng cách (%.1f m)" % e.global_position.distance_to(p.global_position))
	# chém lúc giơ đèn → ngắt, không hồi máu
	ally.hp = 10.0
	var cut := false
	for i in 900:
		await physics_frame
		p.velocity = Vector3.ZERO
		if e.state == ForestEnemy.State.WINDUP and e._state_time > 0.3:
			e.take_hit(10.0, Vector3(0, 0, -1))
			cut = e.state != ForestEnemy.State.WINDUP
			break
	await frames(40)
	check(cut and is_equal_approx(ally.hp, 10.0), "chém lúc đang giơ đèn thì ngắt, bầy không được hồi máu")
	# một mình: mò tới giật
	ally.queue_free()
	await frames(5)
	await reset_player(e.global_position + Vector3(0, 0, 7.0))
	hp0 = hp.hp
	for i in 900:
		await physics_frame
		p.velocity = Vector3.ZERO
		if hp.hp < hp0:
			break
	check(hp.hp == hp0 - e.damage and e.global_position.distance_to(p.global_position) < 4.5,
		"một mình thì mò tới giật Foxy (máu %d → %d, cách %.1f m)" % [hp0, hp.hp, e.global_position.distance_to(p.global_position)])
	await clear_enemies()
