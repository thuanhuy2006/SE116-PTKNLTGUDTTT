extends SceneTree
# Kiểm tra tự động quái Sa mạc trên map 2 (levels/desert/desert_region.tscn → DesertEnemies).
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/desert_enemies_autotest.gd -- all
# Test: load scarab vulture scorpion lizard golem boar night_wraith viper adder cobra telegraph
# In "RESULT <tên> PASS/FAIL"; cuối cùng "DONE fails=<n>".

var lvl: Node3D
var p: CharacterBody3D
var dn
var root_enemies: Node3D

const ALL := ["load", "scarab", "vulture", "scorpion", "lizard", "golem", "boar", "night_wraith", "viper", "adder", "cobra", "telegraph", "stats"]


func _initialize() -> void:
	var which := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "all"
	lvl = load("res://levels/desert/desert_region.tscn").instantiate()
	get_root().add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	dn = get_root().get_node("DayNight")
	root_enemies = lvl.get_node("DesertEnemies")
	await frames(10)
	p.call("switch_weapon", &"Sword")   # vũ khí lưu trong save (test khác để Búa / Súng) đổi số sát thương
	var names: Array = ALL if which == "all" else which.split(",")
	var fails := 0
	for n in names:
		dn.set_night(false)
		var ok: bool = await call("t_" + n)
		print("RESULT ", n, " ", "PASS" if ok else "FAIL", " hp=", p.get_node("Health").hp)
		if not ok:
			fails += 1
	print("DONE fails=", fails)
	quit()


# ---------- hỗ trợ ----------
func frames(n: int) -> void:
	for i in n:
		await physics_frame

func secs(s: float) -> void:
	await frames(int(s * 60))

func enemies() -> Array:
	return root_enemies.find_children("*", "CharacterBody3D", true, false).filter(func(e): return e is ForestEnemy)

func first(cls: String) -> ForestEnemy:
	for e in enemies():
		if (e as ForestEnemy).get_script().get_global_name() == cls and not e.is_dead():
			return e
	return null

## Đưa Foxy tới cách quái `dist` m về phía nam, hồi máu
func near(e: Node3D, dist: float) -> void:
	var t := e.global_position + Vector3(0, 0.3, dist)
	var q := PhysicsRayQueryParameters3D.create(t + Vector3.UP * 3, t + Vector3.DOWN * 6, 1)
	q.exclude = [p.get_rid()]
	var hit := lvl.get_world_3d().direct_space_state.intersect_ray(q)
	p.global_position = (hit.position + Vector3.UP * 0.1) if hit else t
	p.velocity = Vector3.ZERO
	p.get_node("Health").heal_full()
	await frames(5)

## Chờ tới khi quái báo đòn / đánh hoặc Foxy mất máu
func await_attack(e: ForestEnemy, limit: float) -> bool:
	var hp0: int = p.get_node("Health").hp
	var t := 0.0
	var saw := false
	while t < limit:
		await frames(6)
		t += 0.1
		if not is_instance_valid(e):
			return false
		if e.state == ForestEnemy.State.WINDUP or e.state == ForestEnemy.State.ATTACK:
			saw = true
		if p.get_node("Health").hp < hp0:
			print("   Foxy mất máu ", hp0, " → ", p.get_node("Health").hp)
			return true
	return saw

## Chém liên tục (từ phía sau lưng quái) tới khi quái bị hạ, rồi chờ biến mất
func kill(e: ForestEnemy, max_hits := 60) -> bool:
	var n := 0
	while is_instance_valid(e) and not e.is_dead() and n < max_hits:
		e.take_hit(10.0, e.forward())
		n += 1
		await frames(8)
	if not is_instance_valid(e) or not e.is_dead():
		print("   chưa hạ được sau ", n, " nhát")
		return false
	print("   hạ sau ", n, " nhát")
	for i in 40:
		await frames(6)
		if not is_instance_valid(e):
			return true
	print("   quái không biến mất")
	return false


# ---------- test ----------
func t_load() -> bool:
	var all := enemies()
	var no_model := all.filter(func(e): return e.model == null)
	var night := all.filter(func(e): return not e.active)
	print("   tổng ", all.size(), " quái, thiếu model ", no_model.size(), ", chờ đêm ", night.size())
	for e in no_model:
		print("   thiếu model: ", e.get_path())
	# Đánh thức từng con một lúc để kiểm tra không rơi xuyên đất
	var fallen := 0
	for e in all:
		if not e.active:
			continue
		e.sleep_distance = 0.0
	await secs(2.0)
	for e in all:
		if e.active and e.global_position.y < e.home.y - 1.5:
			fallen += 1
			print("   rơi: ", e.get_path(), " ", e.global_position)
	for e in all:
		e.sleep_distance = 40.0
	return all.size() >= 50 and no_model.is_empty() and night.size() == 1 and fallen == 0


func _fight(cls: String, dist: float, limit := 6.0, max_hits := 60) -> bool:
	var e := first(cls)
	if e == null:
		print("   không có ", cls)
		return false
	await near(e, dist)
	var attacked := await await_attack(e, limit)
	print("   ", cls, " tấn công: ", attacked, " state=", e.state if is_instance_valid(e) else -1)
	var dead := await kill(e, max_hits)
	return attacked and dead


func t_scarab() -> bool:
	# Một con thấy Foxy thì cả đàn kéo tới
	var e := first("DesertScarab")
	await near(e, 4.0)
	await secs(1.0)
	var chasing := 0
	for s in e.get_parent().get_children():
		if s is DesertScarab and s.state != ForestEnemy.State.IDLE and s.state != ForestEnemy.State.PATROL:
			chasing += 1
	print("   đàn đang đuổi: ", chasing)
	return chasing >= 2 and await _fight("DesertScarab", 3.0)


func t_vulture() -> bool:
	return await _fight("DesertVulture", 3.0, 8.0)


func t_scorpion() -> bool:
	var e := first("DesertScorpion")
	await near(e, 9.0)
	await secs(0.5)
	var hidden: bool = e._hurt_area.collision_layer == 0
	await near(e, 3.0)
	await secs(1.2)
	var up: bool = e._hurt_area.collision_layer != 0 and not e._burrowed
	# Đánh từ phía trước bị càng chặn (30%)
	var hp0: float = e.hp
	e._clang_cd = 99.0
	e.take_hit(10.0, -e.forward())
	var front_dmg: float = hp0 - e.hp
	print("   ẩn=", hidden, " trồi=", up, " ST phía trước=", front_dmg)
	return hidden and up and front_dmg < 5.0 and await _fight("DesertScorpion", 2.5)


func t_lizard() -> bool:
	var e := first("DesertSandLizard")
	await near(e, 7.0)
	var shot := false
	for i in 60:
		await frames(6)
		if lvl.find_child("SandOrb", true, false):
			shot = true
			break
	print("   phun cầu cát: ", shot)
	return shot and await _fight("DesertSandLizard", 6.0)


func t_golem() -> bool:
	var e := first("DesertSandstoneGolem")
	# đứng trước mặt golem
	p.global_position = e.global_position + e.forward() * 3.0 + Vector3.UP * 0.3
	var hp0: float = e.hp
	e.take_hit(10.0, e.forward())
	var armored: float = hp0 - e.hp
	print("   ST khi còn giáp: ", armored)
	return armored < 5.0 and await _fight("DesertSandstoneGolem", 2.5, 8.0, 80)


func t_boar() -> bool:
	return await _fight("InfectedBoar", 7.0, 8.0)


func t_night_wraith() -> bool:
	var e := first("DesertSandstormWraith")
	var hidden_day: bool = not e.active
	dn.set_night(true)
	await secs(1.5)
	var shown: bool = e.active
	await near(e, 4.0)
	var attacked := await await_attack(e, 6.0)
	e.disperse_storm()
	# máu theo cân bằng 12/2026 (×2,2) – đánh tới khi gọi hồn bão (dưới mốc máu), tối đa 40 nhát
	for i in 40:
		e.take_hit(10.0, e.forward())
		await frames(6)
		if lvl.find_children("*", "CharacterBody3D", true, false).any(func(w): return w is DesertStormWisp):
			break
	await secs(1.5)
	var wisps := 0
	for w in lvl.find_children("*", "CharacterBody3D", true, false):
		if w is DesertStormWisp:
			wisps += 1
	print("   ban ngày ẩn=", hidden_day, " ban đêm hiện=", shown, " tấn công=", attacked, " hồn bão=", wisps)
	dn.set_night(false)
	return hidden_day and shown and attacked and wisps >= 3


func t_viper() -> bool:
	# Mổ lao: Foxy đứng yên trong tầm thì trúng; sau cú mổ nhận x1,5 sát thương
	var e := first("DesertSandViper")
	# ngụy trang (12/2026): chỉ lộ + mổ phủ đầu khi Foxy vào `ambush_radius` 3 m
	await near(e, 2.5)
	var attacked := await await_attack(e, 6.0)
	var exposed := false
	for i in 40:
		await frames(3)
		if is_instance_valid(e) and e.state == ForestEnemy.State.ATTACK and e.damage_multiplier(Vector3.FORWARD) > 1.0:
			exposed = true
			break
	print("   mổ trúng / gồng: ", attacked, " nằm sõng: ", exposed)
	return attacked and exposed and await kill(e)


func t_adder() -> bool:
	var e := first("DesertAshAdder")
	await near(e, 6.0)
	var puddle := false
	var hp0: int = p.get_node("Health").hp
	for i in 80:
		await frames(6)
		if lvl.find_child("PoisonPuddle", true, false):
			puddle = true
			break
	await secs(1.0)
	var hurt: bool = p.get_node("Health").hp < hp0
	print("   vũng độc: ", puddle, " Foxy mất máu: ", hurt)
	return puddle and hurt and await kill(e)


func t_cobra() -> bool:
	var e := first("DesertDuneCobra")
	await near(e, 6.0)
	var spit := false
	var burrowed := false
	var erupted := false
	var hp0: int = p.get_node("Health").hp
	for i in 300:
		await frames(3)
		if not is_instance_valid(e):
			break
		if lvl.find_child("VenomGlob", true, false) or lvl.find_child("PoisonPuddle", true, false):
			spit = true
		if e._burrowing:
			burrowed = true
		elif burrowed and e._hurt_area.collision_layer != 0:
			erupted = true
		if spit and erupted:
			break
	var hurt: bool = p.get_node("Health").hp < hp0
	# Dưới 50% máu LỘT DA (12/2026 – thay cho gọi rắn): để lại 1 bộ da CobraSkin
	for i in 40:
		if e.is_dead() or e._burrowing or e.hp < e.max_hp * 0.5:
			break
		e.take_hit(10.0, e.forward())
		await frames(4)
	await secs(1.0)
	var skins := lvl.find_children("CobraSkin*", "CharacterBody3D", true, false).size()
	print("   phun: ", spit, " độn thổ: ", burrowed, " trồi lên: ", erupted, " Foxy mất máu: ", hurt, " da lột: ", skins)
	return spit and burrowed and erupted and hurt and skins == 1 and await kill(e, 80)


## Báo đòn: dấu "!" hiện trong WINDUP (sáng hẳn lúc sắp ra đòn), ẩn sau khi ra đòn; hết hồi chiêu phải chờ
## `attack_cooldown` mới báo đòn tiếp. Kiểm tra một quái cận chiến (Bọ hung) và một quái tầm xa (Thằn lằn).
func t_telegraph() -> bool:
	var ok := true
	for pair in [["DesertScarab", 2.5], ["DesertSandLizard", 6.0]]:
		var e := first(pair[0])
		if e == null:
			print("   không có ", pair[0])
			return false
		await near(e, pair[1])
		var saw_sign := false
		var bright := false
		var attacked := false
		var hidden_after := true
		var leak := false
		var cd_seen := false
		var rec_end := -1.0
		var gap := -1.0
		var prev: int = e.state
		var t := 0.0
		for f in 60 * 12:
			await physics_frame
			t += 1.0 / 60.0
			if f % 30 == 0:
				p.get_node("Health").heal_full()
			if not is_instance_valid(e):
				break
			var st: int = e.state
			var vis: bool = e.is_alert_visible()
			if st == ForestEnemy.State.WINDUP:
				saw_sign = saw_sign or vis
				if vis and e._alert_sign.modulate == ForestEnemy.ALERT_BRIGHT_COLOR:
					bright = true
				if rec_end >= 0.0 and prev != ForestEnemy.State.WINDUP:
					gap = t - rec_end
					break
			elif vis:
				leak = true
			if st == ForestEnemy.State.ATTACK and prev == ForestEnemy.State.WINDUP:
				attacked = true
			if attacked and (st == ForestEnemy.State.ATTACK or st == ForestEnemy.State.RECOVER) and vis:
				hidden_after = false
			if prev == ForestEnemy.State.RECOVER and st != ForestEnemy.State.RECOVER and rec_end < 0.0:
				rec_end = t
				cd_seen = e.attack_on_cooldown()
			prev = st
		var cd: float = e.attack_cooldown if is_instance_valid(e) else 0.0
		var good := saw_sign and bright and attacked and hidden_after and not leak and cd_seen and (gap < 0.0 or gap >= cd - 0.05)
		print("   ", pair[0], " dấu!=", saw_sign, " sáng=", bright, " ra đòn=", attacked, " ẩn sau đòn=", hidden_after,
			" lộ ngoài WINDUP=", leak, " hồi đòn=", cd_seen, " khoảng nghỉ=", snappedf(gap, 0.01), " (cd ", cd, ")",
			" windup=", snappedf(e.windup_time, 0.01) if is_instance_valid(e) else -1.0)
		ok = ok and good
	return ok


## File thông số từng loại (data/enemies/<script>.tres) điều khiển máu / sát thương / tốc độ đánh
func t_stats() -> bool:
	var e := first("DesertScarab")
	var st: EnemyStats = load("res://data/enemies/desert/desert_scarab.tres")
	var same := is_equal_approx(e.windup_time, st.real_windup()) and is_equal_approx(e.recover_time, st.real_recover()) 			and is_equal_approx(e.max_hp, st.max_hp)
	# Con mới với attack_speed 0,5 → báo đòn / hồi đòn / chờ gấp đôi
	var slow := st.duplicate() as EnemyStats
	slow.attack_speed = 0.5
	var n: ForestEnemy = load("res://entities/enemies/desert/desert_scarab.gd").new()
	n.stats = slow
	root_enemies.add_child(n)
	await frames(2)
	var doubled := is_equal_approx(n.windup_time, st.windup_time * 2.0) and is_equal_approx(n.attack_cooldown, st.attack_cooldown * 2.0)
	# Tắt use_type_stats → giữ số của script / scene
	var raw: ForestEnemy = load("res://entities/enemies/desert/desert_scarab.gd").new()
	raw.use_type_stats = false
	raw.windup_time = 0.3
	root_enemies.add_child(raw)
	await frames(2)
	var kept := raw.stats == null and raw.windup_time >= 0.6 - 0.001
	print("   theo file=", same, " windup ", e.windup_time, " | attack_speed 0,5 → ", n.windup_time, " cd ", n.attack_cooldown, " | tắt file → ", raw.windup_time)
	n.queue_free()
	raw.queue_free()
	return same and doubled and kept
