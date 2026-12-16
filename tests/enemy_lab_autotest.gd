extends SceneTree
## Phòng thử quái (levels/test/enemy_lab.tscn) + cơ chế phục kích / điểm yếu / bẫy (12/2026).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/enemy_lab_autotest.gd

var fails := 0
var lvl: Node3D
var lab: Node
var p: CharacterBody3D


func check(n: String, ok: bool, info := "") -> void:
	print("CHECK ", n, " ", "PASS" if ok else "FAIL", "  ", info)
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func one(label: String) -> Node3D:
	for region in lab.ENEMIES:
		for r in lab.ENEMIES[region]:
			if r[0] == label:
				var arr: Array = lab.call("spawn", r[0], r[1], r[2])
				return arr[0] if arr.size() > 0 else null
	return null


func _run() -> void:
	lvl = load("res://levels/test/enemy_lab.tscn").instantiate()
	root.add_child(lvl)
	lab = lvl.get_node("Lab")
	p = lvl.get_node("Player")
	p.set("camera_focus_enabled", false)
	p.set("passive_regen_interval", 0.0)
	p.get_node("Health").set("immune", true)
	await frames(20)
	check("lab_floor", p.is_on_floor() or absf(p.global_position.y - 0.3) < 0.5, "y=%.2f" % p.global_position.y)
	# 1. gọi được mọi loại quái
	var bad := []
	for region in lab.ENEMIES:
		for r in lab.ENEMIES[region]:
			var arr: Array = lab.call("spawn", r[0], r[1], r[2])
			if arr.is_empty() or not is_instance_valid(arr[0]):
				bad.append(r[0])
	await frames(30)
	check("spawn_all", bad.is_empty(), str(bad))
	lab.call("_clear")
	await frames(10)
	var S := ForestEnemy.State
	# 2. Bọ cạp: búa trúng gò → lật ngửa, choáng, nhận đủ sát thương
	p.global_position = Vector3(0, 0.3, 6)
	var sc := one("Bọ cạp")
	sc.global_position = Vector3(0, 0.05, -4)
	sc.set("home", sc.global_position)
	await frames(10)
	check("scorpion_hidden", bool(sc.call("is_ambush_hidden")))
	var n := int(p.call("ambush_probe", &"hammer", sc.global_position + Vector3(0.5, 0, 0), 1.5))
	await frames(2)
	check("scorpion_flipped", n == 1 and int(sc.get("state")) == S.STUN and bool(sc.get("_flipped")), "n=%d st=%d" % [n, sc.get("state")])
	var hp0 := float(sc.get("hp"))
	p.set("current_weapon", &"Fan")
	(sc.get_node("HurtArea3D") as Node).call("take_damage", Vector3(0, 0, -1), 10.0)
	var dmg := hp0 - float(sc.get("hp"))
	check("scorpion_belly_bonus", absf(dmg - 15.0) < 0.1, "dmg=%.1f (×1,5, không chắn càng)" % dmg)
	p.call("switch_weapon", &"Sword")
	sc.queue_free()
	# 3. Bọ cạp: súng → trồi sớm + nổi giận
	var sc2 := one("Bọ cạp")
	sc2.global_position = Vector3(6, 0.05, -4)
	sc2.set("home", sc2.global_position)
	await frames(5)
	p.call("ambush_probe", &"gun", sc2.global_position, 0.3)
	await frames(60)
	check("scorpion_gun_enrage", not bool(sc2.call("is_ambush_hidden")) and float(sc2.get("_enrage_t")) > 0.0)
	sc2.queue_free()
	# 4. Rắn cát: ẩn (không trong group enemy), quạt → lộ màu nhưng nằm im, gần thì mổ phủ đầu
	var vp := one("Rắn cát")
	vp.global_position = Vector3(-6, 0.05, -2)
	vp.set("home", vp.global_position)
	await frames(10)
	check("viper_camo", bool(vp.call("is_ambush_hidden")) and not vp.is_in_group("enemy") and not (vp.get("visual") as Node3D).visible)
	p.call("ambush_probe", &"fan", vp.global_position, 0.5)
	await frames(30)
	check("viper_fan_reveal", (vp.get("visual") as Node3D).visible and vp.is_in_group("enemy") and int(vp.get("state")) in [S.IDLE, S.PATROL])
	vp.call("_set_camo", 1)
	p.global_position = vp.global_position + Vector3(0, 0.3, 2.0)
	await frames(6)
	check("viper_ambush_strike", int(vp.get("state")) in [S.WINDUP, S.ATTACK] and int(vp.get("damage")) > 10, "st=%d dmg=%d" % [vp.get("state"), vp.get("damage")])
	vp.queue_free()
	p.global_position = Vector3(0, 0.3, 6)
	# 5. Đỉa đang trồi + búa → chết
	var lc := one("Đỉa (từ hồ)")
	await frames(10)
	var died := [false]
	lc.connect("died", func(_e: Node) -> void: died[0] = true)
	p.call("ambush_probe", &"hammer", lc.global_position, 1.0)
	await frames(5)
	check("leech_knocked_back", died[0])
	# 6. Ếch: quạt ép nổi + choáng
	var fr := one("Ếch phun độc")
	await frames(10)
	check("frog_under", bool(fr.get("under")))
	p.call("ambush_probe", &"fan", fr.global_position, 1.0)
	await frames(3)
	check("frog_fan_surface", not bool(fr.get("under")) and int(fr.get("state")) == S.STUN)
	fr.queue_free()
	# 7. Golem sa thạch: không có điểm yếu (12/2026) – bắn sau lưng vẫn chỉ ăn sát thương khi còn giáp
	var gl := one("Golem")
	gl.global_position = Vector3(-4, 0.05, -10)
	gl.set("detect_radius", 0.1)
	await frames(10)
	p.set("current_weapon", &"Gun")
	var hpg := float(gl.get("hp"))
	gl.set_meta(&"gun_hit_pos", gl.global_position - (gl.call("forward") as Vector3) * 0.8 + Vector3.UP * 1.4)
	gl.set_meta(&"gun_hit_frame", Engine.get_physics_frames())
	(gl.get_node("HurtArea3D") as Node).call("take_damage", Vector3.ZERO, 4.0)
	var back := hpg - float(gl.get("hp"))
	check("golem_no_weak_point", not bool(gl.call("weak_point_active")) and back < 4.0, "sau %.1f" % back)
	p.call("switch_weapon", &"Sword")
	gl.queue_free()
	# 8. Bẫy: thỏ bị đẩy vào bụi gai
	var hz: Node3D = lvl.get_node("Lab/Gameplay/Hazard0")
	var rb := one("Thỏ")
	rb.set("detect_radius", 0.1)
	rb.global_position = hz.global_position + Vector3(0, 0.05, -3.0)
	await frames(10)
	var hpr := float(rb.get("hp"))
	p.apply_enemy_displacement(rb, Vector3(0, 0, 12), 0.4, &"fan_push")
	await frames(40)
	check("hazard_hit", float(rb.get("hp")) <= hpr - 30.0, "hp %.0f → %.0f" % [hpr, float(rb.get("hp"))])
	# 9. Hổ mang độn thổ: búa → ép trồi choáng
	var cb := one("Hổ mang")
	cb.global_position = Vector3(8, 0.05, -12)
	await frames(10)
	cb.set("_cur_move", 1)
	cb.call("_set_state", S.ATTACK)
	cb.call("_attack_start")
	await frames(40)
	var hid := bool(cb.call("is_ambush_hidden"))
	p.call("ambush_probe", &"hammer", cb.global_position, 1.0)
	await frames(3)
	check("cobra_forced_out", hid and int(cb.get("state")) == S.STUN and not bool(cb.get("_burrowing")), "hid=%s st=%d" % [hid, cb.get("state")])
	lab.call("_clear")
	await frames(5)
	# 10. Thật: bắn Súng vào gò bọ cạp (đạn dừng ở gò, bọ cạp trồi), đập Búa tích lực lên gò → lật ngửa
	p.global_position = Vector3(-10, 0.3, 20)
	await frames(5)
	p.call("switch_weapon", &"Gun")
	var aim: Vector3 = p.call("get_mouse_aim_direction")
	if aim.length_squared() < 0.01:
		aim = p.call("forward")
	var sc3 := one("Bọ cạp")
	sc3.global_position = p.global_position + aim.normalized() * 6.0 - Vector3(0, 0.25, 0)
	sc3.set("home", sc3.global_position)
	sc3.set("hunt_speed", 0.0)
	await frames(10)
	p.set("gun_ammo", 20)
	for i in 3:
		Input.action_press("attack")
		await frames(3)
		Input.action_release("attack")
		await frames(15)
	check("real_gun_reveals_scorpion", not bool(sc3.call("is_ambush_hidden")), "hidden=%s" % sc3.call("is_ambush_hidden"))
	sc3.queue_free()
	p.call("switch_weapon", &"Hammer")
	var sc4 := one("Bọ cạp")
	sc4.global_position = p.global_position + (p.call("forward") as Vector3) * 1.6 - Vector3(0, 0.25, 0)
	sc4.set("home", sc4.global_position)
	sc4.set("hunt_speed", 0.0)
	sc4.set("emerge_radius", 0.0)
	await frames(10)
	p.call("hammer_knockup_slam", 3.0, 8.0, 0.0, false, Color.ORANGE, 1)
	await frames(3)
	check("real_hammer_flips_scorpion", bool(sc4.get("_flipped")), "st=%d" % sc4.get("state"))
	p.call("switch_weapon", &"Sword")
	lab.call("_clear")
	await frames(5)
	# 11. Núi (12/2026)
	p.global_position = Vector3(0, 0.3, 14)
	await frames(5)
	var bt := one("Dơi")
	bt.global_position = Vector3(6, 0.05, 4)
	bt.set("home", bt.global_position)
	bt.set("detect_radius", 0.1)
	bt.set("drop_radius", 0.1)
	await frames(15)
	var bt_hid := bool(bt.call("is_ambush_hidden"))
	p.call("ambush_probe", &"hammer", bt.call("ambush_marker_pos"), 1.0)
	await frames(40)
	check("bat_hang_then_drop", bt_hid and not bool(bt.call("is_hanging")), "hid=%s hang=%s" % [bt_hid, bt.call("is_hanging")])
	var ml := one("Chuột chũi")
	ml.global_position = Vector3(-6, 0.05, 4)
	ml.set("home", ml.global_position)
	ml.set("hunt_speed", 0.0)
	ml.set("emerge_radius", 0.0)
	await frames(10)
	var ml_hid := bool(ml.call("is_ambush_hidden"))
	p.call("ambush_probe", &"hammer", ml.global_position, 1.0)
	await frames(3)
	var holes := 0
	holes = lvl.find_children("DirtHole*", "", true, false).size()
	check("mole_forced_out_hole", ml_hid and not bool(ml.call("is_ambush_hidden")) and holes > 0, "hid=%s holes=%d" % [ml_hid, holes])
	lab.call("_clear")
	await frames(5)
	# tê tê: đánh mạnh → cuộn thủ; búa lúc cuộn → lật ngửa
	var pg := one("Tê tê")
	pg.global_position = Vector3(0, 0.05, 4)
	pg.set("detect_radius", 0.1)
	await frames(10)
	p.call("switch_weapon", &"Sword")
	(pg.get_node("HurtArea3D") as Node).call("take_damage", Vector3(0, 0, -1), 14.0)
	await frames(2)
	var curled := float(pg.get("_curl_t")) > 0.0
	p.call("switch_weapon", &"Hammer")
	(pg.get_node("HurtArea3D") as Node).call("take_damage", Vector3(0, 0, -1), 20.0)
	await frames(2)
	check("pangolin_curl_flip", curled and bool(pg.get("_flipped")), "curl=%s flip=%s" % [curled, pg.get("_flipped")])
	p.call("switch_weapon", &"Sword")
	pg.queue_free()
	# thú pha lê: Súng trước mặt bị lệch
	var cbst := one("Thú pha lê")
	cbst.global_position = Vector3(0, 0.05, 6)
	cbst.set("detect_radius", 0.1)
	await frames(10)
	cbst.call("face", p.global_position - cbst.global_position)
	await frames(2)
	p.set("current_weapon", &"Gun")
	var hb := float(cbst.get("hp"))
	cbst.set_meta(&"gun_hit_pos", cbst.global_position + (cbst.call("forward") as Vector3) * 0.8 + Vector3.UP * 0.8)
	cbst.set_meta(&"gun_hit_frame", Engine.get_physics_frames())
	(cbst.get_node("HurtArea3D") as Node).call("take_damage", p.global_position - cbst.global_position, 10.0)
	var prism := hb - float(cbst.get("hp"))
	check("crystal_beast_prism", prism > 0.0 and prism <= 3.0, "dmg=%.1f" % prism)
	p.call("switch_weapon", &"Sword")
	cbst.queue_free()
	# golem pha lê: Súng vào giáp → không mất máu, có mảnh dội ngược
	var cg := one("Golem pha lê")
	cg.global_position = Vector3(-6, 0.05, 4)
	cg.set("detect_radius", 0.1)
	await frames(10)
	p.set("current_weapon", &"Gun")
	var hcg := float(cg.get("hp"))
	var acg := float(cg.get("armor"))
	cg.set_meta(&"gun_hit_pos", cg.global_position + (cg.call("forward") as Vector3) * 1.0 + Vector3.UP * 1.0)
	cg.set_meta(&"gun_hit_frame", Engine.get_physics_frames())
	(cg.get_node("HurtArea3D") as Node).call("take_damage", Vector3(0, 0, -1), 10.0)
	await frames(2)
	var shards := lvl.find_children("CrystalShard*", "", true, false).size()
	check("crystal_golem_reflect", float(cg.get("hp")) == hcg and float(cg.get("armor")) == acg and shards > 0, "hp %.0f→%.0f shards=%d" % [hcg, float(cg.get("hp")), shards])
	p.call("switch_weapon", &"Sword")
	cg.queue_free()
	# golem dung nham: giáp tự hồi, lõi lộ dưới 50%
	var lg := one("Golem dung nham")
	lg.global_position = Vector3(6, 0.05, 2)
	lg.set("detect_radius", 0.1)
	lg.set("regen_delay", 0.5)
	await frames(10)
	lg.set("armor", 10.0)
	await frames(150)
	check("lava_golem_armor_regen", float(lg.get("armor")) >= float(lg.get("armor_max")) - 0.1, "armor=%.0f" % float(lg.get("armor")))
	var core0 := bool(lg.call("weak_point_active"))
	lg.set("hp", float(lg.get("max_hp")) * 0.45)
	await frames(3)
	check("lava_golem_core", not core0 and bool(lg.call("weak_point_active")))
	lab.call("_clear")
	await frames(5)
	# 12. Tinh anh / quái lớn (12/2026)
	p.global_position = Vector3(0, 0.3, 14)
	await frames(5)
	# sói: một con chết → con kia nổi điên (3 cú, mỗi cú ×0,7)
	var w1 := one("Sói đêm")
	var w2 := one("Sói đêm")
	w1.global_position = Vector3(-3, 0.05, 4)
	w2.global_position = Vector3(3, 0.05, 4)
	w1.set("detect_radius", 0.1)
	w2.set("detect_radius", 0.1)
	await frames(10)
	var wd0 := int(w2.get("damage"))
	w1.call("take_hit", 99999.0, Vector3(0, 0, -1))
	await frames(5)
	check("wolf_enrage", bool(w2.call("is_enraged")) and int(w2.get("combo")) == 3 and int(w2.get("damage")) == roundi(wd0 * 0.7), "dmg %d→%d" % [wd0, int(w2.get("damage"))])
	lab.call("_clear")
	await frames(5)
	# linh thể bão: tường bão chặn sát thương, quạt → tan bão; gọi lốc cát; áp sát → dịch chuyển
	var wr := one("Linh thể bão")
	wr.global_position = Vector3(0, 0.05, 4)
	wr.set("detect_radius", 0.1)
	await frames(10)
	var whp := float(wr.get("hp"))
	wr.call("take_hit", 20.0, Vector3(0, 0, -1))
	var blocked := is_equal_approx(float(wr.get("hp")), whp)
	p.call("switch_weapon", &"Fan")
	wr.call("weapon_react", &"fan_push", Vector3(0, 0, -5), 0.0)
	await frames(2)
	wr.call("take_hit", 20.0, Vector3(0, 0, -1))
	check("wraith_wall_fan", blocked and not bool(wr.get("storm_active")) and float(wr.get("hp")) < whp - 19.0, "chặn=%s" % blocked)
	p.call("switch_weapon", &"Sword")
	wr.set("detect_radius", 30.0)
	wr.set("_blink_cd", 99.0)
	var torn := 0
	for i in 540:
		await physics_frame
		torn = lvl.find_children("SandTornado*", "", true, false).size()
		if torn > 0:
			break
	check("wraith_tornado", torn >= 1, "lốc=%d" % torn)
	if torn > 0:
		var tn: Node3D = lvl.find_children("SandTornado*", "", true, false)[0]
		p.call("ambush_probe", &"fan", tn.global_position, 1.0)
		await frames(25)
		check("wraith_tornado_fan", not is_instance_valid(tn) or not tn.is_in_group("sand_tornado"))
	wr.set("_blink_cd", 0.0)
	wr.set("storm_active", true)   # chỉ dịch chuyển khi tường bão còn
	wr.set("_storm_time", 0.0)
	var wpos: Vector3 = wr.global_position
	p.global_position = wpos + Vector3(0, 0.3, 2.0)
	var blinked := false
	var after_d := 0.0
	for i in 120:
		await physics_frame
		if bool(wr.call("is_blinking")):
			blinked = true
		elif blinked:
			after_d = wr.global_position.distance_to(p.global_position)
			break
		else:
			p.global_position = wr.global_position + Vector3(0, 0.3, 2.0)
	check("wraith_blink", blinked and after_d > 5.0, "cách %.1f" % after_d)
	lab.call("_clear")
	await frames(5)
	p.global_position = Vector3(0, 0.3, 14)
	# sói: vờn quanh (không lao thẳng vào), tru gọi thỏ
	var wv := one("Sói đêm")
	wv.global_position = Vector3(0, 0.05, 4)
	wv.set("detect_radius", 30.0)
	wv.set("howl_first", 0.0)
	wv.set("_howl_cd", 0.0)
	var rabbits := 0
	var min_d := 99.0
	for i in 240:
		await physics_frame
		if int(wv.get("state")) == S.CHASE:
			min_d = minf(min_d, wv.global_position.distance_to(p.global_position))
		rabbits = lvl.find_children("HowlRabbit*", "", true, false).size()
	check("wolf_orbit_howl", rabbits >= 2 and min_d > 3.0, "thỏ=%d gần nhất lúc vờn %.1f m" % [rabbits, min_d])
	lab.call("_clear")
	await frames(5)
	# bọ sừng: ấu trùng sống quá lâu thì tự nổ
	var lv: Node3D = load("res://entities/enemies/forest/beetle_larva.gd").new()
	lv.name = "TestLarva"
	lab.get_node("Gameplay").add_child(lv)
	lv.global_position = Vector3(0, 0.05, 30)
	lv.set("life_time", 1.5)
	lv.set("detect_radius", 0.1)
	var fused := false
	for i in 120:
		await physics_frame
		if is_instance_valid(lv) and bool(lv.call("is_fusing")):
			fused = true
		if not is_instance_valid(lv) or int(lv.get("state")) == S.DEAD:
			break
	check("larva_explode", fused and (not is_instance_valid(lv) or int(lv.get("state")) == S.DEAD))
	# hổ mang: nọc trúng → trúng độc, mất máu theo thời gian
	p.get_node("Health").set("immune", false)
	p.get_node("Health").set("hp", 100)
	p.global_position = Vector3(0, 0.3, 14)
	var gl2 = DesertAshAdder.VenomGlob.launch(lab.get_node("Gameplay"), p.global_position + Vector3(3, 2, 0), p.global_position, 0.3, 5)
	gl2.poison_secs = 3.0
	gl2.poison_tick_damage = 3
	await frames(30)
	var hp_a := int(p.get_node("Health").get("hp"))
	var pois := bool(p.call("is_poisoned")) and p.get_node_or_null("PoisonFX") != null
	var kb := Vector2(p.velocity.x, p.velocity.z).length()
	p.global_position = Vector3(6, 0.3, 14)   # ra khỏi vũng độc
	p.get_node("Health").set("_invuln", 0.0)
	await frames(200)
	var hp_b := int(p.get_node("Health").get("hp"))
	check("cobra_poison_dot", pois and kb < 1.0 and hp_a < 100 and hp_b <= hp_a - 6 and not bool(p.call("is_poisoned")) and p.get_node_or_null("PoisonFX") == null, "hp 100→%d→%d kb=%.1f" % [hp_a, hp_b, kb])
	p.get_node("Health").set("immune", true)
	p.get_node("Health").set("hp", 100)
	# hổ mang: dưới 50% lột da (để lại da + con thật độn thổ); quạt thổi gò → lộ
	var cbr := one("Hổ mang")
	cbr.global_position = Vector3(0, 0.05, 4)
	cbr.set("detect_radius", 30.0)
	await frames(10)
	cbr.call("take_hit", float(cbr.get("max_hp")) * 0.55, Vector3(0, 0, -1))
	await frames(40)
	var skins := lvl.find_children("CobraSkin*", "", true, false)
	var real_hidden := bool(cbr.call("is_ambush_hidden"))
	check("cobra_molt", skins.size() == 1 and bool(skins[0].get("is_skin")) and real_hidden, "skins=%d hidden=%s" % [skins.size(), real_hidden])
	p.call("ambush_probe", &"fan", cbr.call("ambush_marker_pos"), 1.0)
	await frames(3)
	check("cobra_fan_reveal", not bool(cbr.call("is_ambush_hidden")) and int(cbr.get("state")) == S.STUN)
	if skins.size() > 0:
		var sk: Node3D = skins[0]
		sk.call("take_hit", 1.0, Vector3(0, 0, -1))
		await frames(3)
		check("cobra_skin_vanish", not is_instance_valid(sk) or int(sk.get("state")) == S.DEAD)
	lab.call("_clear")
	await frames(5)
	# bọ cạp: quạt thổi gò → lộ + choáng
	var scf := one("Bọ cạp")
	scf.global_position = Vector3(-6, 0.05, 4)
	scf.set("home", scf.global_position)
	scf.set("hunt_speed", 0.0)
	scf.set("emerge_radius", 0.0)
	await frames(10)
	p.call("ambush_probe", &"fan", scf.global_position, 1.0)
	await frames(3)
	check("scorpion_fan_reveal", not bool(scf.call("is_ambush_hidden")) and int(scf.get("state")) == S.STUN)
	lab.call("_clear")
	await frames(5)
	# bọ sừng: bay giữ khoảng cách (không đuổi sát), bổ nhào rồi bay lại – không choáng
	p.global_position = Vector3(0, 0.3, 14)
	var rb2 := one("Bọ sừng")
	rb2.global_position = Vector3(0, 0.05, 8)
	rb2.set("detect_radius", 30.0)
	rb2.set("_dive_cd", 0.0)
	rb2.set("_summon_cd", 99.0)
	var landed := false
	var hover_min := 99.0
	var stunned := false
	var chase_t := 0.0
	for i in 420:
		await physics_frame
		var st := int(rb2.get("state"))
		chase_t = chase_t + 1.0 / 60.0 if st == S.CHASE else 0.0
		if chase_t > 1.5:   # sau khi bay lượn ổn định (không tính lúc vừa đáp xuống cạnh Foxy)
			hover_min = minf(hover_min, rb2.global_position.distance_to(p.global_position))
		if st == S.STUN:
			stunned = true
		if st == S.ATTACK and bool(rb2.get("_landed")):
			landed = true
	check("rhino_hover_dive", landed and not stunned and hover_min > 5.0, "landed=%s stun=%s gần nhất %.1f" % [landed, stunned, hover_min])
	lab.call("_clear")
	await frames(5)
	# golem sa thạch: ném đá, Quạt phản → vỡ giáp
	var gs := one("Golem")
	gs.global_position = Vector3(0, 0.05, 6)
	gs.set("detect_radius", 0.1)
	await frames(10)
	var ar0 := float(gs.get("armor"))
	var GS: Script = load("res://entities/enemies/desert/desert_sandstone_golem.gd")
	var rock: Node3D = GS.ThrownBoulder.launch(gs, gs.global_position + Vector3(0, 2.4, 0), gs.global_position + Vector3(0, 0, -5), 0.9, 15)
	await frames(20)
	rock.call("fan_deflect", rock.global_position)
	await frames(45)
	check("golem_boulder_deflect", float(gs.get("armor")) < ar0 - 1.0, "giáp %.0f→%.0f" % [ar0, float(gs.get("armor"))])
	lab.call("_clear")
	await frames(5)
	# 13. Đội hình mẫu: gọi đủ quái, đứng thành hàng
	p.global_position = Vector3(-10, 0.3, 20)
	await frames(5)
	for sq in lab.SQUADS:
		var got: Array = lab.call("spawn_squad", sq)
		var want := 0
		for it in sq[2]:
			want += int(it[1])
		check("squad_" + String(sq[0]).replace(" ", "_"), got.size() == want, "%d / %d" % [got.size(), want])
		await frames(30)
		lab.call("_clear")
		await frames(5)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
