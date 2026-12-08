extends SceneTree
## Phản ứng của quái với từng vũ khí (ForestEnemy.weapon_react, 12/2026) – dựng trên sàn đấu phẳng của màn boss Rừng
## (bỏ boss). Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/weapon_react_autotest.gd

var fails := 0
var lvl: Node3D
var p: CharacterBody3D
var gp: Node3D


func check(n: String, ok: bool, info := "") -> void:
	print("CHECK ", n, " ", "PASS" if ok else "FAIL", "  ", info)
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func spawn(script: String, pos: Vector3) -> Node3D:
	var e: Node3D = load(script).new()
	e.set("patrol_radius", 0.0)
	gp.add_child(e)
	e.global_position = pos
	# đứng yên cho dễ đo (không đuổi Foxy), máu nhiều để không bị hạ giữa chừng
	e.set("detect_radius", 0.1)
	e.set("max_hp", 999.0)
	e.set("hp", 999.0)
	return e


func st(e: Node) -> int:
	return int(e.get("state"))


func _run() -> void:
	lvl = load("res://levels/forest/forest_boss.tscn").instantiate()
	root.add_child(lvl)
	gp = lvl.get_node("Gameplay")
	gp.get_node("Elderroot").queue_free()
	gp.get_node("BossArena").queue_free()
	p = lvl.get_node("Player")
	p.set("camera_focus_enabled", false)
	await frames(10)
	p.global_position = Vector3(0, 0.3, 13)
	var S := ForestEnemy.State
	# ---- 1. nhát Quạt đẩy lùi theo cỡ: thỏ (nhỏ) xa hơn bọ giáp (vừa); quái miễn đẩy (lợn) đứng yên
	var r: Node3D = spawn("res://entities/enemies/forest/rabbit.gd", Vector3(-4, 0.3, 4))
	var bt: Node3D = spawn("res://entities/enemies/forest/armored_beetle.gd", Vector3(0, 0.3, 4))
	var bo: Node3D = spawn("res://entities/enemies/forest/boar.gd", Vector3(4, 0.3, 4))
	await frames(20)
	var r0 := r.global_position
	var b0 := bt.global_position
	var o0 := bo.global_position
	for e in [r, bt, bo]:
		p.apply_enemy_displacement(e, Vector3(0, 0.6, -9.0), 0.3, &"fan_push")
	await frames(45)
	var dr := r.global_position.distance_to(r0)
	var db := bt.global_position.distance_to(b0)
	var dob := bo.global_position.distance_to(o0)
	check("fan_push_by_size", dr > 2.0 and db > 0.8 and db < dr and dob < 0.3, "thỏ %.1f bọ giáp %.1f lợn %.1f" % [dr, db, dob])
	# ---- 2. đẩy vào tường đá → đập vách: mất máu + choáng
	for e in [r, bt, bo]:
		e.queue_free()
	await frames(5)
	r = spawn("res://entities/enemies/forest/rabbit.gd", Vector3(0, 0.3, 2))
	await frames(20)
	DragonRockWall.spawn(gp, Vector3(0, 0, -1.2), Vector3(0, 0, 1), null)
	await frames(20)
	var hp0: float = r.get("hp")
	p.apply_enemy_displacement(r, Vector3(0, 0.3, -10.0), 0.3, &"fan_push")
	await frames(40)
	check("wall_slam", st(r) == S.STUN and is_equal_approx(hp0 - float(r.get("hp")), 30.0), "state=%d hp %.0f→%.0f" % [st(r), hp0, r.get("hp")])
	for w in get_nodes_in_group("dragon_rock"):
		w.call("shatter")
	r.queue_free()
	await frames(30)
	# ---- 3. lốc Quạt (E): nhấc bổng quái nhỏ, lốc tan → rơi → choáng
	p.global_position = Vector3(0, 0.3, 8)
	await frames(5)
	r = spawn("res://entities/enemies/forest/rabbit.gd", p.global_position + p.call("forward") * 5.0)
	await frames(20)
	var gy := r.global_position.y
	p.set("current_weapon", &"Fan")
	var tor: Node3D = p.call("spawn_fan_tornado", 5.5, 6.5, 1.2)
	var max_y := gy
	var lifted_state := false
	for i in 90:
		await physics_frame
		max_y = maxf(max_y, r.global_position.y)
		lifted_state = lifted_state or float(r.get("_lift_t")) > 0.0
	var landed := false
	for i in 200:
		await physics_frame
		if not bool(r.get("_airborne")) and float(r.get("_lift_t")) <= 0.0 and st(r) == S.STUN:
			landed = true
			break
	check("tornado_lift_drop_stun", lifted_state and max_y > gy + 0.8 and landed, "lên %.1f m, rơi choáng=%s" % [max_y - gy, landed])
	r.queue_free()
	await frames(60)
	# ---- 4. Búa đập tích lực: thỏ bị hất tung rồi choáng; lợn (miễn đẩy) choáng tại chỗ
	p.global_position = Vector3(0, 0.3, 4)
	await frames(10)
	var sc: Vector3 = p.global_position + p.call("forward") * 1.1
	r = spawn("res://entities/enemies/forest/rabbit.gd", sc + Vector3(-0.9, 0, 0))
	bo = spawn("res://entities/enemies/forest/boar.gd", sc + Vector3(1.0, 0, 0))
	await frames(20)
	p.set("current_weapon", &"Hammer")
	var ry := r.global_position.y
	p.call("hammer_knockup_slam", 3.0, 4.0, 1.0, true, Color.GREEN, 2)
	var air_max := ry
	for i in 30:
		await physics_frame
		air_max = maxf(air_max, r.global_position.y)
	check("hammer_launch_small", air_max > ry + 0.8 and st(r) == S.STUN, "bay %.1f m state=%d" % [air_max - ry, st(r)])
	check("hammer_stun_medium_immune", st(bo) == S.STUN, "lợn state=%d" % st(bo))
	r.queue_free()
	bo.queue_free()
	await frames(150)
	# ---- 5. Súng KHÔNG ngắt đòn (12/2026); thưởng sát thương: choáng do vũ khí ×1,5 (Kiếm ×2), đang bay ×1,3
	var r2: Node3D = spawn("res://entities/enemies/forest/rabbit.gd", Vector3(0, 0.3, 0))
	await frames(10)
	r2.call("_set_state", S.WINDUP)
	p.set("current_weapon", &"Gun")
	(r2.get_node("HurtArea3D") as HurtArea3D).take_damage(Vector3(0, 0, -1), 1.0)
	check("gun_no_interrupt", st(r2) == S.WINDUP, "state=%d" % st(r2))
	r2.call("_react_stun", 3.0)
	p.set("current_weapon", &"Sword")
	var h1: float = r2.get("hp")
	(r2.get_node("HurtArea3D") as HurtArea3D).take_damage(Vector3(0, 0, -1), 10.0)
	var d_sword: float = h1 - float(r2.get("hp"))
	p.set("current_weapon", &"Fan")
	h1 = r2.get("hp")
	(r2.get_node("HurtArea3D") as HurtArea3D).take_damage(Vector3(0, 0, -1), 10.0)
	var d_fan: float = h1 - float(r2.get("hp"))
	check("stun_bonus", is_equal_approx(d_sword, 20.0) and is_equal_approx(d_fan, 15.0), "kiếm %.0f quạt %.0f" % [d_sword, d_fan])
	r2.queue_free()
	await frames(10)
	# ---- 6. Tinh anh không bị đẩy, không còn thanh phá thế (bỏ 12/2026): búa đập nhiều lần không gục
	p.global_position = Vector3(0, 0.3, 13)
	var wolf: Node3D = spawn("res://entities/enemies/forest/night_wolf.gd", Vector3(0, 0.3, -2))
	await frames(20)
	var w0 := wolf.global_position
	var broke := false
	for i in 6:
		p.apply_enemy_displacement(wolf, Vector3(0, 9, -6), 0.5, &"hammer_slam")
		await frames(20)
		if st(wolf) == S.STUN:
			broke = true
	check("elite_no_poise", not broke and not ("poise_max" in wolf) and wolf.global_position.distance_to(w0) < 0.6, "state=%d dời %.2f" % [st(wolf), wolf.global_position.distance_to(w0)])
	wolf.queue_free()
	await frames(10)
	# ---- 7. Quạt thổi rơi quái bay (ong)
	var bee: Node3D = spawn("res://entities/enemies/forest/bee.gd", Vector3(0, 0.3, 2))
	await frames(60)
	var by := bee.global_position.y
	p.set("current_weapon", &"Fan")
	p.apply_enemy_displacement(bee, Vector3(0, 1.0, -6), 0.3, &"fan_push")
	var bee_land := false
	for i in 200:
		await physics_frame
		if st(bee) == S.STUN and not bool(bee.get("_airborne")) and bee.global_position.y < by - 0.5:
			bee_land = true
			break
	check("fan_knocks_flyer_down", bee_land, "y %.1f→%.1f state=%d" % [by, bee.global_position.y, st(bee)])
	bee.queue_free()
	await frames(10)
	# ---- 8. Tường đá chung: Búa đập (signal hammer_ground_slam) khi có quái gần → dựng đá
	var r3: Node3D = spawn("res://entities/enemies/forest/rabbit.gd", p.global_position + Vector3(6, 0, -4))
	await frames(10)
	p.set("current_weapon", &"Hammer")
	var n0 := get_nodes_in_group("dragon_rock").size()
	p.emit_signal("hammer_ground_slam", p.global_position, Vector3(0, 0, -1), false)
	await frames(5)
	check("rock_wall_anywhere", get_nodes_in_group("dragon_rock").size() == n0 + 1)
	r3.queue_free()
	await frames(5)
	p.set("_rock_wall_cd", 0.0)
	var n1 := get_nodes_in_group("dragon_rock").size()
	p.emit_signal("hammer_ground_slam", p.global_position, Vector3(0, 0, -1), false)
	await frames(5)
	check("no_rock_wall_out_of_combat", get_nodes_in_group("dragon_rock").size() == n1)
	# ---- 9. nhát Quạt thường (sweep_fan_hitbox) cũng đẩy lùi
	for w in get_nodes_in_group("dragon_rock"):
		w.call("shatter")
	await frames(30)
	p.global_position = Vector3(0, 0.3, 8)
	p.call("switch_weapon", &"Fan")
	await frames(10)
	var r4: Node3D = spawn("res://entities/enemies/forest/rabbit.gd", p.global_position + p.call("forward") * 1.4)
	await frames(15)
	var r40 := r4.global_position
	p.call("clear_fan_sweep_hits")
	p.call("sweep_fan_hitbox", 1.6)
	await frames(40)
	check("fan_swing_pushes", r4.global_position.distance_to(r40) > 1.5, "%.1f m" % r4.global_position.distance_to(r40))
	# ---- 10. Máu quái mới (file thông số) + sát thương vũ khí + hệ số boss
	var rb: Node3D = load("res://entities/enemies/forest/rabbit.gd").new()
	gp.add_child(rb)
	await frames(3)
	check("enemy_hp_rebalanced", is_equal_approx(float(rb.get("max_hp")), 75.0), str(rb.get("max_hp")))
	rb.queue_free()
	check("weapon_damage", int(p.get("hammer_damage")) == 45 and int(p.get("fan_damage")) == 5
		and int(p.get("sword_damage")) == 13
		and is_equal_approx(float(p.get("gun_damage")) * float(p.get("gun_bullet_scale")), 4.0))
	# ---- 11. Nộ tích theo đòn trúng (không cần hạ), boss nhiều hơn; Nội tại tự hồi theo thời gian
	var ru: Node3D = spawn("res://entities/enemies/forest/rabbit.gd", Vector3(6, 0.3, 8))
	await frames(5)
	p.call("set_ultimate_charge", 0.0)
	(ru.get_node("HurtArea3D") as Node).call("take_damage", Vector3.FORWARD, 13.0)
	var u1 := float(p.get("ultimate_charge"))
	check("ult_on_hit", u1 > 1.0 and u1 < 2.0 and not ru.call("is_dead"), "charge=%.2f" % u1)
	ru.add_to_group("boss")
	await frames(1)
	(ru.get_node("HurtArea3D") as Node).call("take_damage", Vector3.FORWARD, 13.0)
	var u2 := float(p.get("ultimate_charge")) - u1
	check("ult_on_boss_hit", u2 > u1 * 1.5, "boss +%.2f vs %.2f" % [u2, u1])
	ru.queue_free()
	p.call("set_passive", 0)
	await frames(200)
	var pv := int(p.call("get_passive"))
	check("passive_regen", pv >= 2 and pv <= 3, "passive=%d after 3.3s" % pv)
	p.call("set_ultimate_charge", 0.0)
	# ---- 12. Đạn Súng thường = 4 ST / viên (không còn hệ số ẩn 0,5)
	p.call("switch_weapon", &"Gun")
	p.set("passive_regen_interval", 0.0)
	await frames(10)
	p.global_position = Vector3(-10, 0.3, -6)   # tránh tường đá dựng ở các bước trước
	await frames(5)
	# headless: Súng nhắm theo con trỏ chuột → đặt thỏ đúng hướng con trỏ
	var aim: Vector3 = p.call("get_mouse_aim_direction")
	if aim.length_squared() < 0.01:
		aim = p.call("forward")
	var gr: Node3D = spawn("res://entities/enemies/forest/rabbit.gd", p.global_position + aim.normalized() * 5.0)
	await frames(10)
	p.call("face_direction", (gr.global_position - p.global_position).normalized(), true)
	var ghp := float(gr.get("hp"))
	p.set("gun_ammo", 20)
	var hits := 0
	var gd := 0.0
	for i in 90:
		if i % 15 == 0:
			Input.action_press("attack")
		elif i % 15 == 3:
			Input.action_release("attack")
		var hp_now := float(gr.get("hp"))
		if hp_now < ghp:
			hits += 1
			gd = maxf(gd, ghp - hp_now)
			ghp = hp_now
		await physics_frame
	Input.action_release("attack")
	check("gun_normal_shot_4", hits > 0 and gd > 3.9 and gd < 4.1, "hits=%d mỗi viên %.1f ammo=%s state=%s" % [hits, gd, p.get("gun_ammo"), p.fsm.current_state.name])
	gr.queue_free()
	# ---- 13. Tung R: bất tử (trong state Ultimate + ân hạn sau đó)
	var hn: Node = p.get_node("Health")
	var h0 := int(hn.get("hp"))
	hn.set("_invuln", 0.0)
	p.set("_ult_immune_t", 0.5)
	hn.call("damage", 10, p.global_position + Vector3.RIGHT)
	check("ult_immune", int(hn.get("hp")) == h0 and bool(p.call("is_damage_immune")), "hp %d→%d" % [h0, hn.get("hp")])
	await frames(40)
	check("ult_immune_ends", not bool(p.call("is_damage_immune")))
	# ---- 14. Cân bằng 12/2026: Kiếm gần như không đẩy, Súng thường không đẩy, Quạt đẩy xa
	p.global_position = Vector3(-10, 0.3, -6)
	await frames(5)
	var kb: Node3D = spawn("res://entities/enemies/forest/rabbit.gd", Vector3(-10, 0.3, -10))
	await frames(10)
	p.set("current_weapon", &"Gun")
	kb.call("take_hit", 1.0, Vector3(0, 0, -1))
	var k_gun := (kb.get("_knock") as Vector3).length()
	await frames(20)
	p.set("current_weapon", &"Sword")
	kb.call("take_hit", 1.0, Vector3(0, 0, -1))
	var k_sword := (kb.get("_knock") as Vector3).length()
	check("knock_by_weapon", k_gun < 0.01 and k_sword < 2.5, "súng %.1f kiếm %.1f" % [k_gun, k_sword])
	await frames(40)
	var k0 := kb.global_position
	p.apply_enemy_displacement(kb, Vector3(12.0, 0.6, 12.0), 0.3, &"fan_push")   # về phía giữa sân (không chạm vách)
	await frames(70)
	check("fan_push_far", kb.global_position.distance_to(k0) > 5.0, "%.1f m" % kb.global_position.distance_to(k0))
	kb.queue_free()
	# ---- 15. Tường đá Búa cao 4,5 m (cao hơn tầm nhảy ~3 m)
	var DRW = load("res://entities/bosses/mountain/dragon_rock_wall.gd")
	var w = DRW.new()
	check("rock_wall_height", float(w.get("height")) >= 4.4 and float(p.get("jump_speed")) ** 2 / (2.0 * float(p.get("gravity"))) < 3.6)
	w.free()
	# ---- 16. Quạt phản đạn: tơ Nhện bay ngược về nhện
	for rw in get_root().get_tree().get_nodes_in_group("dragon_rock"):
		rw.free()   # tường đá từ bước trước chắn đường tơ
	p.global_position = Vector3(7, 0.3, 7)
	var spd: Node3D = spawn("res://entities/enemies/forest/spider.gd", Vector3(7, 0.3, -2))
	await frames(10)
	var web = load("res://entities/enemies/forest/spider.gd").WebShot.new()
	web.set("spider", spd)
	web.set("velocity", Vector3(0, 0, 12))
	gp.add_child(web)
	web.global_position = Vector3(7, 0.9, 4.0)
	await frames(1)
	var hp_s := float(spd.get("hp"))
	p.call("ambush_probe", &"fan", Vector3(7, 0.9, 4.5), 1.5)
	check("fan_deflects_projectile", bool(web.get("deflected")))
	for i in 90:
		await physics_frame
		if float(spd.get("hp")) < hp_s:
			break
	check("deflected_hits_shooter", float(spd.get("hp")) < hp_s and int(spd.get("state")) == ForestEnemy.State.STUN, "hp %.0f → %.0f" % [hp_s, float(spd.get("hp"))])
	spd.queue_free()
	# ---- 17. R Quạt (Rồng Gió) gây sát thương cả tinh anh không cuốn lên được (gió cắt tại chỗ)
	p.global_position = Vector3(0, 0.3, 8)
	var elite: Node3D = spawn("res://entities/enemies/forest/night_wolf.gd", Vector3(0, 0.3, 4))
	elite.set("weapon_reactions", false)
	await frames(10)
	var ehp := float(elite.get("hp"))
	p.call("switch_weapon", &"Fan")
	p.set("ultimate_requires_charge", false)
	p.call("set_ultimate_charge", 100.0)
	p.call("face_direction", Vector3(0, 0, -1), true)   # rồng bay về phía tinh anh
	await frames(5)
	Input.action_press("ultimate")
	await frames(3)
	Input.action_release("ultimate")
	var drop_mid := 0.0
	for i in 60 * 5:
		await physics_frame
		if i == 60 * 3:
			drop_mid = ehp - float(elite.get("hp"))
	check("fan_ult_cuts_elite", drop_mid > 100.0, "tinh anh mất %.0f máu trong 3 s đầu" % drop_mid)
	await frames(60 * 4)
	elite.queue_free()
	p.set("ultimate_requires_charge", true)
	p.call("set_ultimate_charge", 0.0)
	p.set("passive_regen_interval", 1.5)
	p.call("switch_weapon", &"Sword")   # vũ khí đang cầm được lưu vào save – trả lại Kiếm cho các test khác
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
