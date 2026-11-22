extends SceneTree
# Kiểm tra tự động màn boss Rừng rậm (levels/forest/forest_boss.tscn – Elderroot).
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_boss_autotest.gd
# Một kịch bản nối tiếp: intro → kiếm trúng boss → cào → rễ trồi → nhảy đập → mốc 70% (vỏ + hoa + hạt rơi) → chém hoa → quỵ ×1,5
# → chết giữa trận (giữ mốc) → mốc 30% (hạt dày hơn, hoa khép nụ, mầm gai) → hạ boss → lõi + đích.
# In "CHECK <tên> PASS/FAIL"; cuối cùng "DONE fails=<n>".

var lvl: Node3D
var p: CharacterBody3D
var boss: Node
var arena: Node
var gate: Node
var fails := 0


func _initialize() -> void:
	lvl = load("res://levels/forest/forest_boss.tscn").instantiate()
	get_root().add_child(lvl)
	p = lvl.get_node("Player")
	p.set("camera_focus_enabled", false)
	boss = lvl.get_node("Gameplay/Elderroot")
	arena = lvl.get_node("Gameplay/BossArena")
	gate = lvl.get_node("Gameplay/Gate_Boss")
	await frames(10)
	await run()
	print("DONE fails=", fails)
	quit()


func check(name: String, ok: bool, info := "") -> void:
	print("CHECK ", name, " ", "PASS" if ok else "FAIL", "  ", info)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func secs(s: float) -> void:
	await frames(int(s * 60))


func hp() -> int:
	return p.get_node("Health").hp


func tp(pos: Vector3) -> void:
	p.global_position = pos + Vector3(0, 0.3, 0)
	p.velocity = Vector3.ZERO
	await frames(3)


func heal() -> void:
	p.get_node("Health").heal_full()


## Chờ tới khi boss vào trạng thái `st` (tối đa `limit` s)
func wait_state(st: int, limit: float) -> bool:
	var n := int(limit * 60)
	for i in n:
		if int(boss.get("state")) == st:
			return true
		await physics_frame
	return false


func run() -> void:
	var S := ElderrootBoss.State
	# --- Tường vô hình: nhảy lên gờ / sườn quanh sàn không được (nam, đông, tây)
	var esc := 0.0
	for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0.6, 0, 0.8)]:
		await tp(dir * 11.0)
		var act := "right" if dir.x > 0.5 else ("left" if dir.x < -0.5 else "down")
		Input.action_press(act)
		for k in 4:
			Input.action_press("jump")
			await frames(4)
			Input.action_release("jump")
			await frames(30)
		Input.action_release(act)
		esc = maxf(esc, Vector2(p.global_position.x, p.global_position.z).length())
	check("arena_walls", esc < 16.8, "max_r=%.1f" % esc)
	# --- Intro: bước vào lõi sàn → cổng khóa, boss trồi lên, thanh máu boss hiện
	await tp(Vector3(0, 0, 14))
	var open0: bool = gate.get("is_open")
	await tp(Vector3(0, 0, 7))
	await secs(0.5)
	var hud := lvl.get_node("HUD/GameHud")
	# HUD mới: đọc qua seam công khai BossBar thay vì biến riêng _boss_box của jungle_hud
	check("intro", open0 and not gate.get("is_open") and int(boss.get("state")) == S.INTRO and (hud.get_node("BossBar") as Control).visible,
		"gate_open_before=%s state=%d" % [open0, boss.get("state")])
	var chased := await wait_state(S.CHASE, 5.0)
	check("chase_after_intro", chased)
	# --- Kiếm thật trúng boss (HurtArea lớp 5)
	await tp(Vector3(0, 0, -0.4))
	p.face_direction(Vector3(0, 0, -1), true)
	var h0: float = boss.get("hp")
	for i in 3:
		Input.action_press("attack")
		await frames(2)
		Input.action_release("attack")
		await frames(24)
	check("sword_hits_boss", float(boss.get("hp")) < h0, "hp %.0f → %.0f" % [h0, boss.get("hp")])
	# --- Cào: đứng sát trước mặt, chờ đòn trúng (15)
	heal()
	var clawed := false
	for k in 3:
		await tp(Vector3(0, 0, 0.0))
		boss.set("_atk_cd", 0.0)
		if await wait_state(S.CLAW, 3.0):
			await secs(1.0)
			clawed = hp() <= 85
			break
	check("claw_hits", clawed, "hp=%d" % hp())
	# --- Cào 2 nhát: ép xác suất 100% → nhát 2 nối ngay sau nhát 1
	await wait_state(S.CHASE, 4.0)
	heal()
	var cc: PackedFloat32Array = boss.get("combo_chance")
	boss.set("combo_chance", PackedFloat32Array([1.0, 1.0]))
	await tp(Vector3(0, 0, 0.0))
	boss.set("_atk_cd", 0.0)
	var combo := false
	if await wait_state(S.CLAW, 3.0):
		for i in 150:
			await physics_frame
			if bool(boss.get("_combo")):
				combo = true
				break
	await secs(1.0)
	check("claw_combo", combo and hp() <= 70, "combo=%s hp=%d" % [combo, hp()])
	boss.set("combo_chance", cc)
	# --- Rễ trồi: đứng xa 9 m, ép gọi rễ
	await wait_state(S.CHASE, 4.0)
	heal()
	await tp(Vector3(0, 0, 7))
	boss.set("_atk_cd", 0.0)
	boss.set("_root_cd", 0.0)
	var rooted := await wait_state(S.ROOT, 3.0)
	await secs(1.8)
	check("root_eruption_hits", rooted and hp() == 88, "rooted=%s hp=%d" % [rooted, hp()])
	# --- Rễ nằm lại trên sân: chạm vào thì mất máu, ở trên cao (nhảy qua) thì không
	await wait_state(S.CHASE, 4.0)
	await tp(Vector3(3.5, 0, 7))
	boss.set("_atk_cd", 0.0)
	boss.set("_root_cd", 0.0)
	await wait_state(S.ROOT, 3.0)
	await tp(Vector3(9, 0, 9))
	await secs(1.6)
	var lanes: Array = boss.get("_lanes")
	var air_ok := false
	var touch_ok := false
	if lanes.size() > 0:
		var L: Dictionary = lanes[0]
		var o: Vector3 = L["origin"]
		var dv: Vector3 = L["dir"]
		heal()
		# lơ lửng trên hàng rễ (như đang nhảy qua): không mất máu
		p.global_position = o + dv * 5.0 + Vector3.UP * 2.2
		p.velocity = Vector3.ZERO
		await frames(4)
		air_ok = hp() == 100
		# rơi xuống / đứng trong hàng rễ: mất máu
		await frames(40)
		touch_ok = hp() == 92
	check("root_linger_touch", air_ok and touch_ok, "lanes=%d air=%s touch=%s hp=%d" % [lanes.size(), air_ok, touch_ok, hp()])
	# --- Nhảy đập: Foxy đứng xa lâu → boss nhảy tới, vòng đỏ báo chỗ rơi, đứng yên thì trúng 15
	await wait_state(S.CHASE, 4.0)
	heal()
	await tp(Vector3(0, 0, 10))
	boss.set("_atk_cd", 0.0)
	boss.set("_root_cd", 99.0)
	boss.set("_leap_cd", 0.0)
	boss.set("_far_t", 3.0)
	var leapt := await wait_state(S.LEAP, 2.0)
	var ring_ok: bool = leapt and boss.get("_leap_ring") != null
	await secs(1.6)
	var bd: float = (boss as Node3D).global_position.distance_to(p.global_position)
	check("leap_slam", ring_ok and hp() == 85 and bd < 5.0, "leapt=%s ring=%s hp=%d dist=%.1f" % [leapt, ring_ok, hp(), bd])
	boss.set("_root_cd", 2.0)
	# --- Mốc 70%: sát thương lớn bị chặn đúng mốc → gầm → vỏ + 3 hoa
	heal()
	await wait_state(S.CHASE, 4.0)
	# boss bị kéo sát cổng nam, Foxy kẹt giữa boss và cổng đang đóng → vào mốc: boss nhảy lùi về giữa, vỏ đẩy Foxy ra
	(boss as Node3D).global_position = Vector3(0, 0, 10.5)
	await tp(Vector3(0, 0, 14.0))
	boss.call("take_hit", 500.0, Vector3.FORWARD)
	var capped := is_equal_approx(float(boss.get("hp")), 630.0)
	check("threshold_70_capped", capped and int(boss.get("state")) == S.ROAR, "hp=%.1f state=%d" % [boss.get("hp"), boss.get("state")])
	await secs(1.4)
	var home_d: float = (boss as Node3D).global_position.distance_to(Vector3(0, 0, -3))
	var free_d := Vector2(p.global_position.x, p.global_position.z + 3.0).length()
	# Foxy đi thẳng vào vỏ: không lọt vào trong bán kính vỏ
	await tp(Vector3(1.5, 0, 3.5))
	Input.action_press("up")
	await secs(1.5)
	Input.action_release("up")
	var fd := Vector2(p.global_position.x - (boss as Node3D).global_position.x, p.global_position.z - (boss as Node3D).global_position.z).length()
	check("shield_hop_home_push_out", home_d < 0.6 and fd >= 4.9 and fd < 5.8 and free_d > 5.0, "home_d=%.2f foxy_d=%.2f free_d=%.2f" % [home_d, fd, free_d])
	boss.call("take_hit", 50.0, Vector3.FORWARD)
	check("shield_invulnerable", is_equal_approx(float(boss.get("hp")), 630.0))
	var fl: Array = boss.call("flowers")
	check("three_flowers", fl.size() == 3)
	# hoa mới mọc khép nụ: chém không đứt trước loạt hạt đầu
	var sealed_ok := true
	for f in fl:
		for i in 10:
			f.call("on_tail_hit", Vector3.ZERO, false)
		sealed_ok = sealed_ok and not bool(f.get("dead")) and int(f.get("_hp")) == int(f.get("hits"))
	check("flowers_sealed_before_volley", sealed_ok)
	# hạt rơi: đứng yên ở mép tây → có vòng nhắm đúng chỗ, trúng 10
	await tp(Vector3(-6, 0, 3))
	heal()
	var got := await wait_state(S.SHIELD, 4.0)
	var strikes := 0
	for i in 200:
		await physics_frame
		strikes = 0
		for c in boss.get("_fx").get_children():
			if c is ElderrootBoss.SeedStrike:
				strikes += 1
		if strikes > 0:
			break
	check("seed_volley_70", got and strikes == 3, "strikes=%d" % strikes)
	await secs(1.5)
	check("seed_hits_player", hp() == 90, "hp=%d" % hp())
	# nhảy lên lúc hạt chưa chạm đất: hạt đập vào người trên không vẫn trúng
	var air_hit := false
	var strike: Node3D = null
	for i in 240:
		await physics_frame
		for c in boss.get("_fx").get_children():
			if c is ElderrootBoss.SeedStrike and float(c.get("_t")) < 0.3:
				strike = c
		if strike:
			break
	if strike:
		await frames(2)
		heal()
		var hs0 := hp()
		for i in 120:
			if not is_instance_valid(strike) or hp() < hs0:
				break
			p.global_position = strike.global_position + Vector3(0.4, 2.4, 0.3)   # đang ở đỉnh cú nhảy
			p.velocity = Vector3.ZERO
			await physics_frame
		air_hit = hp() < hs0 and p.global_position.y - strike.global_position.y > 2.0
	check("seed_hits_jumping_player", air_hit, "hp=%d" % hp())
	heal()
	# --- Chém đứt 3 hoa (3 nhát mỗi hoa) → quỵ, nhận ×1,5
	for f in fl:
		for i in 6:
			f.call("on_tail_hit", Vector3.ZERO, false)
	await frames(5)
	check("stun_after_flowers", int(boss.get("state")) == S.STUN)
	var hs: float = boss.get("hp")
	boss.call("take_hit", 10.0, Vector3.FORWARD)
	check("stun_x1_5", is_equal_approx(hs - float(boss.get("hp")), 15.0), "dmg=%.1f" % (hs - float(boss.get("hp"))))
	await wait_state(S.CHASE, 8.0)
	# --- Mốc 30% → vào trạng thái đặc biệt lần 2, rồi chết giữa trận → giữ mốc
	boss.call("take_hit", 900.0, Vector3.FORWARD)
	check("threshold_30_capped", is_equal_approx(float(boss.get("hp")), 270.0) and int(boss.get("shield_index")) == 1, "hp=%.1f" % boss.get("hp"))
	await wait_state(S.SHIELD, 4.0)
	lvl.call("_on_player_fell", p)
	await secs(1.6)
	check("respawn_pause", int(boss.get("state")) == S.DORMANT and bool(gate.get("is_open")) and is_equal_approx(float(boss.get("hp")), 270.0),
		"state=%d gate=%s hp=%.0f" % [boss.get("state"), gate.get("is_open"), boss.get("hp")])
	await tp(Vector3(0, 0, 7))
	await secs(0.5)
	var back: bool = int(boss.get("state")) in [S.ROAR, S.SHIELD] and int(boss.get("shield_index")) == 1 and not gate.get("is_open")
	check("reenter_resumes_shield", back, "state=%d idx=%d" % [boss.get("state"), boss.get("shield_index")])
	await wait_state(S.SHIELD, 4.0)
	# mốc 30%: 6 hạt / lần, hoa khép nụ sau khi bắn, mầm gai chỗ hạt rơi
	await tp(Vector3(-11, 0, 3))
	heal()
	var n6 := 0
	for i in 200:
		await physics_frame
		n6 = 0
		for c in boss.get("_fx").get_children():
			if c is ElderrootBoss.SeedStrike:
				n6 += 1
		if n6 > 0:
			break
	await frames(30)
	var fl2: Array = boss.call("flowers")
	var any_closed := false
	for f in fl2:
		if bool(f.get("closed")):
			any_closed = true
	check("seed_volley_30", n6 == 5, "strikes=%d" % n6)
	check("flower_closes", any_closed)
	if any_closed:
		var f0: Node = null
		for f in fl2:
			if bool(f.get("closed")):
				f0 = f
		var hp_before: int = f0.get("_hp")
		f0.call("on_tail_hit", Vector3.ZERO, false)
		check("closed_flower_immune", int(f0.get("_hp")) == hp_before)
	await secs(1.2)
	var sprouts := 0
	for c in boss.get("_fx").get_children():
		if c is ElderrootBoss.ThornSprout:
			sprouts += 1
	check("thorn_sprouts", sprouts > 0, "sprouts=%d" % sprouts)
	# chém hoa (4 nhát, chờ hoa mở)
	for k in 30:
		var alive := 0
		for f in fl2:
			if is_instance_valid(f) and not bool(f.get("dead")):
				alive += 1
				if not bool(f.get("closed")):
					f.call("on_tail_hit", Vector3.ZERO, false)
		if alive == 0:
			break
		await frames(10)
	await frames(5)
	check("stun_30", int(boss.get("state")) == S.STUN)
	# --- Hạ boss → cổng mở, lõi + đích bật
	boss.call("take_hit", 400.0, Vector3.FORWARD)
	check("boss_dead", bool(boss.call("is_dead")))
	await secs(3.2)
	var goal := lvl.get_node("Gameplay/Goal_LifeCore")
	check("gates_open_no_goal_yet", bool(arena.get("done")) and bool(gate.get("is_open")) and not bool(goal.get("monitoring")))
	# boss gục xong chìm xuống đất, biến mất, hết va chạm (không chắn lối)
	var bl := boss as CharacterBody3D
	var dl: float = boss.call("_clip_len", "Death")
	await secs(maxf(dl + 0.6 + 1.6 + 0.4 - 3.2, 0.5))
	check("boss_vanishes", bl.collision_layer == 0 and not (boss.get("_rig") as Node3D).visible, "layer=%d death_clip=%.1f" % [bl.collision_layer, dl])
	# Quạt rơi lại trên bệ rễ chỗ boss chìm → nhặt: đổi sang Quạt, lưu cờ, rồi mới hiện Lõi Sự sống + đích
	var sm := get_root().get_node_or_null("SaveManager")
	var had: Variant = sm.call("get_value", "progress", "weapon_fan", null) if sm else null
	if sm:
		sm.call("set_value", "progress", "weapon_fan", null)
	await secs(0.5)
	var wp := lvl.get_node_or_null("Gameplay/WeaponReward") as Node3D
	var shown := wp != null
	if wp:
		p.global_position = wp.global_position + Vector3(0, 0.4, 0)
		p.velocity = Vector3.ZERO
	await secs(2.2)
	var saved: bool = WeaponPickup.has_weapon("weapon_fan")
	check("fan_reward", shown and saved and p.get("current_weapon") == &"Fan", "shown=%s saved=%s weapon=%s" % [shown, saved, p.get("current_weapon")])
	await secs(0.5)
	check("victory", bool(goal.get("monitoring")) and lvl.get_node_or_null("Gameplay/LifeCore") != null)
	if sm:
		sm.call("set_value", "progress", "weapon_fan", had)
