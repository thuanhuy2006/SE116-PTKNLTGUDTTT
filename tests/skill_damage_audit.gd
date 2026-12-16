extends SceneTree
## ĐO sát thương thực tế từng đòn / chiêu của 4 vũ khí (không phải test pass / fail – in bảng số để cân bằng).
## Bia: 3 Thỏ rừng (ForestEnemy) đứng yên, máu rất lớn, tắt phản ứng vũ khí / đẩy lùi (không có thưởng cơ chế) –
## 1 bia chính trước mặt + 2 bia cạnh (đo chiêu diện rộng). Sân: màn boss Rừng (bỏ boss).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/skill_damage_audit.gd

var scene: Node3D
var gp: Node3D
var foxy: Foxy3D
var mobs: Array = []
var _acc: Array = []       # sát thương cộng dồn từng bia (theo dõi mỗi khung – bia hồi máu / về chỗ cũ không làm mất số)
var _last: Array = []


func _initialize() -> void:
	scene = (load("res://levels/forest/forest_boss.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	gp = scene.get_node("Gameplay")
	gp.get_node("Elderroot").queue_free()
	gp.get_node("BossArena").queue_free()
	foxy = scene.get_node("Player")
	foxy.set("camera_focus_enabled", false)
	foxy.passive_regen_interval = 0.0
	foxy.ultimate_requires_charge = false
	physics_frame.connect(_track)
	_run.call_deferred()


func _track() -> void:
	for i in mobs.size():
		if i >= _last.size() or not is_instance_valid(mobs[i]):
			continue
		var h := float(mobs[i].hp)
		if h < _last[i]:
			_acc[i] += _last[i] - h
		_last[i] = h


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func state() -> String:
	return String(foxy.fsm.current_state.name).to_lower() if foxy.fsm and foxy.fsm.current_state else ""


func release_all() -> void:
	for a in ["left", "right", "up", "down", "jump", "attack", "ultimate", "skill_e", "dash"]:
		if InputMap.has_action(a):
			Input.action_release(a)


func setup(weapon: StringName) -> void:
	release_all()
	for m in mobs:
		if is_instance_valid(m):
			m.queue_free()
	mobs.clear()
	await frames(3)
	foxy.switch_weapon(weapon)
	if foxy.is_gun_enhanced:
		foxy.set_gun_enhanced(false)
	foxy.global_position = Vector3(0, 0.3, 8)
	foxy.velocity = Vector3.ZERO
	foxy.face_direction(Vector3.BACK, true)
	foxy.get_node("Health").set("immune", true)
	await frames(8)
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(4)
	var dir := Vector3.BACK
	if weapon == Foxy3D.WEAPON_GUN:
		var a: Vector3 = foxy.get_mouse_aim_direction()
		if a.length_squared() > 0.01:
			dir = a.normalized()
		foxy.face_direction(dir, true)
	var dist := 5.0 if weapon == Foxy3D.WEAPON_GUN else 1.6
	var side := dir.cross(Vector3.UP)
	for off in [0.0, -1.4, 1.4]:
		var mob: ForestEnemy = load("res://entities/enemies/forest/rabbit.gd").new()
		mob.patrol_radius = 0.0
		mob.weapon_reactions = false
		mob.knockback_immune = true
		mob.interruptible = false
		mob.position = foxy.global_position + dir * (dist + (0.0 if off == 0.0 else 0.6)) + side * off
		gp.add_child(mob)
		mob.detect_radius = 0.1
		mob.max_hp = 100000.0
		mob.hp = 100000.0
		mob.leash_radius = 999.0
		mobs.append(mob)
	_acc = [0.0, 0.0, 0.0]
	_last = [100000.0, 100000.0, 100000.0]
	foxy.gun_ammo = foxy.gun_max_ammo
	foxy.set_passive(foxy.max_passive)
	await frames(4)


func dealt() -> Array:
	_track()
	return [_acc[0], _acc[0] + _acc[1] + _acc[2]]


func report(weapon: String, what: String, secs: float, cost: String) -> void:
	var d := dealt()
	print("AUDIT | %-7s | %-26s | 1 bia %7.1f | 3 bia %7.1f | %5.2f s | %6.1f ST/s (1 bia) | %s" % [weapon, what, d[0], d[1], secs, d[0] / maxf(secs, 0.01), cost])


func wait_idle(max_s: float) -> float:
	var t := 0.0
	await frames(3)
	while state() not in ["idle", "move"] and t < max_s:
		await physics_frame
		t += 1.0 / 60.0
	return t


func _run() -> void:
	await frames(20)
	for w in [Foxy3D.WEAPON_SWORD, Foxy3D.WEAPON_FAN, Foxy3D.WEAPON_GUN, Foxy3D.WEAPON_HAMMER]:
		var wn := String(w)
		# 1. đánh thường liên tục 4 s
		await setup(w)
		var t0 := 4.0
		for i in int(t0 * 60.0):
			if i % 8 == 0:
				Input.action_press("attack")
			elif i % 8 == 3:
				Input.action_release("attack")
			if w == Foxy3D.WEAPON_GUN and foxy.gun_ammo <= 0 and not foxy.is_reloading_gun:
				pass
			await physics_frame
		release_all()
		report(wn, "đánh thường 4 s", t0, "–")
		# 2. Skill E
		await setup(w)
		if w == Foxy3D.WEAPON_GUN:
			foxy.set_gun_enhanced(true)
			for i in 240:
				if i % 8 == 0:
					Input.action_press("attack")
				elif i % 8 == 3:
					Input.action_release("attack")
				await physics_frame
			release_all()
			report(wn, "đạn cường hóa 4 s (E bật)", 4.0, "bật / tắt")
		else:
			var p0 := foxy.get_passive()
			Input.action_press("skill_e")
			await frames(3)
			Input.action_release("skill_e")
			var te := await wait_idle(8.0)
			await frames(90)
			report(wn, "E", te, "nội tại %d" % (p0 - foxy.get_passive()))
		# 3. Hold (giữ chuột trái) – 3 mức giữ
		for hold_s in [0.8, 1.6, 2.6]:
			await setup(w)
			var p1 := foxy.get_passive()
			Input.action_press("attack")
			await frames(int(hold_s * 60.0))
			Input.action_release("attack")
			var th := await wait_idle(6.0)
			await frames(60)
			report(wn, "Hold giữ %.1f s" % hold_s, hold_s + th, "nội tại %d" % (p1 - foxy.get_passive()))
		# 4. Chém lướt (lướt rồi bấm đánh)
		await setup(w)
		Input.action_press("dash")
		await frames(3)
		Input.action_release("dash")
		await frames(4)
		Input.action_press("attack")
		await frames(3)
		Input.action_release("attack")
		var td := await wait_idle(3.0)
		await frames(40)
		report(wn, "chém lướt", td + 0.12, "thể lực")
		# 5. Chiêu cuối R – đo tới khi mọi hiệu ứng (Rồng Gió, phân thân…) xong: chờ thêm 12 s sau khi trả quyền điều khiển
		await setup(w)
		for m in mobs:
			m.knockback_immune = false   # Rồng Gió chỉ cuốn quái bị đẩy được (như quái thường trong game)
		foxy.set_ultimate_charge(foxy.ultimate_charge_max)
		Input.action_press("ultimate")
		await frames(3)
		Input.action_release("ultimate")
		var tu := await wait_idle(25.0)
		if w == Foxy3D.WEAPON_HAMMER:
			# Thần Lôi: đánh thường liên tục trong lúc ×2 sát thương
			var tt := 0.0
			var i := 0
			while foxy.is_thunder_awakened() and tt < 12.0:
				if i % 8 == 0:
					Input.action_press("attack")
				elif i % 8 == 3:
					Input.action_release("attack")
				i += 1
				tt += 1.0 / 60.0
				await physics_frame
			release_all()
			await frames(30)
			report(wn, "R Thần Lôi + đánh thường", tu + tt, "Nộ 100")
		else:
			await frames(60 * 12)
			report(wn, "R (chiêu cuối, tới hết)", tu, "Nộ 100")
	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	quit(0)
