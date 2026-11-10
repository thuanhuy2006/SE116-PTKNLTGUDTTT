extends SceneTree
# Kiểm tra tự động quái Sa mạc trên map 2 (levels/desert/desert_region.tscn → DesertEnemies).
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/desert_enemies_autotest.gd -- all
# Test: load scarab vulture scorpion lizard golem boar night_wraith viper adder cobra
# In "RESULT <tên> PASS/FAIL"; cuối cùng "DONE fails=<n>".

var lvl: Node3D
var p: CharacterBody3D
var dn
var root_enemies: Node3D

const ALL := ["load", "scarab", "vulture", "scorpion", "lizard", "golem", "boar", "night_wraith", "viper", "adder", "cobra"]


func _initialize() -> void:
	var which := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "all"
	lvl = load("res://levels/desert/desert_region.tscn").instantiate()
	get_root().add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	dn = get_root().get_node("DayNight")
	root_enemies = lvl.get_node("DesertEnemies")
	await frames(10)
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
		e.take_hit(1.0, e.forward())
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
	e.take_hit(1.0, -e.forward())
	var front_dmg: float = hp0 - e.hp
	print("   ẩn=", hidden, " trồi=", up, " ST phía trước=", front_dmg)
	return hidden and up and front_dmg < 0.5 and await _fight("DesertScorpion", 2.5)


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
	var hp0: float = e.hp
	e.take_hit(1.0, e.forward())
	var armored: float = hp0 - e.hp
	print("   ST khi còn giáp: ", armored)
	return armored < 0.5 and await _fight("DesertSandstoneGolem", 2.5, 8.0, 80)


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
	for i in 10:
		e.take_hit(1.0, e.forward())
		await frames(6)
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
	await near(e, 3.5)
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
	# Dưới 50% máu gọi rắn
	for i in 16:
		if e.is_dead() or e._burrowing:
			break
		e.take_hit(1.0, e.forward())
		await frames(4)
	await secs(1.0)
	var vipers := 0
	for v in lvl.find_children("SummonViper*", "CharacterBody3D", true, false):
		vipers += 1
	print("   phun: ", spit, " độn thổ: ", burrowed, " trồi lên: ", erupted, " Foxy mất máu: ", hurt, " rắn gọi: ", vipers)
	return spit and burrowed and erupted and hurt and vipers == 2 and await kill(e, 80)
