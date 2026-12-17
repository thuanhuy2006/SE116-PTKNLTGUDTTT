extends SceneTree

## Kiểm tra tự động Foxy3D (FSM, animation, di chuyển, va chạm, gắn kiếm, combo chém, trúng đòn).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/foxy_3d_autotest.gd

var scene: Node3D
var foxy: Foxy3D
var ap: AnimationPlayer
var failures: Array[String] = []
var passes: int = 0


func _initialize() -> void:
	scene = (load("res://tests/foxy_3d_test.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	foxy = scene.get_node("Foxy3D")
	foxy.passive_regen_interval = 0.0   # các check nội tại đo chính xác số tầng – tắt tự hồi
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", label)
	else:
		failures.append(label)
		print("  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func state() -> String:
	return String(foxy.fsm.current_state.name).to_lower() if foxy.fsm and foxy.fsm.current_state else ""


func tap(action: String) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(1)


func release_all() -> void:
	for a in ["left", "right", "up", "down", "jump", "attack", "ultimate", "echo"]:
		if InputMap.has_action(a):
			Input.action_release(a)


func reset_at(pos: Vector3, facing: Vector3) -> void:
	release_all()
	foxy.global_position = pos + Vector3(0, 0.05, 0)
	foxy.velocity = Vector3(0, -1.0, 0)
	foxy.face_direction(facing, true)
	await frames(10)
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(5)


func _run() -> void:
	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	await frames(30)
	ap = foxy.animator.anim_player

	print("[1] Khởi tạo / Idle")
	check(ap != null, "Animator tìm thấy AnimationPlayer của model")
	check(state() == "idle", "state ban đầu = idle (thực tế: %s)" % state())
	check(foxy.is_on_floor(), "đứng trên mặt đất")
	check(ap.current_animation == "Idle", "đang phát clip Idle (thực tế: %s)" % ap.current_animation)
	check(ap.get_animation("Idle").loop_mode == Animation.LOOP_LINEAR, "Idle lặp")
	check(ap.get_animation("Run").loop_mode == Animation.LOOP_LINEAR, "Run lặp")
	check(absf(foxy.global_position.y) < 0.05, "chân chạm đất y≈0 (y=%.3f)" % foxy.global_position.y)

	print("[2] Kiếm gắn vào xương WeaponHolder")
	var sk := foxy.get_node("VisualRoot/Model/Armature/Skeleton3D") as Skeleton3D
	var holder := foxy.weapon_holder
	var sword := holder.get_weapon()
	var bone_idx := sk.find_bone("WeaponHolder")
	check(bone_idx != -1, "Skeleton3D có xương WeaponHolder (idx=%d)" % bone_idx)
	check(sword != null and sword.name == "Sword", "WeaponHolder đang cầm Sword")
	var wh_bone := sk.global_transform * sk.get_bone_global_pose(bone_idx)
	var dist := wh_bone.origin.distance_to(holder.global_position)
	check(dist < 0.01, "WeaponHolder trùng gốc xương WeaponHolder (lệch %.4f m)" % dist)
	var before := holder.global_position
	ap.play("Attack_sword1")
	ap.seek(ap.get_animation("Attack_sword1").length * 0.84, true)
	await frames(1)
	var moved := holder.global_position.distance_to(before)
	check(moved > 0.3, "kiếm đi theo xương WeaponHolder khi phát Attack_sword1 (dịch %.2f m)" % moved)
	foxy.animator.current = &""
	await reset_at(Vector3.ZERO, Vector3.BACK)

	print("[3] Move theo camera")
	check(is_equal_approx(foxy.base_movement_speed, 9.0), "base_movement_speed = 9.0 (thực tế: %.2f)" % foxy.base_movement_speed)
	Input.action_press("right")
	await frames(40)
	check(state() == "move", "giữ right → move (thực tế: %s)" % state())
	check(ap.current_animation == "Run", "phát Run")
	check(is_equal_approx(ap.get_playing_speed(), 4.32), "Run bình thường phát với speed = 4.32 (5.4 * 0.8, thực tế: %.2f)" % ap.get_playing_speed())
	check(foxy.velocity.x > 6.5 and foxy.velocity.x < 8.0, "vận tốc đi thường +X ≈ 7.2 m/s (0.8x, thực tế: %.2f)" % foxy.velocity.x)
	check(foxy.forward().x > 0.95, "quay mặt về +X (forward=%s)" % foxy.forward())
	var x_before := foxy.global_position.x
	Input.action_release("right")
	await frames(3)
	check(foxy.horizontal_speed() < foxy.base_movement_speed and foxy.horizontal_speed() > 0.0, "thả phím: giảm tốc dần (%.2f)" % foxy.horizontal_speed())
	await frames(20)
	check(state() == "idle", "thả phím → idle (thực tế: %s)" % state())
	check(foxy.horizontal_speed() < 0.01, "dừng hẳn")
	check(foxy.global_position.x >= x_before, "không giật lùi")
	await reset_at(Vector3(-1.5, 0, 0), Vector3.BACK)
	Input.action_press("up")
	await frames(30)
	check(foxy.velocity.z < -6.5 and foxy.velocity.z > -8.0, "up = hướng camera nhìn tới (-Z) với tốc độ thường 0.8x (vz=%.2f)" % foxy.velocity.z)
	check(foxy.forward().z < -0.95, "quay mặt về -Z")
	Input.action_release("up")

	print("[4] Va chạm tường")
	await reset_at(Vector3(-2, 0, 0), Vector3.LEFT)
	Input.action_press("left")
	await frames(120)
	Input.action_release("left")
	# Tường: x từ -6.5 đến -5.5; capsule bán kính 0.45
	check(foxy.global_position.x > -5.5 + 0.4, "bị tường chặn, không xuyên qua (x=%.3f)" % foxy.global_position.x)

	print("[5] Một đòn chém, giữ phím không khởi động lại")
	var dummy := scene.get_node("TrainingDummy")
	await reset_at(Vector3(0, 0, -1.6), Vector3.FORWARD)
	Input.action_press("attack")
	await frames(3)
	check(state() == "attack", "bấm J → attack (thực tế: %s)" % state())
	check(ap.current_animation == "Attack_sword1", "phát Attack_sword1 (thực tế: %s)" % ap.current_animation)
	var last_pos := -1.0
	var monotonic := true
	var max_index := 0
	var n := 2
	while state() == "attack" and n < 120:
		var p := ap.current_animation_position
		if ap.current_animation == "Attack_sword1" and p + 0.001 < last_pos:
			monotonic = false
		last_pos = p
		max_index = maxi(max_index, foxy.fsm.states.attack.combo_index)
		await physics_frame
		n += 1
	Input.action_release("attack")
	check(monotonic, "giữ phím: clip không bị phát lại từ đầu")
	check(max_index == 0, "giữ phím: không tự nối đòn")
	check(n >= 20 and n <= 26, "đòn 1 (bỏ đoạn đứng yên đầu clip) dài ~0,38 s rồi thoát (%d frame)" % n)
	await frames(2)
	check(state() == "idle", "hết đòn → idle (thực tế: %s)" % state())
	check(dummy.strike_hits == 1, "on_tail_hit gọi đúng 1 lần (%d)" % dummy.strike_hits)
	check(dummy.sword_hits >= 1, "hitbox kiếm trúng HurtArea3D của hình nộm (%d)" % dummy.sword_hits)
	var hitbox_shape := foxy.get_node("VisualRoot/SwordHitbox/CollisionShape3D") as CollisionShape3D
	check(hitbox_shape.disabled, "hitbox kiếm tắt khi không chém")

	print("[6] Bấm dồn sớm: được đệm, chỉ nối đúng 1 đòn")
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	for i in 3:      # bấm dồn trong ~0.12 s đầu: đệm phím, chỉ tính 1 lần cho đòn kế
		await tap("attack")
	var spam_max := 0
	n = 0
	while state() == "attack" and n < 200:
		spam_max = maxi(spam_max, foxy.fsm.states.attack.combo_index)
		await physics_frame
		n += 1
	check(spam_max == 1, "bấm dồn sớm được đệm và chỉ nối 1 đòn (combo_index tối đa %d)" % spam_max)

	print("[7] Combo 3 đòn")
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	var seen: Array[String] = []
	await tap("attack")
	n = 0
	while state() == "attack" and n < 200:
		var cur := ap.current_animation
		if not cur.is_empty() and (seen.is_empty() or seen[-1] != cur):
			seen.append(cur)
		var atk_state = foxy.fsm.states.attack
		if atk_state.combo_index < 2 and not atk_state._queued and atk_state._elapsed / atk_state._duration > 0.45:
			await tap("attack")
		else:
			await physics_frame
		n += 1
	check(seen == ["Attack_sword1", "Attack_sword2", "Attack_sword3"], "chuỗi clip: %s" % [seen])
	await frames(2)
	check(state() == "idle", "hết combo → idle (thực tế: %s)" % state())

	print("[8] Chém xong khi đang giữ hướng → move")
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	await tap("attack")
	Input.action_press("right")
	n = 0
	while state() == "attack" and n < 100:
		await physics_frame
		n += 1
	await frames(2)
	check(state() == "move", "kết thúc đòn với input → move (thực tế: %s)" % state())
	Input.action_release("right")

	print("[8b] Khóa hướng combo kiểu Genshin / ZZZ (đòn 1 xác định mục tiêu, đòn sau giữ hướng)")
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	var lock_m1 := _make_mob(Vector3(1.5, 0.05, 4.0), 1.0)
	var lock_m2 := _make_mob(Vector3(-2.0, 0.05, 4.0), 500.0)
	await frames(2)
	await tap("attack")
	var atk_lock = foxy.fsm.states.attack
	Input.action_press("left")
	var locked_all_combo := true
	var saw_hit2 := false
	var min_fx := 999.0
	n = 0
	while state() == "attack" and n < 200:
		if atk_lock.combo_index < 2 and not atk_lock._queued and atk_lock._elapsed / atk_lock._duration > 0.45:
			await tap("attack")
		else:
			await physics_frame
		if state() == "attack" and atk_lock.combo_index >= 1:
			saw_hit2 = true
			min_fx = minf(min_fx, foxy.forward().x)
			if foxy.forward().x < 0.9:
				locked_all_combo = false
		n += 1
	Input.action_release("left")
	check(saw_hit2 and locked_all_combo, "đòn 1 khóa mục tiêu +X (saw_hit2=%s min_fx=%.3f locked_dir=%s)" % [saw_hit2, min_fx, atk_lock._locked_dir])
	if is_instance_valid(lock_m1):
		lock_m1.queue_free()
	if is_instance_valid(lock_m2):
		lock_m2.queue_free()

	# ZZZ priority zone 360°: đang bấm S (đi xuống +Z) nhưng quái đứng sau lưng (-Z) trong vòng ưu tiên
	# → bỏ qua hướng đang giữ, quay ngay sang quái và tự lướt tới chém trúng
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	var zzz_mob := _make_mob(Vector3(0.0, 0.05, 0.5), 500.0) # cách 3.5m về phía -Z (sau lưng khi đang giữ "down" +Z)
	zzz_mob.speed = 0.0
	var hp_zzz_0 := zzz_mob.hp
	var dist_zzz_0 := foxy.global_position.distance_to(zzz_mob.global_position)
	Input.action_press("down")
	await frames(2)
	await tap("attack")
	Input.action_release("down")
	var turned_to_mob := foxy.forward().z < -0.9
	n = 0
	while state() == "attack" and n < 60:
		await physics_frame
		n += 1
	await frames(2)
	var dist_zzz_1 := foxy.global_position.distance_to(zzz_mob.global_position)
	check(turned_to_mob and dist_zzz_1 < 1.8 and zzz_mob.hp < hp_zzz_0, "ZZZ vòng ưu tiên 360°: đang bấm S vẫn quay sang quái sau lưng (%.2fm -> %.2fm) và tự lướt tới chém trúng (hp %.1f -> %.1f)" % [dist_zzz_0, dist_zzz_1, hp_zzz_0, zzz_mob.hp])
	zzz_mob.queue_free()

	# Ngoài vòng ưu tiên (7.0m sau lưng): giữ hướng xuống (+Z) thì đánh theo hướng đang bấm, không quay ngược
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	var far_mob := _make_mob(Vector3(0.0, 0.05, -3.0), 500.0) # cách 7.0m (ngoài 4.5m)
	far_mob.speed = 0.0
	Input.action_press("down")
	await frames(2)
	await tap("attack")
	Input.action_release("down")
	check(foxy.forward().z > 0.9, "ngoài vòng ưu tiên (7.0m) giữ S → đánh theo hướng điều khiển +Z (fz=%.2f)" % foxy.forward().z)
	far_mob.queue_free()

	print("[9] Nhảy / rơi / tiếp đất")
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	await tap("jump")
	await frames(2)
	check(state() == "jump", "Space → jump (thực tế: %s)" % state())
	check(ap.current_animation == "Jump", "phát Jump")
	check(foxy.velocity.y > 0.0, "bay lên")
	var peak := 0.0
	var saw_fall := false
	var jump_held_end := false
	var fall_held_end := false
	n = 0
	while n < 120:
		peak = maxf(peak, foxy.global_position.y)
		if state() == "jump" and ap.current_animation == "Jump" and is_equal_approx(ap.get_playing_speed(), 0.0):
			jump_held_end = true
		if state() == "fall":
			saw_fall = true
			if ap.current_animation == "Fall" and is_equal_approx(ap.get_playing_speed(), 0.0):
				fall_held_end = true
		if saw_fall and foxy.is_on_floor() and state() == "idle":
			break
		await physics_frame
		n += 1
	check(jump_held_end, "Jump tới frame cuối sớm và giữ nguyên pose cuối trong phần lớn thời gian nhảy")
	check(saw_fall, "qua state fall")
	check(fall_held_end, "Fall tới frame cuối sớm và giữ nguyên pose cuối trong phần lớn thời gian rơi")
	check(state() == "idle" and foxy.is_on_floor(), "tiếp đất → idle")
	check(peak > 2.5 and peak < 3.5, "nhảy cao ~3 m như Foxy sprite (%.2f)" % peak)

	print("[10] Trúng đòn / chết / hồi sinh")
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	var health := foxy.health_node
	health.damage(1, foxy.global_position + Vector3(1, 0, 0))
	await frames(2)
	check(state() == "hurt", "trúng đòn → hurt (thực tế: %s)" % state())
	check(ap.current_animation == "Hurt", "phát Hurt")
	check(foxy.health == 2, "máu còn 2")
	await frames(40)
	check(state() == "idle", "hết hurt → idle (thực tế: %s)" % state())
	health.set("_invuln", 0.0)
	health.damage(5, foxy.global_position + Vector3(1, 0, 0))
	await frames(2)
	check(state() == "dead", "hết máu → dead (thực tế: %s)" % state())
	check(ap.current_animation == "Dead", "phát Dead")
	await tap("attack")
	Input.action_press("right")
	await frames(10)
	Input.action_release("right")
	check(state() == "dead", "đã chết thì bỏ qua input")
	foxy.revive()
	await frames(3)
	check(state() == "idle" and foxy.health == 3, "revive → idle, đầy máu")

	# Miễn ngắt cho các animation tấn công khác (trừ đòn đánh thường chuột trái):
	# - Đòn thường (attack): trúng đòn vẫn bị ngắt sang `hurt`
	# - Các skill khác (hold, knockup, attack_dash, skill_e, Dash_fan): trúng đòn chỉ mất máu, không ngắt và không đẩy lùi
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	foxy.dash_attack_unlocked = true
	foxy.knockback_timer = 0.0
	health.heal_full()
	var hp_atk_0 := foxy.health
	Input.action_press("attack")
	await frames(3)
	Input.action_release("attack")
	check(state() == "attack", "đang đánh thường (state=%s)" % state())
	health.damage(1, foxy.global_position + Vector3(1, 0, 0))
	await frames(1)
	check(state() == "hurt" and foxy.health == hp_atk_0 - 1, "đòn đánh thường (chuột trái) trúng đòn vẫn bị ngắt vào hurt (state=%s, hp=%d)" % [state(), foxy.health])
	foxy.knockback_timer = 0.0
	foxy.revive()
	await frames(2)
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(2)

	# Hold: giữ và trúng đòn → mất máu nhưng vẫn ở `hold`, không bị đẩy lùi
	health.heal_full()
	Input.action_press("attack")
	await frames(36)
	check(state() == "hold", "đang giữ Hold (state=%s)" % state())
	var hp_hold := foxy.health
	health.damage(1, foxy.global_position + Vector3(1, 0, 0))
	await frames(1)
	check(state() == "hold" and foxy.health == hp_hold - 1 and is_equal_approx(foxy.knockback_timer, 0.0), "Hold miễn ngắt khi trúng đòn: chỉ mất máu (state=%s, hp=%d, kb=%.2f)" % [state(), foxy.health, foxy.knockback_timer])
	Input.action_release("attack")
	foxy.knockback_timer = 0.0
	foxy.revive()
	await frames(2)
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(2)

	# Attack_Dash: trúng đòn giữa đòn lướt chém → mất máu nhưng vẫn ở `attack_dash`
	foxy.fsm.change_state(foxy.fsm.states.attack_dash)
	await frames(3)
	health.heal_full()
	var hp_ad := foxy.health
	health.damage(1, foxy.global_position + Vector3(1, 0, 0))
	await frames(1)
	check(state() == "attack_dash" and foxy.health == hp_ad - 1 and is_equal_approx(foxy.knockback_timer, 0.0), "Attack_Dash miễn ngắt khi trúng đòn: chỉ mất máu (state=%s, hp=%d)" % [state(), foxy.health])
	foxy.dash_attack_unlocked = false
	foxy.revive()
	await frames(3)
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(2)

	# Knockup: trúng đòn giữa đòn Knockup → mất máu nhưng vẫn ở `knockup`
	foxy.fsm.change_state(foxy.fsm.states.knockup)
	await frames(3)
	health.heal_full()
	var hp_ku := foxy.health
	health.damage(1, foxy.global_position + Vector3(1, 0, 0))
	await frames(1)
	check(state() == "knockup" and foxy.health == hp_ku - 1 and is_equal_approx(foxy.knockback_timer, 0.0), "Knockup miễn ngắt khi trúng đòn: chỉ mất máu (state=%s, hp=%d)" % [state(), foxy.health])
	foxy.revive()
	await frames(3)
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(2)

	# Skill_E: trúng đòn khi dùng chiêu E → mất máu nhưng vẫn ở `skill_e`
	foxy.fsm.change_state(foxy.fsm.states.skill_e)
	await frames(3)
	health.heal_full()
	var hp_ske := foxy.health
	health.damage(1, foxy.global_position + Vector3(1, 0, 0))
	await frames(1)
	check(state() == "skill_e" and foxy.health == hp_ske - 1 and is_equal_approx(foxy.knockback_timer, 0.0), "Skill_E miễn ngắt khi trúng đòn: chỉ mất máu (state=%s, hp=%d)" % [state(), foxy.health])
	foxy.revive()
	await frames(3)
	foxy.fsm.change_state(foxy.fsm.states.idle)
	await frames(2)

	print("[11] Kỹ năng Ultimate (Phím Q)")
	await reset_at(Vector3(0, 0, 1.5), Vector3.FORWARD)
	# Tạo thêm 1 quái ở gần và 1 quái ở xa hơn để kiểm tra chọn quái gần nhất và giữ đứng yên
	var chaser_near := CharacterBody3D.new()
	chaser_near.name = "TestEnemyNear"
	chaser_near.add_to_group("enemy")
	scene.add_child(chaser_near)
	chaser_near.set_physics_process(true)
	chaser_near.global_position = Vector3(1.2, 0.0, -2.5)

	var chaser_far := CharacterBody3D.new()
	chaser_far.name = "TestEnemyFar"
	chaser_far.add_to_group("enemy")
	scene.add_child(chaser_far)
	chaser_far.global_position = Vector3(10.0, 0.0, -9.0)
	await frames(3)

	var nearest := foxy.find_nearest_ultimate_target()
	check(nearest == dummy or nearest == chaser_near, "UltimateRangeArea tìm đúng mục tiêu gần nhất (%s)" % [nearest.name if nearest else "null"])

	var ult_state = foxy.fsm.states.ultimate
	ult_state.cutscene_duration_override = 0.25
	var hits_before: int = dummy.sword_hits + dummy.strike_hits
	var chaser_pos_before := chaser_near.global_position

	foxy.call("set_ultimate_charge", foxy.ultimate_charge_max) # chiêu R cần Nộ đầy
	await tap("ultimate")
	check(state() == "ultimate", "bấm Q → state ultimate (thực tế: %s)" % state())
	check(paused, "trong lúc chiếu cutscene: toàn map bất động (SceneTree.paused = true)")
	check(foxy.is_camera_locked, "Camera khóa tạm vào tâm đòn đánh")

	# Chờ hết cutscene (0.25 s) → sang pha 2 tàu xuất hiện và bắn đại bác 3 giây
	var saw_ships_enter := false
	var saw_bombard := false
	var saw_dive := false
	var saw_dismount := false
	var chaser_moved_during_ult := false
	var sky_y_max := 0.0
	n = 0
	while state() == "ultimate" and n < 400:
		sky_y_max = maxf(sky_y_max, foxy.global_position.y)
		if ult_state._phase == ult_state.Phase.SHIPS_ENTER:
			saw_ships_enter = true
		elif ult_state._phase == ult_state.Phase.BOMBARD:
			saw_bombard = true
			if chaser_near.global_position.distance_to(chaser_pos_before) > 0.05:
				chaser_moved_during_ult = true
		elif ult_state._phase == ult_state.Phase.DIVE:
			saw_dive = true
		elif ult_state._phase == ult_state.Phase.DISMOUNT:
			saw_dismount = true
		await physics_frame
		n += 1

	check(not paused, "hết cutscene: map hết bị pause")
	check(sky_y_max > 8.0, "Foxy nhảy lên cao phía trên tâm đòn đánh (y_max=%.2f)" % sky_y_max)
	check(saw_ships_enter and saw_bombard, "2 tàu private_ship xuất hiện và bắn trong 3 giây")
	check(ult_state.spawned_cannonballs_count >= 20, "bắn đạn liên tục từ các nòng đại bác (%d viên)" % ult_state.spawned_cannonballs_count)
	check(ult_state.spawned_explosions_count >= 30, "chiếu cảnh nổ liên tục và khi tàu lao xuống (%d khối nổ)" % ult_state.spawned_explosions_count)
	check(ult_state.continuous_damage_ticks >= 10, "gây sát thương liên tục trong 3 giây (%d nhịp)" % ult_state.continuous_damage_ticks)
	check(not chaser_moved_during_ult, "quái trong phạm vi bị giữ đứng yên suốt thời gian Ultimate")
	check(saw_dive and ult_state.final_burst_triggered, "Foxy cưỡi tàu thứ 3 lao thẳng xuống tâm gây bùng nổ sát thương cuối")
	check(saw_dismount, "tàu dừng trên mặt đất, Foxy nhảy xuống rời tàu và tàu tan biến")
	await frames(2)
	check(state() == "idle", "kết thúc Ultimate → trả quyền điều khiển Foxy về idle (thực tế: %s)" % state())
	check(not foxy.is_camera_locked, "Camera mở khóa trở lại theo Foxy")
	check((dummy.sword_hits + dummy.strike_hits) > hits_before + 10, "mục tiêu trong vùng cầu nhận đủ sát thương liên tục + nổ cuối")
	check(chaser_near.is_physics_processing(), "sau khi tổng kết sát thương xong, quái còn sống được di chuyển trở lại")

	chaser_near.queue_free()
	chaser_far.queue_free()

	print("[12] Hệ thống 10 đợt quái Low-Poly (WaveSpawner)")
	var spawner := scene.get_node_or_null("WaveSpawner") as EnemyWaveSpawner
	check(spawner != null, "Scene test có node WaveSpawner")
	check(spawner.TOTAL_WAVES == 10, "tổng số đợt = 10")
	var strictly_increasing := true
	var prev_count := 0
	for w in range(1, spawner.TOTAL_WAVES + 1):
		var c := spawner.get_Wave_config_total(w)
		if c <= prev_count or c > 20:
			strictly_increasing = false
		prev_count = c
	check(strictly_increasing and prev_count == 20, "10 đợt tăng dần số lượng quái mỗi đợt và tối đa đúng 20 con ở đợt 10")

	spawner.is_spawner_active = true
	spawner.next_wave_delay = 0.1
	spawner.start_wave(1)
	await frames(2)
	check(spawner.current_wave == 1 and spawner.active_mobs.size() == 4, "Đợt 1 spawn 4 con quái (thực tế: %d)" % spawner.active_mobs.size())
	for mob in spawner.active_mobs.duplicate():
		mob.take_damage(1000.0)
	await frames(15)
	check(spawner.current_wave == 2 and spawner.active_mobs.size() == 6, "Diệt hết Đợt 1 tự động qua Đợt 2 với 6 con quái (thực tế: đợt %d, %d con)" % [spawner.current_wave, spawner.active_mobs.size()])

	spawner.start_wave(10)
	await frames(2)
	var types_seen := {}
	for mob in spawner.active_mobs:
		types_seen[mob.mob_type] = true
	check(spawner.active_mobs.size() == 20, "Đợt 10 spawn đủ tối đa 20 con quái (thực tế: %d)" % spawner.active_mobs.size())
	check(types_seen.size() == 3, "Đủ 3 loại quái Low-Poly (Bọ Nhầy, Thỏ Tinh Thể, Golem Gai)")

	# Kiểm tra Ultimate tiêu diệt LowPolyMob thực tế không bị lỗi freed object khi kết thúc
	await reset_at(Vector3.ZERO, Vector3.BACK)
	spawner.start_wave(1)
	await frames(5)
	for mob in spawner.active_mobs:
		mob.global_position = Vector3(0.0, 0.05, -3.5)
	await frames(2)
	foxy.call("set_ultimate_charge", foxy.ultimate_charge_max) # chiêu R cần Nộ đầy
	await tap("ultimate")
	var wait_f := 0
	while state() == "ultimate" and wait_f < 400:
		await physics_frame
		wait_f += 1
	await frames(5)
	check(state() == "idle", "Ultimate tiêu diệt quái LowPolyMob và thoát về idle an toàn không lỗi freed object (state=%s, wait_f=%d)" % [state(), wait_f])
	spawner.clear_all_enemies()

	print("[13] Vũ khí (Kiếm scale=1.2 / Quạt / Búa scale=1), Dash, Attack_Dash, Hold & Knockup")
	await reset_at(Vector3(0, 0, -1.6), Vector3.FORWARD)
	var sw_node := foxy.weapon_holder.get_node_or_null("Sword") as Node3D
	var hm_node := foxy.weapon_holder.get_node_or_null("Hammer") as Node3D
	var fn_node := foxy.weapon_holder.get_node_or_null("Fan") as Node3D
	check(sw_node != null and sw_node.scale.is_equal_approx(Vector3.ONE * 1.2), "Sword scale = 1.2 (%s)" % [sw_node.scale if sw_node else Vector3.ZERO])
	check(hm_node != null and hm_node.scale.is_equal_approx(Vector3.ONE), "Hammer scale = 1 (%s)" % [hm_node.scale if hm_node else Vector3.ZERO])
	check(fn_node != null and foxy.fan_hitbox != null, "Fan & FanHitbox gắn trên WeaponHolder")

	await _test_cancel()
	# Dash & Attack_Dash (kỹ năng mở khóa – bật cho phần kiểm tra này)
	foxy.dash_attack_unlocked = true
	await reset_at(Vector3(0, 0, 0.2), Vector3.FORWARD)
	foxy._dash_cd = 0.0
	await tap("dash")
	check(state() == "dash" and ap.current_animation == "Dash", "bấm dash → state dash, phát Dash (state=%s, anim=%s)" % [state(), ap.current_animation])
	var hits_before_ad: int = dummy.sword_hits + dummy.strike_hits
	await tap("attack")
	check(state() == "attack_dash" and ap.current_animation == "Attack_Dash", "đang dash bấm attack → attack_dash, phát Attack_Dash (state=%s, anim=%s)" % [state(), ap.current_animation])
	check(foxy.horizontal_speed() > 2.0, "Attack_Dash có lướt lên phía trước (speed=%.2f)" % foxy.horizontal_speed())
	n = 0
	var saw_dash_wave := false
	while state() == "attack_dash" and n < 60:
		if foxy.last_getsuga_wave != null and is_instance_valid(foxy.last_getsuga_wave) and bool(foxy.last_getsuga_wave.get("is_dash_slash")):
			saw_dash_wave = true
		await physics_frame
		n += 1
	await frames(2)
	check(saw_dash_wave, "Attack_Dash Kiếm chém ra luồng kiếm khí ngắn gọn nhưng bản vệt to/dày")
	check(state() == "idle", "hết Attack_Dash → idle (state=%s)" % state())
	check((dummy.sword_hits + dummy.strike_hits) > hits_before_ad, "Attack_Dash gây sát thương lên mục tiêu")

	# Hold < 1s → thả ra về Idle
	await reset_at(Vector3(0, 0, -1.6), Vector3.FORWARD)
	Input.action_press("attack")
	await frames(36) # ~0.6s (< 1.0s)
	check(state() == "hold" and ap.current_animation == "Hold", "giữ attack < 1s đang ở state hold, phát Hold (state=%s, anim=%s)" % [state(), ap.current_animation])
	Input.action_release("attack")
	await frames(2)
	check(state() == "idle", "giữ chưa đủ 1s thả ra → về idle (state=%s)" % state())

	# Hold >= 1s → ở frame cuối của Hold + rung nhân vật → thả ra thực hiện Knockup
	await reset_at(Vector3(0, 0, -1.6), Vector3.FORWARD)
	var hits_before_ku: int = dummy.sword_hits + dummy.strike_hits
	Input.action_press("attack")
	await frames(70) # ~1.16s (>= 1.0s)
	var hold_st = foxy.fsm.states.hold
	var hold_len := ap.get_animation("Hold").length
	check(state() == "hold" and hold_st.is_charged, "giữ >= 1s đạt trạng thái tụ lực đầy (is_charged=%s)" % hold_st.is_charged)
	check(absf(ap.current_animation_position - hold_len) < 0.02, "khi đạt 1s giữ ở frame cuối của Hold (pos=%.3f / %.3f)" % [ap.current_animation_position, hold_len])
	check(hold_st.last_shake_offset.length() > 0.001 and hold_st.shake_amplitude <= 0.012, "nhân vật rung nhẹ nhàng khi tụ lực đủ 1s (amp=%.3f, offset=%s)" % [hold_st.shake_amplitude, hold_st.last_shake_offset])
	Input.action_release("attack")
	await frames(2)
	check(state() == "knockup" and ap.current_animation == "Knockup", "thả phím sau 1s → state knockup, phát Knockup (state=%s, anim=%s)" % [state(), ap.current_animation])
	n = 0
	while state() == "knockup" and n < 60:
		await physics_frame
		n += 1
	await frames(2)
	check(state() == "idle", "hết Knockup → idle (state=%s)" % state())
	check((dummy.sword_hits + dummy.strike_hits) > hits_before_ku, "Knockup gây sát thương hất tung lên mục tiêu")

	# Skill E Kiếm (chia 1 và 2):
	# - Nhấn giữ E chạy Skill_e_sword1 và giữ ở frame cuối + Aura phát sáng tăng giảm cường độ + Bão Kiếm 3 tầng quay quanh đâm gây sát thương
	# - Nhả E nối sang Skill_e_sword2, tới frame đưa kiếm lên thì kiếm bay lên đâm xuống không đều (1,3,5,7,9... 2,4,6,8,10...), cắm vòng tròn gây 1x dmg rồi nổ x3 dmg mới hết E2
	await reset_at(Vector3(0, 0, 4.0), Vector3.FORWARD)
	foxy.set_passive(20)
	var storm_mob := LowPolyMob.new()
	storm_mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(storm_mob)
	storm_mob.hp = 600.0
	storm_mob.max_hp = 600.0
	storm_mob.global_position = Vector3(2.8, 0.05, 4.0) # đứng trên vòng tròn bão kiếm (cách Foxy 2.8m)
	var hp_initial := storm_mob.hp
	Input.action_press("skill_e")
	await frames(6)
	var sk_sword_st = foxy.fsm.states.skill_e
	var storm: Node3D = sk_sword_st.last_sword_storm
	check(state() == "skill_e" and ap.current_animation == "Skill_e_sword1", "nhấn giữ E khi cầm Kiếm → phát Skill_e_sword1 (state=%s, anim=%s)" % [state(), ap.current_animation])
	check(storm != null and is_instance_valid(storm) and int(storm.get("layer_count")) == 3 and int(storm.call("get_total_sword_count")) == 30, "Bão Kiếm tạo 3 tầng (30 thanh kiếm) bao quanh người chơi")
	await frames(48) # tổng ~0.9s giữ E (vượt qua độ dài chạy Skill_e_sword1 = 0.6s)
	var e1_len := ap.get_animation("Skill_e_sword1").length
	check(sk_sword_st.is_holding_e1_last_frame and absf(ap.current_animation_position - e1_len) < 0.02, "giữ E giữ cố định tại frame cuối của Skill_e_sword1 (pos=%.3f / %.3f)" % [ap.current_animation_position, e1_len])
	check(sk_sword_st.aura_node != null and (sk_sword_st.aura_max_seen - sk_sword_st.aura_min_seen) > 1.0, "Aura trên người Foxy phát sáng tăng giảm cường độ (min=%.2f, max=%.2f)" % [sk_sword_st.aura_min_seen, sk_sword_st.aura_max_seen])
	var orbit_stabs := int(storm.get("orbit_stab_count"))
	var last_stab_dmg := float(storm.get("last_orbit_stab_damage"))
	var hp_after_orbit := storm_mob.hp
	var want_stab := float(foxy.sword_damage) * float(storm.get("orbit_sword_damage_multiplier"))   # số cân bằng đọc từ game
	check(orbit_stabs >= 2 and is_equal_approx(last_stab_dmg, want_stab) and hp_after_orbit <= hp_initial - float(orbit_stabs) * want_stab + 0.05, "kiếm bay vòng quanh đâm liên tục, mỗi cây yếu hơn nhát chém thường = %.2f (stabs=%d, hp %.1f -> %.1f)" % [last_stab_dmg, orbit_stabs, hp_initial, hp_after_orbit])

	# Nhả phím E → nối sang Skill_e_sword2
	Input.action_release("skill_e")
	await frames(3)
	check(state() == "skill_e" and ap.current_animation == "Skill_e_sword2", "nhả phím E nối sang Skill_e_sword2 (anim=%s)" % ap.current_animation)
	var waited_at_e2_end := false
	var saw_ascend := false
	var plunge_dealt := false
	var explode_dealt := false
	var last_plunge_dmg := 0.0
	var last_explode_dmg := 0.0
	var plunge_order: Array = []
	n = 0
	while state() == "skill_e" and n < 180:
		if sk_sword_st.is_waiting_at_e2_last_frame:
			waited_at_e2_end = true
		if storm != null and is_instance_valid(storm):
			if int(storm.get("phase")) >= 1:
				saw_ascend = true
			if bool(storm.get("plunge_damage_dealt")):
				plunge_dealt = true
				last_plunge_dmg = float(storm.get("last_plunge_damage"))
			if bool(storm.get("explosion_damage_dealt")):
				explode_dealt = true
				last_explode_dmg = float(storm.get("last_explosion_damage"))
			var ord: Array = storm.get("plunge_order_indices")
			if ord.size() > plunge_order.size():
				plunge_order = ord.duplicate()
		await physics_frame
		n += 1
	await frames(2)
	check(saw_ascend, "chạy tới frame đưa kiếm lên thì kiếm bay xung quanh cũng bay lên")
	check(waited_at_e2_end, "frame cuối của Skill_e_sword2 tạm dừng đợi kiếm rơi xuống cắm thành vòng tròn và phát nổ")
	var uneven_ok := plunge_order.size() >= 10 and int(plunge_order[0]) == 1 and int(plunge_order[1]) == 3 and int(plunge_order[2]) == 5
	check(uneven_ok, "kiếm bay lên đâm xuống không đều kiểu 1, 3, 5, 7, 9... (thứ tự đầu: %s)" % [plunge_order.slice(0, 6)])
	check(plunge_dealt and is_equal_approx(last_plunge_dmg, float(foxy.sword_damage)), "khi đâm xuống gây sát thương 1 lần (dmg=%.1f)" % last_plunge_dmg)
	check(explode_dealt and is_equal_approx(last_explode_dmg, float(foxy.sword_damage) * float(sk_sword_st.storm_explosion_multiplier)), "tất cả kiếm cắm thành vòng tròn cùng phát nổ (dmg=%.1f)" % last_explode_dmg)
	check(state() == "idle", "sau khi kiếm nổ xong mới kết thúc Skill_e_sword2 về idle (state=%s)" % state())
	storm_mob.queue_free()

	# Quạt (Fan): Idle_fan, Dash_fan (không có Attack_Dash), combo 3 đòn (Attack_fan2 bay 1 vòng trúng mục tiêu xa), Hold_fan + Knockup_fan đẩy lùi xa, Skill_e_fan tạo lốc xoáy 3s
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	check(foxy.switch_weapon(Foxy3D.WEAPON_FAN), "đổi sang vũ khí Fan thành công")
	await frames(2)
	check(ap.current_animation == "Idle_fan", "cầm Fan phát Idle_fan (anim=%s)" % ap.current_animation)
	check(foxy.sword_hitbox.damage == foxy.fan_damage, "sát thương Fan = %d" % foxy.sword_hitbox.damage)

	# Dash_fan: chuột phải phát Dash_fan, nhấn chuột trái trong lúc Dash_fan KHÔNG chuyển sang attack_dash,
	# đồng thời spam gió tròn hất mọi thứ xung quanh ra xa dọc theo đường dash
	var dash_fan_mob := LowPolyMob.new()
	dash_fan_mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(dash_fan_mob)
	dash_fan_mob.speed = 0.0
	dash_fan_mob.global_position = Vector3(1.6, 0.05, 0.5) # đứng cạnh đường dash của Foxy
	var df_x0 := absf(dash_fan_mob.global_position.x)
	foxy._dash_cd = 0.0
	await tap("dash")
	check(state() == "dash" and ap.current_animation == "Dash_fan", "cầm Fan bấm dash → phát Dash_fan (state=%s, anim=%s)" % [state(), ap.current_animation])
	await tap("attack")
	check(state() == "dash" and ap.current_animation == "Dash_fan", "đang Dash_fan bấm chuột trái vẫn chỉ Dash_fan, không có Attack_Dash (state=%s)" % state())
	var df_held_end := false
	var df_speed := ap.get_playing_speed()
	n = 0
	while state() == "dash" and n < 60:
		if foxy.animator._holding_end_pose or (ap.current_animation == "Dash_fan" and is_equal_approx(ap.get_playing_speed(), 0.0)):
			df_held_end = true
		await physics_frame
		n += 1
	check(not df_held_end and df_speed > 3.5 and df_speed < 5.0, "Dash_fan khôi phục animation gốc (speed=%.2f, không đứng pose cuối)" % df_speed)
	await frames(8)
	var df_x1 := absf(dash_fan_mob.global_position.x)
	var df_bursts: int = foxy.fsm.states.dash.fan_dash_burst_count
	check(df_bursts >= 4 and df_x1 > df_x0 + 1.0, "Dash_fan spam gió tròn dọc đường dash (bursts=%d) hất quái bên đường ra xa (x=%.2f -> %.2f)" % [df_bursts, df_x0, df_x1])
	dash_fan_mob.queue_free()

	# Combo 3 đòn của Quạt + kiểm tra collider bay 1 vòng của Attack_fan2 trúng mục tiêu ở xa (~7.5m trước mặt)
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	var orbit_mob := LowPolyMob.new()
	orbit_mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(orbit_mob)
	orbit_mob.global_position = Vector3(0.0, 0.05, -5.8) # cách Foxy ~7.8m về phía trước (-Z), nằm trên vòng bay của quạt ở Attack_fan2
	var orbit_hp_before := orbit_mob.hp
	var seen_fan: Array[String] = []
	await tap("attack")
	n = 0
	while state() == "attack" and n < 240:
		var cur := ap.current_animation
		if not cur.is_empty() and (seen_fan.is_empty() or seen_fan[-1] != cur):
			seen_fan.append(cur)
		var atk_st = foxy.fsm.states.attack
		if atk_st.combo_index < 2 and not atk_st._queued and atk_st._elapsed / atk_st._duration > 0.45:
			await tap("attack")
		else:
			await physics_frame
		n += 1
	check(seen_fan == ["Attack_fan1", "Attack_fan2", "Attack_fan3"], "chuỗi combo 3 đòn của Quạt: %s" % [seen_fan])
	check(orbit_mob.hp < orbit_hp_before, "collider quạt bay 1 vòng ở Attack_fan2 đánh trúng quái ở xa (hp %.1f -> %.1f)" % [orbit_hp_before, orbit_mob.hp])
	var fan3_wave: Node3D = foxy.fsm.states.attack.last_fan3_wind_wave
	check(fan3_wave != null and float(fan3_wave.get("carry_speed")) < 10.0, "đòn thứ 3 của Quạt (Attack_fan3) thổi ra làn gió trắng mờ nhẹ hơn Hold")
	orbit_mob.queue_free()

	# Hold_fan & Knockup_fan:
	# - Nhịp 1: khi con cáo quay 1 vòng nhảy lên → tạo gió tròn quanh con cáo hất mọi thứ ra xa con cáo
	# - Nhịp 2: khi quay xong 1 vòng và quạt xuống → mới tạo làn gió trắng mờ đẩy lùi về phía trước
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	var push_mob := LowPolyMob.new()
	push_mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(push_mob)
	push_mob.speed = 0.0
	push_mob.global_position = Vector3(0.0, 0.05, 5.8) # đứng trước mặt Foxy 1.8m về phía +Z
	var side_fan_mob := LowPolyMob.new()
	side_fan_mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(side_fan_mob)
	side_fan_mob.speed = 0.0
	side_fan_mob.global_position = Vector3(-1.9, 0.05, 4.0) # đứng bên hông Foxy để kiểm tra gió tròn khi nhảy xoay 1 vòng
	var dist_before_push := foxy.global_position.distance_to(push_mob.global_position)
	var side_dist_before := foxy.global_position.distance_to(side_fan_mob.global_position)
	Input.action_press("attack")
	await frames(68)
	var fan_hold_vfx: Node3D = foxy.fsm.states.hold.fan_hold_vfx_node
	check(state() == "hold" and ap.current_animation == "Hold_fan", "cầm Fan giữ chuột trái phát Hold_fan (anim=%s)" % ap.current_animation)
	check(fan_hold_vfx != null and is_instance_valid(fan_hold_vfx) and fan_hold_vfx.get_node_or_null("FanHoldGroundVortex") != null and fan_hold_vfx.get_node_or_null("FanWindSpinPivot") != null, "Hold_fan tạo VFX gió tụ lực FanHoldWindVFX (dải lụa gió xoắn + vòng xoáy chân)")
	Input.action_release("attack")
	await frames(2)
	check(state() == "knockup" and ap.current_animation == "Knockup_fan", "thả chuột trái sau 1s phát Knockup_fan (anim=%s)" % ap.current_animation)
	check(foxy.fsm.states.hold.fan_hold_vfx_node == null, "Thoát Hold_fan dọn dẹp FanHoldWindVFX sạch sẽ")
	var hold_wave: Node3D = null
	var saw_spin_before_wave := false
	var saw_hold_wave := false
	var wave_expanded := false
	var wave_faded := false
	n = 0
	while state() == "knockup" and n < 80:
		var ku_f = foxy.fsm.states.knockup
		if ku_f.fan_spin_wind_triggered and ku_f.last_wind_wave == null:
			saw_spin_before_wave = true
		if is_instance_valid(ku_f.last_wind_wave):
			hold_wave = ku_f.last_wind_wave
			saw_hold_wave = true
			if float(hold_wave.get("current_width_scale")) > float(hold_wave.get("start_width_scale")) + 0.15:
				wave_expanded = true
			if float(hold_wave.get("current_alpha")) < float(hold_wave.get("base_alpha")) - 0.05:
				wave_faded = true
		await physics_frame
		n += 1
	for _i in range(25):
		if is_instance_valid(hold_wave):
			saw_hold_wave = true
			if float(hold_wave.get("current_width_scale")) > float(hold_wave.get("start_width_scale")) + 0.25:
				wave_expanded = true
			if float(hold_wave.get("current_alpha")) < float(hold_wave.get("base_alpha")) - 0.10:
				wave_faded = true
		await physics_frame
	var dist_after_push := foxy.global_position.distance_to(push_mob.global_position)
	var side_dist_after := foxy.global_position.distance_to(side_fan_mob.global_position)
	check(saw_spin_before_wave and side_dist_after > side_dist_before + 1.0, "Knockup_fan khi nhảy xoay 1 vòng tạo gió tròn hất quái xung quanh ra xa (%.2fm -> %.2fm) trước khi quạt xuống" % [side_dist_before, side_dist_after])
	check(saw_hold_wave and wave_expanded and wave_faded, "Knockup_fan quay xong 1 vòng và quạt xuống mới thổi làn gió trắng mờ lan rộng và tan dần")
	check(dist_after_push > dist_before_push + 4.0, "làn gió của Knockup_fan cuốn mọi quái trên đường đi ra xa (%.2f m -> %.2f m)" % [dist_before_push, dist_after_push])
	push_mob.queue_free()
	side_fan_mob.queue_free()

	# Skill_e_fan: canh frame gần cuối mới bắn lốc xoáy từ player, to dần tới vị trí cuối rồi di chuyển ra xa chầm chậm
	foxy.set_passive(20)
	await reset_at(Vector3(0, 0, 4.0), Vector3.FORWARD)
	var tornado_mob := LowPolyMob.new()
	tornado_mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(tornado_mob)
	tornado_mob.global_position = Vector3(0.0, 0.05, 2.2) # đứng ngay trước mặt Foxy (z=2.2)
	var mob_dist_player_0 := foxy.global_position.distance_to(tornado_mob.global_position)
	var sk_st = foxy.fsm.states.skill_e
	sk_st.last_tornado = null
	await tap("skill_e")
	check(state() == "skill_e" and ap.current_animation == "Skill_e_fan", "bấm E khi cầm Fan → phát Skill_e_fan (state=%s, anim=%s)" % [state(), ap.current_animation])
	await frames(15) # ở đầu animation chưa triệu hồi lốc xoáy liền
	check(sk_st.last_tornado == null, "đầu Skill_e_fan chưa triệu hồi lốc xoáy liền mà đợi tới frame gần cuối khi quạt đi")
	var tornado: Node3D = null
	var min_tornado_scale := 99.0
	var max_tornado_scale := 0.0
	n = 0
	while state() == "skill_e" and n < 90:
		if sk_st.last_tornado != null and is_instance_valid(sk_st.last_tornado):
			tornado = sk_st.last_tornado
			var sc := float(tornado.get("current_scale_factor"))
			min_tornado_scale = minf(min_tornado_scale, sc)
			max_tornado_scale = maxf(max_tornado_scale, sc)
		await physics_frame
		n += 1
	for _i in range(45):
		if tornado != null and is_instance_valid(tornado):
			var sc := float(tornado.get("current_scale_factor"))
			min_tornado_scale = minf(min_tornado_scale, sc)
			max_tornado_scale = maxf(max_tornado_scale, sc)
		await physics_frame
	check(tornado != null and is_instance_valid(tornado) and min_tornado_scale < 0.55 and is_equal_approx(max_tornado_scale, 1.0), "lốc xoáy bắn ra từ player và to dần lên tới vị trí cuối (scale %.2f -> %.2f)" % [min_tornado_scale, max_tornado_scale])
	var drifted := float(tornado.get("distance_drifted_after_target")) if tornado != null and is_instance_valid(tornado) else 0.0
	check(drifted > 0.25 and drifted < 2.5, "tới vị trí cuối lốc xoáy di chuyển ra xa chầm chậm (đã trôi thêm %.2fm)" % drifted)
	var mob_dist_player_1 := foxy.global_position.distance_to(tornado_mob.global_position)
	var mob_dist_tornado := tornado_mob.global_position.distance_to(tornado.global_position) if tornado != null and is_instance_valid(tornado) else 999.0
	check(mob_dist_player_1 > mob_dist_player_0 + 1.5 and mob_dist_tornado < 2.2, "quái trước mặt player bị cuốn theo lốc xoáy ra xa player (%.2fm -> %.2fm) và giữ ở tâm lốc (cách tâm %.2fm)" % [mob_dist_player_0, mob_dist_player_1, mob_dist_tornado])
	if tornado != null and is_instance_valid(tornado):
		tornado.queue_free()
	tornado_mob.queue_free()

	# Kiểm tra các animation riêng của Quạt (Fan): Run_fan, Jump_fan, Fall_fan, Hurt_fan
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	check(is_equal_approx(foxy.movement_speed, 9.36), "cầm Fan tốc độ chạy thường = 9.36 (9.0 * 1.3 * 0.8, thực tế: %.2f)" % foxy.movement_speed)
	check(ap.get_animation("Run_fan").loop_mode == Animation.LOOP_LINEAR, "Run_fan được bật lặp tự động")
	Input.action_press("right")
	await frames(4)
	check(state() == "move" and ap.current_animation == "Run_fan", "cầm Fan di chuyển phát Run_fan (anim=%s)" % ap.current_animation)
	check(is_equal_approx(ap.get_playing_speed(), 5.184), "Run_fan bình thường phát với speed = 5.184 (6.48 * 0.8, thực tế: %.3f)" % ap.get_playing_speed())
	await frames(16)
	check(foxy.velocity.x > 8.8 and foxy.velocity.x < 9.9, "cầm Fan chạy thường đạt vận tốc ~9.36 m/s (vx=%.2f)" % foxy.velocity.x)
	Input.action_release("right")
	await frames(6)
	await tap("jump")
	check(state() == "jump" and ap.current_animation == "Jump_fan", "cầm Fan nhảy phát Jump_fan (anim=%s)" % ap.current_animation)
	n = 0
	var saw_fall_fan := false
	while not foxy.is_on_floor() and n < 90:
		if state() == "fall" and ap.current_animation == "Fall_fan":
			saw_fall_fan = true
		await physics_frame
		n += 1
	check(saw_fall_fan, "cầm Fan rơi xuống phát Fall_fan")
	await frames(5)
	foxy.hurt_area.take_damage(Vector3.ZERO, 1.0)
	await frames(2)
	check(state() == "hurt" and ap.current_animation == "Hurt_fan", "cầm Fan trúng đòn phát Hurt_fan (anim=%s)" % ap.current_animation)
	foxy.revive()
	await frames(4)
	foxy.switch_weapon(Foxy3D.WEAPON_FAN)

	# Búa (Hammer): tốc độ chậm hơn, sát thương gấp 3 lần kiếm, combo 2 đòn Attack_hammer1 -> 2
	await reset_at(Vector3(0, 0, -1.6), Vector3.FORWARD)
	check(foxy.switch_weapon(Foxy3D.WEAPON_HAMMER), "đổi sang vũ khí Hammer thành công")
	await frames(2)
	check(ap.current_animation == "Idle_hammer", "cầm Hammer phát Idle_hammer (anim=%s)" % ap.current_animation)
	check(foxy.sword_hitbox.damage == 27 and foxy.attack_damage == 27, "sát thương đánh thường Hammer x0.6 (damage=%d)" % foxy.sword_hitbox.damage)
	check(foxy.fsm.states.attack.hammer_animation_speed < foxy.fsm.states.attack.animation_speed, "animation của Hammer chậm hơn kiếm (%.2f < %.2f)" % [foxy.fsm.states.attack.hammer_animation_speed, foxy.fsm.states.attack.animation_speed])
	var seen_hm: Array[String] = []
	await tap("attack")
	n = 0
	while state() == "attack" and n < 300:
		var cur := ap.current_animation
		if not cur.is_empty() and (seen_hm.is_empty() or seen_hm[-1] != cur):
			seen_hm.append(cur)
		var atk_st = foxy.fsm.states.attack
		if atk_st.combo_index < 1 and not atk_st._queued and atk_st._elapsed / atk_st._duration > 0.45:
			await tap("attack")
		else:
			await physics_frame
		n += 1
	check(seen_hm == ["Attack_hammer1", "Attack_hammer2"], "chuỗi combo 2 đòn của Búa: %s" % [seen_hm])
	check(dummy.last_damage == 27.0, "mục tiêu nhận đúng 27 sát thương đánh thường từ Búa (last_damage=%.1f)" % dummy.last_damage)

	# Kiểm tra Attack_hammer1 (collider tròn bao quanh/trước mặt Foxy + đẩy lùi nhẹ + làm chậm 1s)
	# và Attack_hammer2 (chỉ gây sát thương tròn khi đập búa xuống đất + đẩy lùi nhẹ + làm chậm 1s)
	var atk_hm_mob := LowPolyMob.new()
	atk_hm_mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(atk_hm_mob)
	atk_hm_mob.hp = 5000.0
	atk_hm_mob.max_hp = 5000.0
	atk_hm_mob.speed = 0.0
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	# Đặt quái lệch sang bên hông-trước của Foxy (nằm trong bán kính tròn r=2.25m của Attack_hammer1)
	atk_hm_mob.global_position = Vector3(1.55, 0.05, 4.55)
	var d_atk1_0 := foxy.global_position.distance_to(atk_hm_mob.global_position)
	var hp_atk1_0 := atk_hm_mob.hp
	await tap("attack")
	n = 0
	var hp_atk2_early := 0.0
	var checked_atk2_early := false
	while state() == "attack" and n < 300:
		var atk_st = foxy.fsm.states.attack
		if atk_st.combo_index == 0 and not atk_st._queued and atk_st._elapsed / atk_st._duration > 0.55:
			await tap("attack")
		elif atk_st.combo_index == 1 and not checked_atk2_early and atk_st._t() > 0.35 and atk_st._t() < 0.65:
			checked_atk2_early = true
			# Đưa quái về ngay trước mặt Foxy lúc búa đang giơ lên ở Attack_hammer2 (chưa đập xuống)
			atk_hm_mob.global_position = Vector3(0.0, 0.05, 5.2)
			atk_hm_mob.velocity = Vector3.ZERO
			atk_hm_mob._knockback_vel = Vector3.ZERO
			await frames(4)
			hp_atk2_early = atk_hm_mob.hp
		else:
			await physics_frame
		n += 1
	await frames(8)
	var d_atk2_after := foxy.global_position.distance_to(atk_hm_mob.global_position)
	check(hp_atk2_early < hp_atk1_0, "Attack_hammer1 dùng collider tròn bao quanh/trước mặt Foxy đánh trúng quái lệch bên và đẩy lùi nhẹ")
	check(checked_atk2_early and is_equal_approx(hp_atk2_early, hp_atk1_0 - 27.0) and atk_hm_mob.hp < hp_atk2_early and d_atk2_after > 1.5, "Attack_hammer2 chưa gây sát thương khi giơ búa, chỉ gây sát thương tròn + đẩy lùi nhẹ khi đập búa xuống đất (hp %.1f -> %.1f)" % [hp_atk2_early, atk_hm_mob.hp])
	check(foxy.hammer_damage == 45, "Sát thương Búa (cân bằng 12/2026: 45) (hammer_damage=%d)" % foxy.hammer_damage)
	check(atk_hm_mob.is_slowed() and is_equal_approx(foxy.hammer_slow_duration, 1.0), "đòn đánh của Búa gây làm chậm quái trong 1s sau khi trúng đòn (slow_timer=%.2fs)" % atk_hm_mob.slow_timer)
	atk_hm_mob.queue_free()

	# Hold_hammer < 0.5s → thả ra về Idle
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	Input.action_press("attack")
	await frames(18) # ~0.30s (> mouse_hold_threshold 0.14s, < 0.5s)
	check(state() == "hold" and ap.current_animation == "Hold_hammer", "cầm Hammer giữ chuột trái phát Hold_hammer (anim=%s)" % ap.current_animation)
	Input.action_release("attack")
	await frames(2)
	check(state() == "idle", "Hold_hammer chưa đủ 0.5s thả ra → về idle (state=%s)" % state())

	# Hold_hammer 3 mốc (0.5s Aura Xanh, 1.2s Aura Vàng, 2.4s Aura Đỏ) & Knockup_hammer + Rung màn hình
	var hm_mob := LowPolyMob.new()
	hm_mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(hm_mob)
	hm_mob.hp = 20000.0
	hm_mob.max_hp = 20000.0
	hm_mob.speed = 0.0

	# Mốc 1 (0.5s - Aura Xanh): phạm vi tròn rộng, đẩy lùi nhẹ, không choáng
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	hm_mob.global_position = Vector3(0.0, 0.05, 6.2)
	hm_mob.stun_timer = 0.0
	hm_mob.knockdown_timer = 0.0
	var dist_t1_before := foxy.global_position.distance_to(hm_mob.global_position)
	Input.action_press("attack")
	await frames(38) # ~0.63s (>= 0.5s, < 1.2s)
	var h_st = foxy.fsm.states.hold
	check(h_st.charge_tier == 1 and h_st.current_aura_color.is_equal_approx(h_st.hammer_tier1_aura_color), "giữ Hammer 0.5s → Mốc 1 Aura Xanh (tier=%d)" % h_st.charge_tier)
	Input.action_release("attack")
	await frames(2)
	check(state() == "knockup" and ap.current_animation == "Knockup_hammer", "thả sau 0.5s phát Knockup_hammer (anim=%s)" % ap.current_animation)
	n = 0
	while state() == "knockup" and n < 90:
		await physics_frame
		n += 1
	await frames(10)
	var ku_st = foxy.fsm.states.knockup
	var dist_t1_delta := foxy.global_position.distance_to(hm_mob.global_position) - dist_t1_before
	var rad_1: float = ku_st.last_hammer_slam_radius
	var shake_1: float = foxy.last_screen_shake_intensity
	check(dist_t1_delta > 0.6 and not hm_mob.is_stunned(), "Knockup_hammer Mốc 1 (Xanh) đánh phạm vi tròn rộng (r=%.1fm) và đẩy lùi nhẹ (dịch %.2fm)" % [rad_1, dist_t1_delta])

	# Mốc 2 (1.2s - Aura Vàng): phạm vi to hơn 1 tí, đẩy lùi xa hơn 1 tí và gây choáng
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	hm_mob.global_position = Vector3(0.0, 0.05, 6.2)
	hm_mob.velocity = Vector3.ZERO
	hm_mob._knockback_vel = Vector3.ZERO
	hm_mob.stun_timer = 0.0
	hm_mob.knockdown_timer = 0.0
	var dist_t2_before := foxy.global_position.distance_to(hm_mob.global_position)
	Input.action_press("attack")
	await frames(80) # ~1.33s (>= 1.2s, < 2.4s)
	check(h_st.charge_tier == 2 and h_st.current_aura_color.is_equal_approx(h_st.hammer_tier2_aura_color), "giữ Hammer 1.2s → Mốc 2 Aura Vàng (tier=%d)" % h_st.charge_tier)
	Input.action_release("attack")
	await frames(2)
	n = 0
	while state() == "knockup" and n < 90:
		await physics_frame
		n += 1
	await frames(10)
	var dist_t2_delta := foxy.global_position.distance_to(hm_mob.global_position) - dist_t2_before
	var rad_2: float = ku_st.last_hammer_slam_radius
	var stun_2: float = ku_st.last_hammer_slam_stun
	var shake_2: float = foxy.last_screen_shake_intensity
	check(rad_2 > rad_1 and dist_t2_delta > dist_t1_delta and hm_mob.is_stunned() and not hm_mob.is_knocked_down(), "Knockup_hammer Mốc 2 (Vàng) phạm vi to hơn (%.1fm > %.1fm), đẩy xa hơn (%.2fm > %.2fm) và gây choáng (stun=%.1fs)" % [rad_2, rad_1, dist_t2_delta, dist_t1_delta, stun_2])

	# Mốc 3 (2.4s - Aura Đỏ): phạm vi lớn nhất, đẩy rất xa, đánh ngã và choáng lâu hơn 1s so với Aura Vàng
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	hm_mob.global_position = Vector3(0.0, 0.05, 6.2)
	hm_mob.velocity = Vector3.ZERO
	hm_mob._knockback_vel = Vector3.ZERO
	hm_mob.stun_timer = 0.0
	hm_mob.knockdown_timer = 0.0
	var dist_t3_before := foxy.global_position.distance_to(hm_mob.global_position)
	Input.action_press("attack")
	await frames(152) # ~2.53s (>= 2.4s)
	check(h_st.charge_tier == 3 and h_st.current_aura_color.is_equal_approx(h_st.hammer_tier3_aura_color), "giữ Hammer 2.4s → Mốc 3 Aura Đỏ (tier=%d)" % h_st.charge_tier)
	Input.action_release("attack")
	await frames(2)
	n = 0
	while state() == "knockup" and n < 90:
		await physics_frame
		n += 1
	await frames(10)
	var dist_t3_delta := foxy.global_position.distance_to(hm_mob.global_position) - dist_t3_before
	var rad_3: float = ku_st.last_hammer_slam_radius
	var stun_3: float = ku_st.last_hammer_slam_stun
	var shake_3: float = foxy.last_screen_shake_intensity
	check(rad_3 > rad_2 and dist_t3_delta > dist_t2_delta, "Knockup_hammer Mốc 3 (Đỏ) phạm vi lớn nhất (%.1fm > %.1fm) và đẩy xa nhất (%.2fm > %.2fm)" % [rad_3, rad_2, dist_t3_delta, dist_t2_delta])
	check(hm_mob.is_knocked_down() and hm_mob.is_stunned() and is_equal_approx(stun_3 - stun_2, 1.0), "Knockup_hammer Mốc 3 (Đỏ) gây ngã và choáng lâu hơn đúng 1s so với Aura Vàng (%.1fs vs %.1fs)" % [stun_3, stun_2])
	check(shake_1 > 0.0 and shake_2 > shake_1 and shake_3 > shake_2, "rung màn hình khi Knockup tăng dần theo mốc 1 < 2 < 3 (%.2f < %.2f < %.2f)" % [shake_1, shake_2, shake_3])

	# Skill_e_hammer: khi đập xuống tạo chuỗi 7 vụ nổ hình tròn tiến về phía trước, càng nổ càng to (cái cuối to gấp 1.5 cái đầu), mỗi cú nổ gây đẩy lùi
	foxy.set_passive(20)
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	hm_mob.global_position = Vector3(0.0, 0.05, 5.8)
	hm_mob.velocity = Vector3.ZERO
	hm_mob._knockback_vel = Vector3.ZERO
	hm_mob.stun_timer = 0.0
	hm_mob.knockdown_timer = 0.0
	var dist_hm_e0 := foxy.global_position.distance_to(hm_mob.global_position)
	await tap("skill_e")
	check(state() == "skill_e" and ap.current_animation == "Skill_e_hammer", "cầm Hammer bấm E → phát Skill_e_hammer (anim=%s)" % ap.current_animation)
	n = 0
	while state() == "skill_e" and n < 90:
		await physics_frame
		n += 1
	var hm_chain: Node3D = foxy.fsm.states.skill_e.last_hammer_chain
	var chain_count := 0
	var radii: Array = []
	var pos_arr: Array = []
	var push_hits := 0
	var max_hm_e_y := hm_mob.global_position.y
	for _i in range(42):
		if is_instance_valid(hm_mob):
			max_hm_e_y = maxf(max_hm_e_y, hm_mob.global_position.y)
		if is_instance_valid(hm_chain):
			chain_count = maxi(chain_count, int(hm_chain.get("spawned_count")))
			var r_arr: Array = hm_chain.get("spawned_radii")
			if r_arr.size() > radii.size():
				radii = r_arr.duplicate()
			var p_arr: Array = hm_chain.get("spawned_positions")
			if p_arr.size() > pos_arr.size():
				pos_arr = p_arr.duplicate()
			push_hits = maxi(push_hits, int(hm_chain.get("total_pushback_hits")))
		await physics_frame
	check(is_instance_valid(hm_chain) and is_equal_approx(float(hm_chain.get("damage_per_explosion")), 49.5) and max_hm_e_y > 0.35, "Skill_e_hammer hất tung quái lên cao (max_y=%.2fm) và gây dmg x1.4 (210)" % max_hm_e_y)
	var dist_hm_e1 := foxy.global_position.distance_to(hm_mob.global_position)
	check(chain_count == 7, "Skill_e_hammer tạo đúng 7 vụ nổ hình tròn tiến về phía trước (count=%d)" % chain_count)
	var growing_ok := radii.size() == 7 and float(radii[6]) > float(radii[3]) and float(radii[3]) > float(radii[0]) and is_equal_approx(float(radii[6]) / float(radii[0]), 1.5)
	check(growing_ok, "7 vụ nổ càng nổ càng to, cái cuối to gấp 1.5 lần cái đầu (r1=%.2fm -> r7=%.2fm, tỉ lệ=%.2f)" % [float(radii[0]) if radii.size() > 0 else 0.0, float(radii[6]) if radii.size() >= 7 else 0.0, (float(radii[6]) / float(radii[0])) if radii.size() >= 7 else 0.0])
	var all_on_line := pos_arr.size() == 7
	for idx_p in range(pos_arr.size()):
		var p_expl: Vector3 = pos_arr[idx_p]
		if absf(p_expl.x - foxy.global_position.x) > 0.02 or p_expl.z <= foxy.global_position.z:
			all_on_line = false
		if idx_p > 0 and p_expl.z <= (pos_arr[idx_p - 1] as Vector3).z:
			all_on_line = false
	check(all_on_line, "cả 7 vụ nổ của Skill_e_hammer đều nằm thẳng hàng trên đúng đường và hướng tấn công")
	check(push_hits >= 1 and dist_hm_e1 > dist_hm_e0 + 2.0 and hm_mob.is_slowed(), "từng vụ nổ gây đẩy lùi quái về phía trước và làm chậm 1s (hits=%d, khoảng cách %.2fm -> %.2fm)" % [push_hits, dist_hm_e0, dist_hm_e1])

	# Hammer_dash (Attack_Dash của Búa): đang Dash_hammer nhấn chuột trái → phát Hammer_dash,
	# đập búa gây sát thương hình tròn tại vị trí búa đập xuống + rung nhẹ + đẩy lùi + làm chậm 1s
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	hm_mob.global_position = Vector3(0.0, 0.05, 8.2)
	hm_mob.velocity = Vector3.ZERO
	hm_mob._knockback_vel = Vector3.ZERO
	hm_mob.stun_timer = 0.0
	hm_mob.knockdown_timer = 0.0
	hm_mob.slow_timer = 0.0
	var hp_hd_0 := hm_mob.hp
	foxy._dash_cd = 0.0
	foxy.last_screen_shake_intensity = 0.0
	await tap("dash")
	check(state() == "dash" and ap.current_animation == "Dash_hammer", "cầm Hammer bấm chuột phải → phát Dash_hammer (anim=%s)" % ap.current_animation)
	await tap("attack")
	check(state() == "attack_dash" and ap.current_animation == "Hammer_dash", "đang Dash_hammer nhấn chuột trái → nối sang Hammer_dash (state=%s, anim=%s)" % [state(), ap.current_animation])
	n = 0
	var min_hd_spd := 999.0
	while state() == "attack_dash" and n < 80:
		min_hd_spd = minf(min_hd_spd, foxy.horizontal_speed())
		await physics_frame
		n += 1
	await frames(8)
	check(min_hd_spd >= 1.5, "Hammer_dash giữ đà lướt tới xuyên suốt lúc đập búa, không bị khựng (min_spd=%.2f)" % min_hd_spd)
	var dist_hd_after := foxy.global_position.distance_to(hm_mob.global_position)
	check(hm_mob.hp < hp_hd_0 and foxy.last_screen_shake_intensity > 0.0 and dist_hd_after > 1.8 and hm_mob.is_slowed(), "Hammer_dash tấn công hình tròn tại vị trí búa đập xuống kèm rung nhẹ (shake=%.2f), đẩy lùi và làm chậm 1s" % foxy.last_screen_shake_intensity)
	hm_mob.queue_free()

	# Kiểm tra các animation riêng còn lại của Búa (Hammer): Run_hammer, Jump_hammer, Fall_hammer, Dash_hammer, Hurt_hammer
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	check(ap.get_animation("Run_hammer").loop_mode == Animation.LOOP_LINEAR, "Run_hammer được bật lặp tự động")
	Input.action_press("right")
	await frames(4)
	check(state() == "move" and ap.current_animation == "Run_hammer", "cầm Hammer di chuyển phát Run_hammer (anim=%s)" % ap.current_animation)
	check(is_equal_approx(ap.get_playing_speed(), 2.88), "Run_hammer bình thường phát với speed = 2.88 (3.6 * 0.8, thực tế: %.2f)" % ap.get_playing_speed())
	Input.action_release("right")
	await frames(6)
	await tap("jump")
	check(state() == "jump" and ap.current_animation == "Jump_hammer", "cầm Hammer nhảy phát Jump_hammer (anim=%s)" % ap.current_animation)
	n = 0
	var saw_fall_hm := false
	while not foxy.is_on_floor() and n < 90:
		if state() == "fall" and ap.current_animation == "Fall_hammer":
			saw_fall_hm = true
		await physics_frame
		n += 1
	check(saw_fall_hm, "cầm Hammer rơi xuống phát Fall_hammer")
	await frames(5)
	await tap("dash")
	check(state() == "dash" and ap.current_animation == "Dash_hammer", "cầm Hammer bấm Dash phát Dash_hammer (anim=%s)" % ap.current_animation)
	n = 0
	while state() == "dash" and n < 60:
		await physics_frame
		n += 1
	await frames(4)
	foxy.hurt_area.take_damage(Vector3.ZERO, 1.0)
	await frames(2)
	check(state() == "hurt" and ap.current_animation == "Hurt_hammer", "cầm Hammer trúng đòn phát Hurt_hammer (anim=%s)" % ap.current_animation)
	foxy.revive()
	await frames(4)

	await _test_gun()

	print("[15] Vệt sáng lướt theo vũ khí (3 món Kiếm / Quạt / Búa, trừ Súng)")
	var trail: WeaponSlashTrail = foxy.weapon_trail
	check(trail != null and trail.top_level, "Foxy3D có WeaponSlashTrail trong không gian thế giới")
	for w in [Foxy3D.WEAPON_SWORD, Foxy3D.WEAPON_FAN, Foxy3D.WEAPON_HAMMER]:
		await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
		foxy.switch_weapon(w)
		trail.clear_trail()
		var before_samples := trail.total_samples_recorded
		var saw_mesh := false
		await tap("attack")
		n = 0
		while state() == "attack" and n < 80:
			if trail.mesh != null and trail.mesh.get_surface_count() > 0:
				saw_mesh = true
			await physics_frame
			n += 1
		check(trail.total_samples_recorded > before_samples and saw_mesh, "vũ khí %s khi tấn công tạo vệt sáng slash (samples=%d)" % [String(w), trail.total_samples_recorded - before_samples])

	# Đợi vệt sáng tắt hết rồi kiểm tra Súng không phát vệt
	await frames(25)
	check(trail.get_active_point_count() == 0, "hết đòn tấn công vệt sáng tự mờ hết")
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	foxy.switch_weapon(Foxy3D.WEAPON_GUN)
	trail.clear_trail()
	var gun_before := trail.total_samples_recorded
	var gun_emitted := false
	await tap("attack")
	n = 0
	while state() == "attack" and n < 60:
		if trail.is_emitting() or (trail.mesh != null and trail.mesh.get_surface_count() > 0):
			gun_emitted = true
		await physics_frame
		n += 1
	check(not gun_emitted and trail.total_samples_recorded == gun_before, "Súng (Gun) không phát vệt sáng vũ khí")

	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)

	print("[16] Hiệu ứng gió tự nhiên (Quạt / Lốc Xoáy) và hiệu ứng Lướt (DashVFX)")
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	foxy.switch_weapon(Foxy3D.WEAPON_FAN)
	var nat_wave := foxy.spawn_fan_wind_wave(true)
	var arc0 := nat_wave.get_node_or_null("WindVisualRoot/WindArc_0") as MeshInstance3D
	check(arc0 != null and arc0.mesh is ArrayMesh and arc0.material_override is ShaderMaterial, "FanWindWave dùng mặt cong ArrayMesh + ShaderMaterial gió tự nhiên (không dùng BoxMesh)")
	nat_wave.queue_free()

	var nat_torn := foxy.spawn_fan_tornado()
	var inner_f := nat_torn.get_node_or_null("VortexPivot/InnerVortexFunnel") as MeshInstance3D
	var outer_f := nat_torn.get_node_or_null("VortexPivot/OuterVortexFunnel") as MeshInstance3D
	var rib_grp := nat_torn.get_node_or_null("VortexPivot/HelicalWindRibbons")
	var g_ring := nat_torn.get_node_or_null("GroundRangeRing") as MeshInstance3D
	check(inner_f != null and inner_f.mesh is ArrayMesh and outer_f != null and outer_f.mesh is ArrayMesh, "FanTornado có phễu xoắn kép ArrayMesh mượt")
	check(rib_grp != null and rib_grp.get_child_count() == 6, "FanTornado có 6 dải lụa xoắn ốc 3D (%d)" % (rib_grp.get_child_count() if rib_grp != null else 0))
	check(g_ring != null and g_ring.material_override is ShaderMaterial, "FanTornado có vòng gió hút mặt đất dùng shader xoáy")
	nat_torn.queue_free()

	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	foxy._dash_cd = 0.0
	var dash_st = foxy.fsm.states.dash
	var dash_count_0: int = dash_st.dash_vfx_count
	await tap("dash")
	var dvfx: Node3D = dash_st.last_dash_vfx
	var dvfx_valid := is_instance_valid(dvfx)
	var has_cone := dvfx_valid and dvfx.get_node_or_null("DashSlipstream/AirSlipstreamCone") != null
	var has_ring := dvfx_valid and dvfx.get_node_or_null("DashLaunchBurst/AirBreakRing") != null
	check(dash_st.dash_vfx_count > dash_count_0 and dvfx_valid and has_cone and has_ring, "Dash tạo hiệu ứng DashVFX gồm vòng xung kích khởi động + nón khí rẽ gió + dải tốc độ")
	await frames(40)
	check(not is_instance_valid(dvfx), "DashVFX tự mờ và dọn dẹp sạch sau khi lướt xong")

	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	await frames(2)

	print("[17] Hiệu ứng nứt lún đất (Hold Búa 3 mốc) và khe nứt lan nổ cao trúng mục tiêu bay thấp (E Búa)")
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
	foxy.hammer_knockup_slam(4.2, 9.5, 0.0, false, Color(0.20, 0.95, 0.42), 1)
	var cr1 := foxy.last_hammer_crater
	var c1_decal := cr1.get_node_or_null("CraterDecal") as MeshInstance3D if is_instance_valid(cr1) else null
	var c1_slabs: int = int(cr1.get("slabs_count")) if is_instance_valid(cr1) else 0
	var c1_lava: float = float(cr1.get("lava_amount")) if is_instance_valid(cr1) else -1.0
	if is_instance_valid(cr1):
		cr1.queue_free()

	foxy.hammer_knockup_slam(5.6, 13.5, 1.5, false, Color(1.0, 0.85, 0.16), 2)
	var cr2 := foxy.last_hammer_crater
	var c2_slabs: int = int(cr2.get("slabs_count")) if is_instance_valid(cr2) else 0
	var c2_lava: float = float(cr2.get("lava_amount")) if is_instance_valid(cr2) else -1.0
	if is_instance_valid(cr2):
		cr2.queue_free()

	foxy.hammer_knockup_slam(7.5, 22.0, 2.5, true, Color(1.0, 0.20, 0.18), 3)
	var cr3 := foxy.last_hammer_crater
	var c3_slabs: int = int(cr3.get("slabs_count")) if is_instance_valid(cr3) else 0
	var c3_lava: float = float(cr3.get("lava_amount")) if is_instance_valid(cr3) else -1.0
	if is_instance_valid(cr3):
		cr3.queue_free()

	check(c1_decal != null and c1_decal.material_override is ShaderMaterial, "Hammer Knockup tạo hố nứt lún mặt đất dùng ShaderMaterial")
	check(c1_slabs < c2_slabs and c2_slabs < c3_slabs and c1_lava < c2_lava and c2_lava < c3_lava and c3_lava >= 0.9, "Hố nứt lún tăng dần theo Mốc 1 -> 2 -> 3 và Mốc 3 có dung nham đỏ (slabs=%d/%d/%d, lava=%.2f/%.2f/%.2f)" % [c1_slabs, c2_slabs, c3_slabs, c1_lava, c2_lava, c3_lava])

	# E Búa: khe nứt lan lên phía trước + cột nổ cao trúng quái bay thấp ở y = 2.8m
	var fly_mob := LowPolyMob.new()
	fly_mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(fly_mob)
	fly_mob.max_hp = 2000.0
	fly_mob.hp = 2000.0
	fly_mob.gravity = 0.0
	fly_mob.speed = 0.0
	fly_mob.global_position = Vector3(0.0, 2.8, -1.6 - 1.45 * 2.0 + 2.05) # đúng vị trí vụ nổ #3 về phía -Z, bay cao 2.8m
	var fly_hp0 := fly_mob.hp
	var hm_e := foxy.spawn_hammer_shockwave_chain(7, 1.6, 1.45, 0.06, 1.6, 1.5, 13.5, Vector3.FORWARD)
	var fissure_n := hm_e.get_node_or_null("ForwardFissureLine") as MeshInstance3D
	var blast1_plume := hm_e.get_node_or_null("CircularBlast_1/OuterEruptionPlume") as MeshInstance3D
	var has_fissure := fissure_n != null and fissure_n.material_override is ShaderMaterial
	var has_plume := blast1_plume != null and blast1_plume.mesh is ArrayMesh
	for _i in range(36):
		await physics_frame
	check(has_fissure and has_plume, "Skill_e_hammer tạo khe nứt dung nham lan phía trước và cột nổ phun cao")
	check(is_instance_valid(fly_mob) and fly_mob.hp < fly_hp0 and float(hm_e.get("last_eruption_height")) >= 5.5, "Cột nổ cao của Skill_e_hammer đánh trúng đối tượng bay thấp trên không (y=2.8m, hp %.1f -> %.1f, max_h=%.1fm)" % [fly_hp0, fly_mob.hp if is_instance_valid(fly_mob) else 0.0, float(hm_e.get("last_eruption_height"))])
	if is_instance_valid(fly_mob):
		fly_mob.queue_free()
	if is_instance_valid(hm_e):
		hm_e.queue_free()

	print("[18] Hold đứng yên không lướt tới địch, buông Búa nhảy parabol & vùng phát hiện Skill E >= 3x")
	foxy.set_passive(20)
	# 18a. Hold không lướt tới địch dù có quái ngay trong vòng ưu tiên (3.2m)
	foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	var stay_mob := _make_mob(Vector3(3.2, 0.05, 4.0), 1200.0)
	stay_mob.speed = 0.0
	var hold_start_pos := foxy.global_position
	Input.action_press("attack")
	await frames(40) # qua ngưỡng mouse_hold_threshold và vào Mốc 1 Hold_hammer
	var hold_moved := Vector2(foxy.global_position.x - hold_start_pos.x, foxy.global_position.z - hold_start_pos.z).length()
	check(state() == "hold" and ap.current_animation == "Hold_hammer" and hold_moved < 0.05, "Hold_hammer đứng yên tại chỗ, không tự lướt tới địch gần (dịch %.3fm)" % hold_moved)

	# 18b. Buông Hold_hammer → nhảy quỹ đạo parabol tới quái gần nhất trong phạm vi và đập trúng
	stay_mob.queue_free()
	Input.action_release("attack")
	await frames(2)
	n = 0
	while state() == "knockup" and n < 90:
		await physics_frame
		n += 1
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.FORWARD)
	var start_18b := foxy.global_position
	var leap_mob := _make_mob(Vector3(5.8, 0.05, 4.0), 1200.0) # cách 5.8m về +X, chuột trỏ tới vị trí quái
	leap_mob.speed = 0.0
	var leap_hp0 := leap_mob.hp
	var cam_18b := foxy.get_viewport().get_camera_3d()
	if cam_18b != null:
		foxy._test_mouse_pos_override = cam_18b.unproject_position(Vector3(leap_mob.global_position.x, foxy.global_position.y, leap_mob.global_position.z))
		foxy._has_mouse_aim = true
	Input.action_press("attack")
	await frames(40)
	var hold_pos_pre_release := foxy.global_position
	var hold_shift := Vector2(hold_pos_pre_release.x - start_18b.x, hold_pos_pre_release.z - start_18b.z).length()
	Input.action_release("attack")
	await frames(2)
	var ku_leap_st = foxy.fsm.states.knockup
	var peak_leap_y := foxy.global_position.y
	var slam_foxy_pos := foxy.global_position
	var captured_slam := false
	n = 0
	while state() == "knockup" and n < 90:
		peak_leap_y = maxf(peak_leap_y, foxy.global_position.y)
		if ku_leap_st._struck and not captured_slam:
			captured_slam = true
			slam_foxy_pos = foxy.global_position
		await physics_frame
		n += 1
	await frames(6)
	foxy._test_mouse_pos_override = Vector2(-1.0, -1.0)
	foxy._has_mouse_aim = false
	var horiz_to_leap_mob := Vector2(leap_mob.global_position.x - slam_foxy_pos.x, leap_mob.global_position.z - slam_foxy_pos.z).length()
	check(hold_shift < 0.05 and ku_leap_st.last_hammer_leap_target == null, "Hold_hammer đứng yên trước khi thả (%.3fm) và Knockup_hammer aim theo chuột, không auto-aim quái" % hold_shift)
	check(peak_leap_y > 1.35 and captured_slam and slam_foxy_pos.y < 0.25 and slam_foxy_pos.x > 3.8, "buông Hold_hammer nhảy lên theo đường parabol (đỉnh y=%.2fm) và đáp xuống vị trí chuột (x=%.2fm, y=%.2fm)" % [peak_leap_y, slam_foxy_pos.x, slam_foxy_pos.y])
	check(leap_mob.hp < leap_hp0 and horiz_to_leap_mob < 4.5, "sau cú nhảy parabol tới vị trí chuột đập búa trúng đích (hp %.1f -> %.1f, cách khi đáp %.2fm)" % [leap_hp0, leap_mob.hp, horiz_to_leap_mob])
	leap_mob.queue_free()

	# 18c. Skill E của Quạt và Búa phát hiện mục tiêu rộng >= 3 lần phạm vi đánh thường (~15m vs 4.5m)
	var sk_e_st = foxy.fsm.states.skill_e
	check(foxy.skill_e_detect_radius >= foxy.melee_priority_radius * 3.0, "bán kính phát hiện Skill E >= 3 lần vòng đánh thường (%.1fm vs %.1fm)" % [foxy.skill_e_detect_radius, foxy.melee_priority_radius])

	# Quạt E ở cự ly 12.8m (~2.84x phạm vi đánh thường) bên trái -X ở vùng thoáng (z=6.0) trong khi Foxy quay +Z
	foxy.set_passive(20)
	foxy.switch_weapon(Foxy3D.WEAPON_FAN)
	await reset_at(Vector3(0.0, 0.0, 6.0), Vector3.BACK)
	var far_fan_mob := _make_mob(Vector3(-12.8, 0.05, 6.0), 1200.0)
	far_fan_mob.speed = 0.0
	await tap("skill_e")
	check(sk_e_st.last_skill_target == far_fan_mob and foxy.forward().x < -0.95, "Skill_e_fan phát hiện quái ở xa 12.8m và tự quay mặt về mục tiêu (fx=%.2f)" % foxy.forward().x)
	n = 0
	while state() == "skill_e" and n < 90:
		await physics_frame
		n += 1
	var e_fan_t: Node3D = sk_e_st.last_tornado
	var tornado_target_x := (e_fan_t.get("target_position") as Vector3).x if e_fan_t != null and is_instance_valid(e_fan_t) else 0.0
	check(e_fan_t != null and is_instance_valid(e_fan_t) and tornado_target_x <= -11.5, "Lốc Xoáy Skill_e_fan phóng vươn tới mục tiêu ở xa (target_x=%.2fm)" % tornado_target_x)
	if is_instance_valid(e_fan_t):
		e_fan_t.queue_free()
	far_fan_mob.queue_free()

	# Búa E ở cự ly 12.8m bên phải +X trong khi Foxy quay +Z
	foxy.set_passive(20)
	foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	var far_hm_mob := _make_mob(Vector3(12.8, 0.05, 4.0), 5000.0)
	far_hm_mob.speed = 0.0
	var far_hm_hp0 := far_hm_mob.hp
	await tap("skill_e")
	check(sk_e_st.last_skill_target == far_hm_mob and foxy.forward().x > 0.95, "Skill_e_hammer phát hiện quái ở xa 12.8m và tự quay mặt về mục tiêu (fx=%.2f)" % foxy.forward().x)
	n = 0
	while state() == "skill_e" and n < 90:
		await physics_frame
		n += 1
	for _i in range(42):
		await physics_frame
	check(far_hm_mob.hp < far_hm_hp0, "Chuỗi nổ Skill_e_hammer lan tới đánh trúng quái phát hiện ở 12.8m (hp %.1f -> %.1f)" % [far_hm_hp0, far_hm_mob.hp])
	if is_instance_valid(sk_e_st.last_hammer_chain):
		sk_e_st.last_hammer_chain.queue_free()
	far_hm_mob.queue_free()

	print("[19] Attack_hammer2 nhanh dứt khoát + VFX đập búa đẹp & Hold Ki Aura kiểu Songoku 3 mốc")
	foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	foxy.last_hammer_impact_vfx = null
	var atk_st2 = foxy.fsm.states.attack
	await tap("attack")
	n = 0
	var atk2_frames := 0
	var atk2_min_spd := 99.0
	var atk2_max_spd := 0.0
	var atk2_monotonic := true
	var atk2_last_pos := -1.0
	var triggered_atk2 := false
	while state() == "attack" and n < 240:
		if atk_st2.combo_index == 0 and not atk_st2._queued and atk_st2._elapsed / maxf(atk_st2._duration, 0.01) > 0.45:
			await tap("attack")
		elif atk_st2.combo_index == 1:
			triggered_atk2 = true
			atk2_frames += 1
			var spd_now := absf(ap.get_playing_speed())
			atk2_min_spd = minf(atk2_min_spd, spd_now)
			atk2_max_spd = maxf(atk2_max_spd, spd_now)
			var cur_pos := ap.current_animation_position
			if cur_pos + 0.002 < atk2_last_pos:
				atk2_monotonic = false
			atk2_last_pos = cur_pos
			await physics_frame
		else:
			await physics_frame
		n += 1
	var atk2_duration := float(atk2_frames) / 60.0
	check(triggered_atk2 and atk2_monotonic and atk2_duration < 0.85 and atk2_max_spd > atk2_min_spd, "Attack_hammer2 mượt mà không tua lại, nâng & đập nhanh dứt khoát (%.2fs, speed %.2f..%.2f)" % [atk2_duration, atk2_min_spd, atk2_max_spd])
	var imp_vfx := foxy.last_hammer_impact_vfx
	var has_imp_parts := imp_vfx != null and is_instance_valid(imp_vfx) and imp_vfx.get_node_or_null("ImpactCraterDecal") != null and imp_vfx.get_node_or_null("ShockwaveRing") != null and imp_vfx.get_node_or_null("ImpactCrown") != null
	check(has_imp_parts, "Attack_hammer2 đập xuống tạo vùng hiệu ứng mới (nứt chấn động + vòng sóng xung kích + vành khí 3D)")
	if is_instance_valid(imp_vfx):
		imp_vfx.queue_free()

	# Hold_hammer: Ki Aura kiểu Songoku tăng nhẹ uy lực qua Mốc 1 (0.5s) -> Mốc 2 (1.2s) -> Mốc 3 (2.4s) (gọn gàng, không bùng nổ quá mức)
	var h_ki = foxy.fsm.states.hold
	check(is_equal_approx(h_ki.hammer_tier1_time, 0.5) and is_equal_approx(h_ki.hammer_tier2_time, 1.2) and is_equal_approx(h_ki.hammer_tier3_time, 2.4), "thời gian các mốc Hold Búa = 0.5s / 1.2s / 2.4s (thực tế: %.1f / %.1f / %.1f)" % [h_ki.hammer_tier1_time, h_ki.hammer_tier2_time, h_ki.hammer_tier3_time])

	# Kiểm tra VFX Búa dùng khối khí 3D ("volume") màu cam-đồng riêng biệt so với vệt Kiếm ("ribbon")
	var hm_cfg: Dictionary = foxy.weapon_trail.weapon_configs.get(&"Hammer", {})
	var sw_cfg: Dictionary = foxy.weapon_trail.weapon_configs.get(&"Sword", {})
	check(hm_cfg.get("style", &"") == &"volume" and sw_cfg.get("style", &"") == &"ribbon" and not (hm_cfg.get("color", Color.WHITE) as Color).is_equal_approx(sw_cfg.get("color", Color.WHITE) as Color), "VFX Búa dùng khối khí 3D (volume) khác hẳn vệt Kiếm (ribbon) và đổi sắc màu riêng")

	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	foxy.set_passive(20)
	Input.action_press("attack")
	await frames(38) # Mốc 1 (0.5s)
	var ki_node: Node3D = h_ki.aura_node
	var has_ki_parts := ki_node != null and ki_node.get_node_or_null("KiInnerFlameShell") != null and ki_node.get_node_or_null("KiFlameWisps") != null and ki_node.get_node_or_null("AuraRing") != null
	var shell_node := ki_node.get_node_or_null("KiInnerFlameShell") as MeshInstance3D if ki_node != null else null
	var scale_t1 := shell_node.scale.x if shell_node != null else 0.0
	await frames(42) # Tổng ~1.33s -> Mốc 2 (1.2s)
	var scale_t2 := shell_node.scale.x if shell_node != null else 0.0
	var tier2_ok: bool = h_ki.charge_tier == 2
	Input.action_release("attack")
	await frames(2)
	var trail_override_col: Color = foxy.weapon_trail._override_color
	var trail_override_on: bool = foxy.weapon_trail._override_active
	check(trail_override_on and trail_override_col.is_equal_approx(h_ki.hammer_tier2_aura_color), "khi buông Hold ở Mốc 2, khối khí của Búa mang đúng màu Vàng của Mốc 2")
	n = 0
	while state() == "knockup" and n < 90:
		await physics_frame
		n += 1
	var cr_t2: Node3D = foxy.last_hammer_crater
	var crown_t2 := cr_t2.get_node_or_null("TierBlastCrown") as MeshInstance3D if is_instance_valid(cr_t2) else null
	var crater_col_ok := false
	if is_instance_valid(cr_t2):
		var c_decal := cr_t2.get_node_or_null("CraterDecal") as MeshInstance3D
		if c_decal != null and c_decal.material_override is ShaderMaterial:
			var gc: Color = (c_decal.material_override as ShaderMaterial).get_shader_parameter("glow_color")
			crater_col_ok = gc.is_equal_approx(h_ki.hammer_tier2_aura_color) and crown_t2 != null
		cr_t2.queue_free()
	check(crater_col_ok, "VFX va chạm khi thả Hold Mốc 2 (nứt đất + vòng sóng + vành khí 3D) mang đúng màu Vàng của Mốc 2")

	# Kiểm tra Mốc 3 (2.4s)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	foxy.set_passive(20)
	Input.action_press("attack")
	await frames(152) # ~2.53s -> Mốc 3 (2.4s)
	var ki_node3: Node3D = h_ki.aura_node
	var shell_node3 := ki_node3.get_node_or_null("KiInnerFlameShell") as MeshInstance3D if ki_node3 != null else null
	var scale_t3 := shell_node3.scale.x if shell_node3 != null else 0.0
	check(has_ki_parts, "Hold_hammer dùng Goku Ki Aura gồm vỏ lửa khí shader + dải lửa đứng + vòng áp suất chân")
	check(tier2_ok and h_ki.charge_tier == 3 and scale_t1 > 0.9 and scale_t2 > scale_t1 and scale_t3 > scale_t2 and scale_t3 <= 1.45, "Ki Aura tăng uy lực vừa phải, gọn gàng qua từng mốc (t1=%.2f < t2=%.2f < t3=%.2f)" % [scale_t1, scale_t2, scale_t3])
	Input.action_release("attack")
	await frames(2)
	check(foxy.weapon_trail._override_active and foxy.weapon_trail._override_color.is_equal_approx(h_ki.hammer_tier3_aura_color), "khi buông Hold ở Mốc 3, khối khí của Búa mang đúng màu Đỏ của Mốc 3")
	n = 0
	while state() == "knockup" and n < 90:
		await physics_frame
		n += 1
	if is_instance_valid(foxy.last_hammer_crater):
		foxy.last_hammer_crater.queue_free()
	check(not foxy.weapon_trail._override_active, "thoát Knockup_hammer tự khôi phục màu khối khí mặc định của Búa")

	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	await frames(2)

	print("[20] Hold Kiếm X-glint + Getsuga Wave + tăng tầm phát hiện + ZZZ chạy 0.8x / sau Dash 1.1x (cả 4 vũ khí)")
	foxy.set_passive(20)
	# 20a & 20b: Sword Hold phát dấu X lóa sáng, buông ra animation Knockup nhanh hơn, tự khóa mục tiêu ở tầm Skill E Quạt (16.2m) và chém ra Getsuga Wave
	await reset_at(Vector3(0.0, 0.0, 6.0), Vector3.BACK) # quay +Z, quái ở -X cách 16.2m (vùng thoáng, trong tầm E Quạt 18.5m)
	var getsuga_mob := _make_mob(Vector3(-16.2, 0.05, 6.0), 1500.0)
	getsuga_mob.speed = 0.0
	var g_hp0 := getsuga_mob.hp
	var hold_s = foxy.fsm.states.hold
	var ku_s = foxy.fsm.states.knockup
	check(ku_s.animation_speed >= 2.2, "tốc độ animation Knockup Kiếm được tăng nhanh (>= 2.2, thực tế: %.2f)" % ku_s.animation_speed)
	var cam_20a := foxy.get_viewport().get_camera_3d()
	Input.action_press("attack")
	await frames(66) # ~1.1s -> đã nạp Hold Kiếm
	if cam_20a != null:
		foxy._test_mouse_pos_override = cam_20a.unproject_position(Vector3(-4.0, foxy.global_position.y + 0.9, getsuga_mob.global_position.z))
		foxy._has_mouse_aim = true
	var cross_node: Node3D = hold_s.sword_cross_node
	var has_cross_parts := cross_node != null and is_instance_valid(cross_node) and cross_node.get_node_or_null("SwordCrossFlare") != null and cross_node.get_node_or_null("SwordCrossLight") != null
	var tip_dist := cross_node.global_position.distance_to(foxy.get_sword_tip_world_position()) if has_cross_parts else 999.0
	check(state() == "hold" and hold_s.is_charged and has_cross_parts and tip_dist < 0.08, "Hold Kiếm hiện tia lóa sáng dấu X ở mũi kiếm (has_parts=%s, dist=%.3f)" % [str(has_cross_parts), tip_dist])
	Input.action_release("attack")
	await frames(2)
	check(state() == "knockup" and foxy.last_sword_knockup_target == null and foxy.forward().x < -0.95, "buông Hold Kiếm không auto-aim mà quay mặt theo hướng chuột (fx=%.2f)" % foxy.forward().x)
	var saw_getsuga := false
	n = 0
	while state() == "knockup" and n < 50:
		if foxy.last_getsuga_wave != null and is_instance_valid(foxy.last_getsuga_wave):
			saw_getsuga = true
		await physics_frame
		n += 1
	check(saw_getsuga and foxy.last_getsuga_wave != null, "buông Hold Kiếm chém ra luồng kiếm khí Getsuga Tenshou")
	for _i in range(42):
		await physics_frame
	foxy._test_mouse_pos_override = Vector2(-1.0, -1.0)
	foxy._has_mouse_aim = false
	check(getsuga_mob.hp < g_hp0, "luồng kiếm khí Getsuga bay thẳng theo hướng chuột trúng quái ở cự ly 16.2m (hp %.1f -> %.1f)" % [g_hp0, getsuga_mob.hp])
	if is_instance_valid(foxy.last_getsuga_wave):
		foxy.last_getsuga_wave.queue_free()
	getsuga_mob.queue_free()

	# 20c: Tăng tầm phát hiện Fan E (>= 18.5m) và Hammer Hold-leap (>= 13.0m)
	check(foxy.skill_e_detect_radius >= 18.5 and foxy.hammer_knockup_leap_range >= 13.0, "tăng tầm phát hiện E Quạt (%.1fm) và tầm nhảy Hold Búa (%.1fm)" % [foxy.skill_e_detect_radius, foxy.hammer_knockup_leap_range])
	foxy.switch_weapon(Foxy3D.WEAPON_FAN)
	foxy.set_passive(20)
	await reset_at(Vector3(0.0, 0.0, 6.0), Vector3.BACK)
	var extra_fan_mob := _make_mob(Vector3(-17.0, 0.05, 6.0), 1200.0)
	extra_fan_mob.speed = 0.0
	await tap("skill_e")
	check(foxy.fsm.states.skill_e.last_skill_target == extra_fan_mob, "E Quạt phát hiện mục tiêu ở tầm xa mới 17.0m")
	n = 0
	while state() == "skill_e" and n < 90:
		await physics_frame
		n += 1
	if is_instance_valid(foxy.fsm.states.skill_e.last_tornado):
		foxy.fsm.states.skill_e.last_tornado.queue_free()
	extra_fan_mob.queue_free()

	foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
	foxy.set_passive(20)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	var far_leap_mob := _make_mob(Vector3(11.2, 0.05, 4.0), 1500.0)
	far_leap_mob.speed = 0.0
	var far_leap_hp0 := far_leap_mob.hp
	var cam_20c := foxy.get_viewport().get_camera_3d()
	if cam_20c != null:
		foxy._test_mouse_pos_override = cam_20c.unproject_position(Vector3(far_leap_mob.global_position.x, foxy.global_position.y, far_leap_mob.global_position.z))
		foxy._has_mouse_aim = true
	Input.action_press("attack")
	await frames(38)
	Input.action_release("attack")
	await frames(2)
	check(ku_s.last_hammer_leap_target == null and foxy.forward().x > 0.95, "Hold Búa aim theo hướng chuột ở cự ly xa 11.2m (không auto-aim)")
	n = 0
	while state() == "knockup" and n < 90:
		await physics_frame
		n += 1
	await frames(4)
	foxy._test_mouse_pos_override = Vector2(-1.0, -1.0)
	foxy._has_mouse_aim = false
	check(far_leap_mob.hp < far_leap_hp0, "nhảy bổ Búa tới vị trí chuột ở cự ly 11.2m đập trúng mục tiêu (hp %.1f -> %.1f)" % [far_leap_hp0, far_leap_mob.hp])
	if is_instance_valid(foxy.last_hammer_crater):
		foxy.last_hammer_crater.queue_free()
	far_leap_mob.queue_free()

	# 20c-extra: Trong lúc đang Hold cả 4 vũ khí đều xoay mặt theo hướng chuột
	var cam_hold_rot := foxy.get_viewport().get_camera_3d()
	for hw in [Foxy3D.WEAPON_SWORD, Foxy3D.WEAPON_FAN, Foxy3D.WEAPON_GUN, Foxy3D.WEAPON_HAMMER]:
		foxy.switch_weapon(hw)
		foxy.set_passive(20)
		await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
		if cam_hold_rot != null:
			foxy._test_mouse_pos_override = cam_hold_rot.unproject_position(Vector3(4.0, foxy.global_position.y + 0.9, 4.0))
			foxy._has_mouse_aim = true
		var hold_action := "skill_e" if hw == Foxy3D.WEAPON_GUN else "attack"
		Input.action_press(hold_action)
		await frames(40)
		var st_mid := state()
		var fx_right := foxy.forward().x
		var rot_ok := st_mid == "hold" and fx_right > 0.9
		if cam_hold_rot != null and rot_ok:
			foxy._test_mouse_pos_override = cam_hold_rot.unproject_position(Vector3(-4.0, foxy.global_position.y + 0.9, 4.0))
			await frames(36)
			rot_ok = foxy.forward().x < -0.9
		var fx_left := foxy.forward().x
		Input.action_release(hold_action)
		n = 0
		while state() != "idle" and n < 90:
			await physics_frame
			n += 1
		foxy._test_mouse_pos_override = Vector2(-1.0, -1.0)
		foxy._has_mouse_aim = false
		check(rot_ok, "Lúc đang Hold (%s) xoay mặt theo chuột liên tục (st=%s, fx_r=%.2f, fx_l=%.2f)" % [String(hw), st_mid, fx_right, fx_left])

	# 20d: ZZZ normal 0.8x vs post-Dash 1.1x -> thả phím dừng hẳn reset về 0.8x cho cả 4 vũ khí
	var zzz_specs := [
		[Foxy3D.WEAPON_SWORD, 5.4, 9.0],
		[Foxy3D.WEAPON_FAN, 6.48, 11.7],
		[Foxy3D.WEAPON_HAMMER, 2.88 / 0.8, 9.0],
		[Foxy3D.WEAPON_GUN, 5.4, 9.0],
	]
	for spec in zzz_specs:
		var w: StringName = spec[0]
		var base_anim_spd: float = float(spec[1])
		var base_mv_spd: float = float(spec[2])
		foxy.switch_weapon(w)
		await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
		foxy._dash_cd = 0.0
		# Bình thường: 0.8x
		Input.action_press("right")
		await frames(16)
		var norm_anim := absf(ap.get_playing_speed())
		var norm_vx := foxy.velocity.x
		check(not foxy.is_sprinting and is_equal_approx(norm_anim, base_anim_spd * 0.8) and is_equal_approx(foxy.movement_speed, base_mv_spd * 0.8), "%s bình thường: speed=%.2f (0.8x), anim=%.3f" % [w, foxy.movement_speed, norm_anim])
		# Bấm Dash ngay khi đang giữ hướng chạy -> sau Dash chuyển sang chạy nhanh 1.1x
		foxy._dash_cd = 0.0
		await tap("dash")
		n = 0
		while state() == "dash" and n < 50:
			await physics_frame
			n += 1
		await frames(14)
		var sprint_anim := absf(ap.get_playing_speed())
		var sprint_vx := foxy.velocity.x
		check(state() == "move" and foxy.is_sprinting and is_equal_approx(sprint_anim, base_anim_spd * 1.1) and sprint_vx > norm_vx + 1.8, "%s sau Dash giữ phím → chạy nhanh 1.1x (anim %.3f -> %.3f, vx %.2f -> %.2f)" % [w, norm_anim, sprint_anim, norm_vx, sprint_vx])
		# Thả phím di chuyển ra đứng yên -> bắt đầu chạy lại sẽ chậm 0.8x như cũ
		Input.action_release("right")
		await frames(18)
		check(state() == "idle" and not foxy.is_sprinting, "%s thả phím đứng yên tắt sprint" % w)
		Input.action_press("right")
		await frames(12)
		var reset_anim := absf(ap.get_playing_speed())
		check(not foxy.is_sprinting and is_equal_approx(reset_anim, base_anim_spd * 0.8), "%s di chuyển lại sau khi đứng yên trở về 0.8x (anim=%.3f)" % [w, reset_anim])
		Input.action_release("right")

	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	await frames(2)

	await _test_passive_stack()
	await _test_stamina_genshin()

	release_all()
	print("\nKẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	scene.free()
	quit(1 if failures.size() > 0 else 0)


## Ngắt chiêu bằng lướt / nhảy; chém lướt chưa mở khóa
func _test_cancel() -> void:
	var atk = foxy.fsm.states.attack
	foxy.dash_attack_unlocked = false
	# Chưa mở khóa chém lướt: đang lướt bấm chém → vẫn lướt, hết lướt ra đòn chém thường (đòn 1)
	await reset_at(Vector3(0, 0, 0.2), Vector3.FORWARD)
	foxy._dash_cd = 0.0
	await tap("dash")
	await tap("attack")
	check(state() == "dash", "chém lướt chưa mở khóa: đang lướt bấm chém vẫn lướt (state=%s)" % state())
	var n := 0
	while state() == "dash" and n < 40:
		await physics_frame
		n += 1
	check(state() == "attack" and atk.combo_index == 0, "hết lướt ra đòn chém thường đòn 1 (state=%s)" % state())
	await frames(60)
	# Kiếm: lướt ngắt ngay đầu đòn
	await reset_at(Vector3(0, 0, 0.2), Vector3.FORWARD)
	foxy._dash_cd = 0.0
	await tap("attack")
	check(state() == "attack", "bấm chém → attack")
	await tap("dash")
	check(state() == "dash", "kiếm: đang chém bấm lướt → ngắt sang lướt ngay (state=%s)" % state())
	var dash_held_end := false
	for _df in range(20):
		if state() != "dash":
			break
		if ap.current_animation == "Dash" and is_equal_approx(ap.get_playing_speed(), 0.0):
			dash_held_end = true
		await physics_frame
	check(dash_held_end, "Dash tới frame cuối trong ~1/10 đầu và giữ pose cuối ở 9/10 còn lại")
	await frames(20)
	# Soft-lock an toàn nếu mục tiêu cũ đã bị free giữa combo
	var temp_target := Node3D.new()
	scene.add_child(temp_target)
	temp_target.free()
	var found_after_free := foxy.find_melee_target(Vector3.ZERO, temp_target)
	check(found_after_free == null or is_instance_valid(found_after_free), "find_melee_target an toàn khi keep đã bị free")
	# Kiếm: nhảy ngắt trước vùng sát thương
	await reset_at(Vector3(0, 0, 0.2), Vector3.FORWARD)
	await tap("attack")
	await tap("jump")
	check(state() == "jump", "kiếm: nhảy ngắt đầu đòn (state=%s)" % state())
	await frames(70)
	# Kiếm: bấm nhảy lúc đang quét → giữ lệnh, quét xong mới nhảy
	await reset_at(Vector3(0, 0, 0.2), Vector3.FORWARD)
	await tap("attack")
	n = 0
	while state() == "attack" and atk._t() < atk._timing.y and n < 60:
		await physics_frame
		n += 1
	Input.action_press("jump")
	await frames(1)
	Input.action_release("jump")
	var still: bool = state() == "attack"
	n = 0
	while state() == "attack" and n < 40:
		await physics_frame
		n += 1
	check(still and state() == "jump" and n > 0, "kiếm: bấm nhảy lúc đang quét → quét xong mới nhảy (đợi %d khung)" % n)
	await frames(70)
	# Combo sau khi ngắt về đòn 1
	await reset_at(Vector3(0, 0, 0.2), Vector3.FORWARD)
	foxy._dash_cd = 0.0
	await tap("attack")
	await frames(14)
	await tap("attack")
	n = 0
	while atk.combo_index == 0 and state() == "attack" and n < 40:
		await physics_frame
		n += 1
	await tap("dash")
	await frames(25)
	await tap("attack")
	check(state() == "attack" and atk.combo_index == 0, "ngắt bằng lướt rồi chém lại → combo về đòn 1 (combo=%d)" % atk.combo_index)
	await frames(60)
	# Búa: chỉ ngắt được sau khi đập xong
	foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
	await reset_at(Vector3(0, 0, 0.2), Vector3.FORWARD)
	foxy._dash_cd = 0.0
	await tap("attack")
	await tap("dash")
	var hammer_held: bool = state() == "attack" and atk._t() < atk._timing.z
	n = 0
	while state() == "attack" and n < 90:
		await physics_frame
		n += 1
	check(hammer_held and state() == "dash", "búa: bấm lướt đầu đòn không ngắt, đập xong mới lướt (state=%s)" % state())
	await frames(40)
	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	await frames(10)


func _make_mob(pos: Vector3, hp_val: float = 600.0) -> LowPolyMob:
	var mob := LowPolyMob.new()
	mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(mob)
	mob.speed = 0.0
	mob.hp = hp_val
	mob.max_hp = hp_val
	mob.global_position = pos
	return mob


func _count_bullets() -> int:
	var c := 0
	for n in get_nodes_in_group("player_bullet"):
		if n is GunBullet and not n.is_queued_for_deletion():
			c += 1
	return c


func _test_passive_stack() -> void:
	print("[21] Hệ thống Nội Tại (Max 20, UI 10 hình tròn, tích đòn thường & combo x2, tiêu hao E=6 / Hold=8)")
	var dummy_node := scene.get_node_or_null("TrainingDummy") as Node3D
	var saved_dummy_pos := dummy_node.global_position if dummy_node != null else Vector3.ZERO
	if dummy_node != null:
		dummy_node.global_position = Vector3(-500.0, 0.0, -500.0)

	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	foxy.set_passive(0)
	check(foxy.get_passive() == 0 and foxy.passive_hud != null, "Nội tại khởi tạo = 0 và có UI 10 hình tròn PassiveStackHUD")

	# Chưa đủ nội tại: E (<6) và Hold (<8) không kích hoạt được
	await tap("skill_e")
	check(state() == "idle" and foxy.get_passive() == 0, "Nội tại 0 (< 6): bấm E không thể dùng kỹ năng E (state=%s)" % state())
	Input.action_press("attack")
	await frames(16)
	var held_blocked := state() != "hold"
	Input.action_release("attack")
	await frames(25)
	foxy.set_passive(7)
	Input.action_press("attack")
	await frames(16)
	held_blocked = held_blocked and state() != "hold"
	Input.action_release("attack")
	await frames(25)
	check(held_blocked, "Nội tại < 8 (0 và 7): giữ chuột trái không vào Hold")

	# Kiểm tra trạng thái 10 hình tròn trên UI tại 3, 10, 15, 20
	foxy.set_passive(3)
	check(foxy.passive_hud.get_circle_state(0) == 1 and foxy.passive_hud.get_circle_state(2) == 1 and foxy.passive_hud.get_circle_state(3) == 0, "UI Nội tại = 3: sáng đúng 3 hình tròn đầu (0..2 = sáng, 3 = tắt)")
	foxy.set_passive(10)
	check(foxy.passive_hud.get_circle_state(9) == 1, "UI Nội tại = 10: đủ 10 hình tròn sáng bên trong, chưa phát sáng viền")
	foxy.set_passive(15)
	check(foxy.passive_hud.get_circle_state(0) == 2 and foxy.passive_hud.get_circle_state(4) == 2 and foxy.passive_hud.get_circle_state(5) == 1 and foxy.passive_hud.get_circle_state(9) == 1, "UI Nội tại = 15: toàn bộ 10 hình sáng, 5 hình đầu phát sáng viền (state=2)")

	# Kiếm: 3 đòn thường trúng mục tiêu (+3, +3, đòn cuối +6 = +12)
	foxy.set_passive(0)
	var p_mob := _make_mob(Vector3(0.0, 0.05, 5.4), 5000.0)
	p_mob.speed = 0.0
	await frames(2)
	var atk = foxy.fsm.states.attack
	await tap("attack")
	var n := 0
	var step1_p := -1
	var step2_p := -1
	while state() == "attack" and n < 180:
		if atk.combo_index == 0 and step1_p < 0 and atk._t() > atk._timing.z:
			step1_p = foxy.get_passive()
			await tap("attack")
		elif atk.combo_index == 1 and step2_p < 0 and atk._t() > atk._timing.z:
			step2_p = foxy.get_passive()
			await tap("attack")
		await physics_frame
		n += 1
	var step3_p := foxy.get_passive()
	check(step1_p == 3 and step2_p == 6 and step3_p == 12, "Kiếm đánh thường 3 đòn trúng mục tiêu tích 3 -> 6 -> 12 (đòn cuối x2 = +6)")

	# Búa: 2 đòn thường trúng mục tiêu (+5, đòn cuối +10 = +15) và trần tối đa 20
	foxy.switch_weapon(Foxy3D.WEAPON_HAMMER)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	p_mob.global_position = Vector3(0.0, 0.05, 4.95)
	foxy.set_passive(0)
	await tap("attack")
	n = 0
	var hm1_p := -1
	while state() == "attack" and n < 180:
		if atk.combo_index == 0 and not atk._queued and atk._elapsed / maxf(atk._duration, 0.01) > 0.45:
			await tap("attack")
		if atk.combo_index == 1 and hm1_p < 0:
			hm1_p = foxy.get_passive()
		await physics_frame
		n += 1
	var hm2_p := foxy.get_passive()
	check(hm1_p == 5 and hm2_p == 15, "Búa đánh thường 2 đòn trúng mục tiêu tích 5 -> 15 (đòn cuối x2 = +10) [thực tế %d -> %d]" % [hm1_p, hm2_p])
	# Chặn trần max = 20
	foxy.add_passive(10)
	check(foxy.get_passive() == 20 and foxy.passive_hud.get_circle_state(9) == 2, "Nội tại đạt trần max 20 và toàn bộ 10 hình tròn đều phát sáng viền (state=2)")

	# Quạt: 3 đòn thường trúng mục tiêu (+3, +3, +6 = +12)
	foxy.switch_weapon(Foxy3D.WEAPON_FAN)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	p_mob.global_position = Vector3(0.0, 0.05, 5.4)
	foxy.set_passive(0)
	await tap("attack")
	n = 0
	var fn1_p := -1
	var fn2_p := -1
	while state() == "attack" and n < 200:
		if atk.combo_index == 0 and fn1_p < 0 and atk._t() > atk._timing.z:
			fn1_p = foxy.get_passive()
			await tap("attack")
		elif atk.combo_index == 1 and fn2_p < 0 and atk._t() > atk._timing.z:
			fn2_p = foxy.get_passive()
			await tap("attack")
		await physics_frame
		n += 1
	await frames(8)
	var fn3_p := foxy.get_passive()
	check(fn1_p == 3 and fn2_p == 6 and fn3_p == 12, "Quạt đánh thường 3 đòn trúng mục tiêu tích 3 -> 6 -> 12 (đòn cuối x2 = +6)")

	# Súng: không có chuỗi combo -> mỗi viên đạn bắn thường trúng mục tiêu tích +3
	foxy.switch_weapon(Foxy3D.WEAPON_GUN)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	p_mob.global_position = Vector3(0.0, 0.05, 9.5)
	for rock in get_nodes_in_group("dragon_rock"):   # đá Búa trồi từ phần test Búa ở trên – chắn đạn
		rock.free()
	foxy.gun_ammo = foxy.gun_max_ammo
	foxy.set_passive(0)
	await tap("attack")
	await frames(18)
	var g1_p := foxy.get_passive()
	await tap("attack")
	await frames(18)
	var g2_p := foxy.get_passive()
	check(g1_p == 1 and g2_p == 2, "Súng bắn thường không chuỗi combo: mỗi phát trúng tích +1 (%d -> %d)" % [g1_p, g2_p])

	# Tiêu hao nội tại: E tiêu 6 (và không tích lại từ bão kiếm), Hold tiêu 8 (hủy Hold sớm không mất)
	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	p_mob.global_position = Vector3(0.0, 0.05, 5.4)
	foxy.set_passive(16)
	Input.action_press("skill_e")
	await frames(8)
	Input.action_release("skill_e")
	n = 0
	while state() == "skill_e" and n < 240:
		await physics_frame
		n += 1
	check(foxy.get_passive() == 10, "Skill E tiêu thụ đúng 6 nội tại (16 -> %d) và chiêu E không tích thêm nội tại" % foxy.get_passive())

	# Hủy Hold sớm không mất nội tại, Hold đủ lực thả ra mới tiêu 8
	p_mob.global_position = Vector3(0.0, 0.05, 11.0)
	p_mob.velocity = Vector3.ZERO
	await frames(2)
	Input.action_press("attack")
	await frames(25)
	Input.action_release("attack")
	await frames(4)
	check(foxy.get_passive() == 10, "Hủy Hold trước khi tụ xong không bị trừ nội tại (vẫn = %d)" % foxy.get_passive())
	Input.action_press("attack")
	await frames(66)
	Input.action_release("attack")
	n = 0
	while state() == "knockup" and n < 60:
		await physics_frame
		n += 1
	await frames(10)
	check(foxy.get_passive() == 2, "Buông Hold đủ lực thành Knockup tiêu thụ đúng 8 nội tại (10 -> %d)" % foxy.get_passive())

	# Súng nhấp E: cần đủ năng lượng cho 1 viên đại bác mới bật được; bật / tắt không tốn (tốn theo từng viên bắn ra)
	foxy.switch_weapon(Foxy3D.WEAPON_GUN)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	foxy.set_gun_enhanced(false)
	foxy.set_passive(0)
	await tap("skill_e")
	await frames(2)
	check(not foxy.is_gun_enhanced, "Súng: 0 năng lượng thì không bật được đạn đại bác")
	var one_shot := foxy.gun_enhanced_shot_cost
	foxy.set_passive(one_shot)
	await tap("skill_e")
	await frames(2)
	check(foxy.is_gun_enhanced and foxy.get_passive() == one_shot, "Súng: đủ 1 viên là bật được, bật không tốn năng lượng (%d -> %d)" % [one_shot, foxy.get_passive()])
	await tap("skill_e")
	await frames(2)
	check(not foxy.is_gun_enhanced and foxy.get_passive() == one_shot, "Súng tắt cường hóa E tự do và vẫn miễn phí")

	# Tùy chỉnh mức tiêu thụ riêng theo từng vũ khí
	foxy.switch_weapon(Foxy3D.WEAPON_FAN)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	var saved_fan_e_cost := foxy.get_passive_e_cost(Foxy3D.WEAPON_FAN)
	foxy.passive_e_cost_per_weapon[Foxy3D.WEAPON_FAN] = 10
	foxy.set_passive(8)
	await tap("skill_e")
	check(state() == "idle" and foxy.get_passive() == 8, "Cấu hình riêng mức tiêu E của Quạt = 10: có 8 không đủ để dùng E")
	foxy.set_passive(10)
	await tap("skill_e")
	check(state() == "skill_e" and foxy.get_passive() == 0, "Có 10 nội tại → dùng E Quạt cấu hình riêng tiêu sạch 10 -> 0")
	n = 0
	while state() == "skill_e" and n < 90:
		await physics_frame
		n += 1
	if is_instance_valid(foxy.fsm.states.skill_e.last_tornado):
		foxy.fsm.states.skill_e.last_tornado.queue_free()
	foxy.passive_e_cost_per_weapon[Foxy3D.WEAPON_FAN] = saved_fan_e_cost

	p_mob.queue_free()
	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	foxy.set_passive(0)
	if dummy_node != null:
		dummy_node.global_position = saved_dummy_pos


func _test_gun() -> void:
	print("[14] Súng (Gun): nhấp E cường hóa, bắn đơn / liên thanh vừa đi vừa bắn, tự ngắm xa, hết 20 viên reload, giữ E Kameha + ánh sáng")
	foxy.set_passive(20)
	var dummy_node := scene.get_node_or_null("TrainingDummy") as Node3D
	var saved_dummy_pos := dummy_node.global_position if dummy_node != null else Vector3.ZERO
	if dummy_node != null:
		dummy_node.global_position = Vector3(-500.0, 0.0, -500.0)
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	check(foxy.switch_weapon(Foxy3D.WEAPON_GUN), "switch_weapon(Gun) thành công")
	foxy.gun_ammo = foxy.gun_max_ammo
	foxy.gun_reload_count = 0
	var gun_node := foxy.get_gun_node()
	check(gun_node != null and gun_node.visible, "WeaponHolder có node Gun và đang hiện")
	check(gun_node != null and gun_node.find_child("MuzzlePoint", true, false) != null, "Gun có MuzzlePoint ở đầu nòng")
	await frames(6)
	check(ap.current_animation == "Idle_gun", "cầm Gun đứng yên phát Idle_gun (anim=%s)" % ap.current_animation)

	# --- Skill E nhấp nhanh: bật / tắt cường hóa ---
	foxy.set_gun_enhanced(false)
	await tap("skill_e")
	await frames(2)
	check(foxy.is_gun_enhanced and foxy.gun_enhance_aura_node != null and foxy.gun_enhance_aura_node.visible, "nhấp E lần 1 → bật cường hóa, quanh súng phát sáng")
	check(state() != "skill_e" and state() != "hold", "nhấp E không khóa hay vào Hold (state=%s)" % state())
	await frames(4)
	check(foxy.is_gun_enhanced, "giữ nguyên trạng thái bật (không tự đảo mỗi frame)")
	await tap("skill_e")
	await frames(2)
	check(not foxy.is_gun_enhanced and not foxy.gun_enhance_aura_node.visible, "nhấp E lần 2 → tắt cường hóa và tắt phát sáng")

	# --- Nhấn chuột trái: bắn 1 viên + tự ngắm quái gần hết tầm ngắm; quái ngoài tầm thì không trúng ---
	await reset_at(Vector3(-4.0, 0, 4.0), Vector3.BACK)
	foxy.gun_ammo = foxy.gun_max_ammo
	var aim_d := foxy.gun_auto_aim_radius - 1.0
	var far_mob := _make_mob(Vector3(-4.0 + aim_d, 0.05, 4.0), 2000.0)   # bên phải (+X), sát mép tầm tự ngắm
	await frames(3)
	var hp0 := far_mob.hp
	var atk_st = foxy.fsm.states.attack
	await tap("attack")
	await frames(1)
	check(state() == "attack" and ap.current_animation == "Idle_Gun_Atk", "nhấn chuột trái phát Idle_Gun_Atk (anim=%s)" % ap.current_animation)
	check(foxy.forward().x > 0.95, "nhấn chuột trái tự quay nhắm mục tiêu ở xa %.0fm (forward=%s)" % [aim_d, foxy.forward()])
	check(atk_st.total_gun_shots_in_combo == 1 and foxy.gun_ammo == foxy.gun_max_ammo - 1, "nhấn chuột trái bắn đúng 1 viên (shots=%d, ammo=%d)" % [atk_st.total_gun_shots_in_combo, foxy.gun_ammo])
	check(is_instance_valid(atk_st.last_gun_bullet) and atk_st.last_gun_bullet.speed >= 35.0, "đạn là đạn tốc độ cao (không hitscan)")
	await frames(42)
	check(far_mob.hp < hp0, "đạn bay xa %.0fm trúng quái (hp %.1f → %.1f)" % [aim_d, hp0, far_mob.hp])
	await reset_at(Vector3(-4.0, 0, 4.0), Vector3.RIGHT)
	far_mob.global_position = Vector3(-4.0 + foxy.gun_bullet_range + 5.0, 0.05, 4.0)
	await frames(3)
	hp0 = far_mob.hp
	await tap("attack")
	await frames(60)
	check(is_equal_approx(far_mob.hp, hp0), "quái ngoài tầm đạn (%.0fm) không trúng" % (foxy.gun_bullet_range + 5.0))
	far_mob.queue_free()

	# --- Nhấn giữ chuột trái + di chuyển ngược hướng: bắn liên thanh, vừa đi chậm vừa xoay bắn mục tiêu ---
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	foxy.gun_ammo = foxy.gun_max_ammo
	var aim_mob := _make_mob(Vector3(foxy.gun_auto_aim_radius * 0.6, 0.05, 4.0), 5000.0)
	await frames(3)
	var hp_rapid0 := aim_mob.hp
	Input.action_press("left")
	Input.action_press("attack")
	await frames(18)
	var saw_run_shoot := (state() == "attack" and ap.current_animation == "Run_Gun_Atk")
	var faced_target_while_walking_away := foxy.forward().x > 0.90
	var moved_left := foxy.global_position.x < -0.35
	var slow_walk_speed := foxy.horizontal_speed() < foxy.get_weapon_movement_speed() * 0.78
	await frames(40)
	var fired_multi: bool = atk_st.total_gun_shots_in_combo >= 5
	Input.action_release("attack")
	Input.action_release("left")
	await frames(15)
	check(saw_run_shoot, "vừa đi vừa giữ bắn phát Run_Gun_Atk")
	check(faced_target_while_walking_away, "đi hướng khác (-X) nhưng người vẫn xoay bắn mục tiêu (+X)")
	check(moved_left and slow_walk_speed, "vừa bắn vừa di chuyển được với tốc độ chậm (x=%.2f)" % foxy.global_position.x)
	check(fired_multi, "Run_Gun_Atk spam bắn liên thanh nhanh (%d viên)" % atk_st.total_gun_shots_in_combo)
	check(aim_mob.hp < hp_rapid0, "đạn liên thanh trúng quái (hp %.1f → %.1f)" % [hp_rapid0, aim_mob.hp])

	# --- Nhắm bắn theo hướng con trỏ chuột (độ cao không đổi) ---
	var vp := root.get_viewport()
	var cam := vp.get_camera_3d()
	if cam != null:
		var world_mouse_target := foxy.global_position + Vector3(0.0, 0.9, -6.0)
		var screen_pt := cam.unproject_position(world_mouse_target)
		foxy._has_mouse_aim = true
		var m_dir := foxy.get_mouse_aim_direction(-9999.0, screen_pt)
		check(absf(m_dir.y) < 0.001 and m_dir.z < -0.8, "Nhắm theo hướng di chuột giữ độ cao không đổi (dir=%s)" % str(m_dir))
		foxy._has_mouse_aim = false

	# --- Bắn hết băng đạn tự động Reload_gun và hồi lại đầy băng ---
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	foxy.gun_ammo = foxy.gun_max_ammo
	foxy.gun_reload_count = 0
	await frames(2)
	Input.action_press("attack")
	var reload_started := false
	var reload_anim_ok := false
	var n := 0
	while n < 240:
		await physics_frame
		n += 1
		if foxy.is_reloading_gun:
			reload_started = true
			reload_anim_ok = (ap.current_animation == "Gun_Reload")
			break
	check(reload_started and foxy.gun_ammo == 0, "bắn hết băng đạn tự kích hoạt reload (ammo=%d)" % foxy.gun_ammo)
	check(reload_anim_ok, "đang reload phát animation Gun_Reload (anim=%s)" % ap.current_animation)
	var wait_reload := 0
	while foxy.is_reloading_gun and wait_reload < 90:
		await physics_frame
		wait_reload += 1
	Input.action_release("attack")
	await frames(6)
	check(not foxy.is_reloading_gun and foxy.gun_ammo == foxy.gun_max_ammo and foxy.gun_reload_count >= 1, "reload xong hồi lại đầy băng (ammo=%d, count=%d)" % [foxy.gun_ammo, foxy.gun_reload_count])

	# --- Đạn cường hóa đẩy lùi ---
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	aim_mob.global_position = Vector3(0.0, 0.05, 9.0)
	aim_mob.velocity = Vector3.ZERO
	await frames(3)
	foxy.set_gun_enhanced(true)
	var d0 := aim_mob.global_position.distance_to(foxy.global_position)
	var cb: GunBullet = foxy.spawn_gun_cannonball(aim_mob.global_position)
	check(cb.is_enhanced and cb.is_parabolic and cb.parabola_arc_lift <= 1.4 and is_equal_approx(foxy.gun_enhanced_fire_interval, 0.675), "Chiêu E Súng bắn đạn đại bác tròn parabol thấp, tốc độ bắn nhanh gấp đôi (~0.675s/viên, lift=%.2f)" % cb.parabola_arc_lift)
	var ult_check = foxy.fsm.states.ultimate
	check(ult_check.tick_damage == 30 and ult_check.final_burst_damage == 90, "Ult Kiếm (tàu rơi) tăng sát thương x3 (tick=%d, burst=%d)" % [ult_check.tick_damage, ult_check.final_burst_damage])
	var cb_hp0 := aim_mob.hp
	await frames(38)
	var d1 := aim_mob.global_position.distance_to(foxy.global_position)
	check(aim_mob.hp < cb_hp0 and d1 > d0 + 0.3, "đạn đại bác parabol nổ gây sát thương & đẩy lùi nhẹ quái (%.2fm → %.2fm)" % [d0, d1])
	foxy.set_gun_enhanced(false)
	aim_mob.queue_free()

	# --- Giữ E → Hold_gun (tụ Kameha + tối cảnh & sáng xanh phía trước) → buông E → Knockup_gun Kameha xuyên thấu ---
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	var test_dl := DirectionalLight3D.new()
	test_dl.light_energy = 1.6
	scene.add_child(test_dl)
	var line_mobs: Array[LowPolyMob] = []
	var line_hp: Array[float] = []
	for z in [7.0, 11.0, 15.0]:
		var m := _make_mob(Vector3(0.0, 0.05, z), 2000.0)
		line_mobs.append(m)
		line_hp.append(m.hp)
	await frames(3)
	Input.action_press("skill_e")
	await frames(16)
	check(state() == "hold" and ap.current_animation == "Hold_gun", "cầm Gun giữ E phát Hold_gun (anim=%s)" % ap.current_animation)
	check(foxy.is_gun_barrel_glowing and foxy.gun_barrel_glow_node is GunKamehaChargeVFX and foxy.gun_barrel_glow_node.visible, "đang giữ E tụ lực cầu Kameha ở đầu nòng")
	check(foxy.is_gun_kameha_lighting_active and test_dl.light_energy < 1.0, "Hold Súng hạ sáng môi trường xung quanh (energy=%.2f)" % test_dl.light_energy)
	check(foxy._kameha_front_light != null and foxy._kameha_front_light.visible and foxy._kameha_front_light.position.z > 0.5, "có nguồn sáng xanh đặt phía trước mặt Foxy (sau lưng tối)")
	await frames(56)
	check(foxy.fsm.states.hold.is_charged, "giữ E >= 1s đạt trạng thái đầy lực Kameha")
	Input.action_release("skill_e")
	await frames(2)
	check(state() == "knockup" and ap.current_animation == "Knockup_gun", "thả E sau >= 1s phát Knockup_gun (anim=%s)" % ap.current_animation)
	check(not foxy.is_gun_barrel_glowing, "thả E tắt cầu tụ lực đầu nòng")
	var ku_st = foxy.fsm.states.knockup
	n = 0
	while state() == "knockup" and n < 90:
		await physics_frame
		n += 1
	await frames(5)
	var all_hit := true
	for i in range(line_mobs.size()):
		if not (line_mobs[i].hp < line_hp[i]):
			all_hit = false
	check(ku_st._kameha_spawned, "Knockup_gun bắn luồng Kameha")
	check(all_hit, "Kameha xuyên thấu trúng cả 3 quái trên một đường thẳng")
	var beam_dmg_normal: float = line_hp[0] - line_mobs[0].hp
	check(is_equal_approx(beam_dmg_normal, float(foxy.gun_damage) * 9.0), "Giữ E Súng thường: Kameha gây 9x đạn (actual=%.1f)" % beam_dmg_normal)
	check(not foxy.is_gun_kameha_lighting_active and is_equal_approx(test_dl.light_energy, 1.6), "bắn xong khôi phục độ sáng môi trường ban đầu (%.2f)" % test_dl.light_energy)
	test_dl.queue_free()
	for m in line_mobs:
		m.queue_free()

	# --- Giữ E Súng khi cường hóa: tiêu toàn bộ 20 nội tại & gây dmg gấp 15 lần (45.0) ---
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	var enh_mob := _make_mob(Vector3(0.0, 0.05, 9.0), 2000.0)
	foxy.set_gun_enhanced(true)
	foxy.set_passive(15) # < 20 nên chưa đủ để Hold khi cường hóa
	Input.action_press("skill_e")
	await frames(14)
	Input.action_release("skill_e")
	check(state() != "hold", "Súng cường hóa cần đủ 20 nội tại mới Hold E được (15 < 20)")
	foxy.set_passive(20)
	await frames(2)
	var enh_hp0 := enh_mob.hp
	Input.action_press("skill_e")
	await frames(70)
	Input.action_release("skill_e")
	n = 0
	while state() == "knockup" and n < 90:
		await physics_frame
		n += 1
	await frames(5)
	var enh_dmg := enh_hp0 - enh_mob.hp
	check(foxy.get_passive() == 0, "Hold E Súng cường hóa tiêu thụ toàn bộ 20 nội tại (20 -> %d)" % foxy.get_passive())
	check(is_equal_approx(enh_dmg, float(foxy.gun_damage) * 20.0), "Giữ E Súng cường hóa: Kameha gây 20x đạn (actual=%.1f)" % enh_dmg)
	foxy.set_gun_enhanced(false)
	enh_mob.queue_free()

	# --- Ultimate Súng (R): Ưu tiên HP hiện tại cao nhất (bằng HP chọn gần nhất) -> 4 phân thân -> rút lui -> Foxy thật bắn tất trúng 135 dmg ---
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	var ult_low := _make_mob(Vector3(0.0, 0.05, 7.0), 200.0)
	var ult_high_far := _make_mob(Vector3(0.0, 0.05, 13.0), 2000.0)
	var ult_high_near := _make_mob(Vector3(0.0, 0.05, 10.0), 2000.0)
	await frames(3)
	var picked_tgt := foxy.find_highest_hp_ultimate_target()
	check(picked_tgt == ult_high_near, "Ult Súng chọn quái HP hiện tại cao nhất & gần nhất khi bằng HP (picked=%s)" % [picked_tgt.name if picked_tgt else "null"])

	var ult_hp0 := ult_high_near.hp
	var ult_high_near_pos0 := ult_high_near.global_position
	foxy.call("set_ultimate_charge", foxy.ultimate_charge_max) # chiêu R cần Nộ đầy
	await tap("ultimate")
	var ult_st = foxy.fsm.states.ultimate
	n = 0
	while n < 1200 and (n < 4 or paused or ult_st._gun_clones.is_empty()):   # chờ hết đoạn phim mở đầu chiêu R
		await process_frame
		n += 1
	await frames(4)
	var clone_ok: bool = ult_st._gun_clones.size() == 4 and (ult_st._gun_clones[0]["node"] as Node3D).scale.x < 0.65
	check(state() == "ultimate" and ult_st._is_gun_ultimate and clone_ok, "Bấm R (Gun) tạo 4 phân thân nhỏ hơn xung quanh mục tiêu")
	check(foxy.global_position.distance_to(ult_high_near.global_position) >= 17.0, "Foxy thật đứng tụ lực ở xa ngoài vùng camera (dist=%.1fm)" % foxy.global_position.distance_to(ult_high_near.global_position))
	check(not paused and ult_high_near.is_physics_processing(), "Trong lúc 4 phân thân bắn combo, quái mục tiêu vẫn tự do di chuyển")

	var saw_slow_time := false
	var saw_shake := false
	var saw_charge_freeze := false
	var vantage_on_ground := false
	n = 0
	while state() == "ultimate" and n < 520:
		if ult_st._gun_ult_phase == ult_st.GunUltPhase.REAL_CHARGE and not ult_high_near.is_physics_processing():
			saw_charge_freeze = true
			var v_space := foxy.get_world_3d().direct_space_state
			var v_q := PhysicsRayQueryParameters3D.create(foxy.global_position + Vector3(0.0, 1.5, 0.0), foxy.global_position + Vector3(0.0, -3.0, 0.0), 1)
			v_q.exclude = [foxy.get_rid()]
			if not v_space.intersect_ray(v_q).is_empty():
				vantage_on_ground = true
		if Engine.time_scale < 0.9:
			saw_slow_time = true
		if foxy.last_screen_shake_intensity > 0.15:
			saw_shake = true
		await physics_frame
		n += 1
	await frames(4)
	var ult_total_dmg := ult_hp0 - ult_high_near.hp
	var ult_pushed_dist := ult_high_near.global_position.distance_to(ult_high_near_pos0)
	check(state() == "idle" and is_equal_approx(Engine.time_scale, 1.0) and not foxy.is_camera_locked, "Ult Súng kết thúc trả lại time_scale=1.0 và mở khóa camera về Foxy")
	check(saw_charge_freeze and vantage_on_ground, "Lúc Foxy thật tụ thêm 1-2s trong phạm vi map thì quái đứng yên")
	check(saw_slow_time and saw_shake, "Ult Súng có hiệu ứng làm chậm thời gian và giật rung màn hình (slow=%s, shake=%s)" % [str(saw_slow_time), str(saw_shake)])
	check(ult_st.continuous_damage_ticks >= 14 and ult_total_dmg >= 486.0 and ult_pushed_dist > 1.0, "Ult Súng giật máu 2-3s tổng dmg >= 48.6 (0.6x) & đẩy lùi mạnh (ticks=%d, dmg=%.1f, push=%.2fm)" % [ult_st.continuous_damage_ticks, ult_total_dmg, ult_pushed_dist])
	for m in [ult_low, ult_high_far, ult_high_near]:   # con nào bị chiêu R hạ thì đã tự xóa
		if is_instance_valid(m):
			m.queue_free()

	# --- Dash_gun → Gun_dash xoay tròn spam đạn ---
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	var ring_mobs: Array[LowPolyMob] = []
	var ring_hp: Array[float] = []
	for p in [Vector3(-4.0, 0.05, 8.0), Vector3(4.0, 0.05, 8.0), Vector3(0.0, 0.05, -1.0)]:
		var m := _make_mob(p, 2000.0)
		ring_mobs.append(m)
		ring_hp.append(m.hp)
	await frames(3)
	foxy._dash_cd = 0.0
	await tap("dash")
	check(state() == "dash" and ap.current_animation == "Dash_gun", "cầm Gun bấm chuột phải phát Dash_gun (anim=%s)" % ap.current_animation)
	await tap("attack")
	check(state() == "attack_dash" and ap.current_animation == "Gun_dash", "đang Dash_gun bấm chuột trái → Gun_dash (anim=%s)" % ap.current_animation)
	var ad_st = foxy.fsm.states.attack_dash
	var min_speed_mid := 99.0
	n = 0
	while state() == "attack_dash" and n < 120:
		var tt: float = ad_st._elapsed / maxf(ad_st._duration, 0.01)
		if tt > 0.2 and tt < 0.7:
			min_speed_mid = minf(min_speed_mid, foxy.horizontal_speed())
		await physics_frame
		n += 1
	check(min_speed_mid > 4.0, "đang xoay vẫn giữ đà lướt (tốc độ tối thiểu giữa đòn %.2f m/s)" % min_speed_mid)
	check(ad_st.gun_dash_bullet_count >= 15, "Gun_dash spam nhiều đạn (%d viên)" % ad_st.gun_dash_bullet_count)
	var quads := {}
	for d: Vector3 in ad_st.gun_dash_bullet_dirs:
		quads[int(floor(fposmod(atan2(d.x, d.z), TAU) / (PI * 0.5)))] = true
	check(quads.size() == 4, "đạn Gun_dash bắn ra đủ 4 phía (vòng tròn 360°)")
	await frames(20)
	var ring_hits := 0
	for i in range(ring_mobs.size()):
		if ring_mobs[i].hp < ring_hp[i]:
			ring_hits += 1
	check(ring_hits >= 2, "đạn xoay tròn trúng quái ở nhiều hướng (%d/3)" % ring_hits)
	for m in ring_mobs:
		m.queue_free()

	# --- Các animation di chuyển còn lại ---
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	Input.action_press("right")
	await frames(4)
	check(state() == "move" and ap.current_animation == "Run_gun", "cầm Gun di chuyển phát Run_gun (anim=%s)" % ap.current_animation)
	check(is_equal_approx(ap.get_playing_speed(), 4.32), "Run_gun bình thường phát với speed = 4.32 (5.4 * 0.8, thực tế: %.2f)" % ap.get_playing_speed())
	Input.action_release("right")
	await frames(6)
	await tap("jump")
	check(state() == "jump" and ap.current_animation == "Jump_gun", "cầm Gun nhảy phát Jump_gun (anim=%s)" % ap.current_animation)
	n = 0
	var saw_fall := false
	while not foxy.is_on_floor() and n < 90:
		if state() == "fall" and ap.current_animation == "Fall_gun":
			saw_fall = true
		await physics_frame
		n += 1
	check(saw_fall, "cầm Gun rơi xuống phát Fall_gun")
	await frames(5)
	foxy.hurt_area.take_damage(Vector3.ZERO, 1.0)
	await frames(2)
	check(state() == "hurt" and ap.current_animation == "Hurt_gun", "cầm Gun trúng đòn phát Hurt_gun (anim=%s)" % ap.current_animation)
	foxy.revive()
	await frames(4)
	if dummy_node != null:
		dummy_node.global_position = saved_dummy_pos


func _test_stamina_genshin() -> void:
	print("[22] Hệ thống Thể Lực kiểu Genshin (1 thanh mảnh, Max 60, không số, 3 màu xanh/vàng/đỏ, Dash -10, Chạy -10/s)")
	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	foxy._stamina_regen_delay_timer = 0.0
	foxy.set_stamina(foxy.max_stamina)
	foxy._dash_cd = 0.0

	check(is_equal_approx(foxy.max_stamina, 60.0) and is_equal_approx(foxy.get_stamina(), 60.0), "Thể lực tối đa và khởi đầu = 60.0 (max=%.1f, cur=%.1f)" % [foxy.max_stamina, foxy.get_stamina()])
	check(is_equal_approx(foxy.stamina_dash_cost, 10.0) and is_equal_approx(foxy.stamina_sprint_cost_per_sec, 10.0), "Chi phí chuẩn: Dash = 10/lần, Chạy nhanh = 10/giây")
	check(foxy.stamina_hud != null and is_instance_valid(foxy.stamina_hud) and foxy.stamina_hud.get_child_count() == 0, "StaminaBarHUD kiểu Genshin hiển thị 1 thanh duy nhất và không có chữ/số")
	await frames(60)
	check(not foxy.stamina_hud.visible and foxy.stamina_hud.modulate.a <= 0.01, "Khi thể lực đầy 100%% thì thanh thể lực tự ẩn đi (visible=%s, a=%.2f)" % [str(foxy.stamina_hud.visible), foxy.stamina_hud.modulate.a])

	# Kiểm tra 3 ngưỡng màu: 70-100% xanh, 30-70% vàng, 0-30% đỏ
	check(is_equal_approx(foxy.stamina_hud.get_total_ratio(), 1.0) and foxy.stamina_hud.get_stamina_color_tier() == "green", "UI 100%% (60/60) → màu xanh (tier=%s)" % foxy.stamina_hud.get_stamina_color_tier())
	foxy._stamina_regen_delay_timer = 1.0
	foxy.set_stamina(42.0) # đúng 70%
	await frames(2)
	check(foxy.stamina_hud.visible and foxy.stamina_hud.modulate.a > 0.1, "Khi thể lực tiêu hao/hồi (< 100%%) thì thanh thể lực hiện lên (visible=%s, a=%.2f)" % [str(foxy.stamina_hud.visible), foxy.stamina_hud.modulate.a])
	check(is_equal_approx(foxy.stamina_hud.get_total_ratio(), 0.7) and foxy.stamina_hud.get_stamina_color_tier() == "green", "UI 70%% (42/60) → màu xanh (tier=%s)" % foxy.stamina_hud.get_stamina_color_tier())
	foxy.set_stamina(30.0) # 50% (30-70%)
	check(is_equal_approx(foxy.stamina_hud.get_total_ratio(), 0.5) and foxy.stamina_hud.get_stamina_color_tier() == "yellow", "UI 50%% (30/60) → màu vàng (tier=%s)" % foxy.stamina_hud.get_stamina_color_tier())
	foxy.set_stamina(12.0) # 20% (0-30%)
	check(is_equal_approx(foxy.stamina_hud.get_total_ratio(), 0.2) and foxy.stamina_hud.get_stamina_color_tier() == "red", "UI 20%% (12/60) → màu đỏ (tier=%s)" % foxy.stamina_hud.get_stamina_color_tier())

	# Dash từ 60 tiêu hao đúng 10 (60 -> 50), không trừ lạm trong lúc lướt
	foxy._stamina_regen_delay_timer = 0.0
	foxy.set_stamina(60.0)
	foxy._dash_cd = 0.0
	await tap("dash")
	var n := 0
	while state() == "dash" and n < 50:
		await physics_frame
		n += 1
	check(is_equal_approx(foxy.get_stamina(), 50.0), "Dash đơn tiêu hao đúng 10 thể lực (60 -> %.2f)" % foxy.get_stamina())

	# Đi thường (0.8x, không sprint) không bị trừ thể lực
	await reset_at(Vector3(-4.0, 0.0, 4.0), Vector3.RIGHT)
	foxy.set_stamina(50.0)
	foxy._stamina_regen_delay_timer = 1.5
	Input.action_press("right")
	await frames(30)
	check(not foxy.is_sprinting and is_equal_approx(foxy.get_stamina(), 50.0), "Đi bộ thường (0.8x) không tiêu hao thể lực (still=%.2f)" % foxy.get_stamina())
	Input.action_release("right")

	# Chạy nhanh sau Dash tiêu hao đúng 10 thể lực mỗi giây
	await reset_at(Vector3(-6.0, 0.0, 4.0), Vector3.RIGHT)
	foxy.set_stamina(60.0)
	foxy._stamina_regen_delay_timer = 0.0
	foxy._dash_cd = 0.0
	Input.action_press("right")
	await tap("dash")
	n = 0
	while state() == "dash" and n < 50:
		await physics_frame
		n += 1
	check(state() == "move" and foxy.is_sprinting, "Sau Dash giữ phím → chạy nhanh (is_sprinting=true)")
	var stam_sprint_0 := foxy.get_stamina()
	await frames(60) # 1.0 giây ở 60fps
	var sprint_loss := stam_sprint_0 - foxy.get_stamina()
	Input.action_release("right")
	check(absf(sprint_loss - 10.0) < 0.35, "Chạy nhanh 1 giây tiêu hao ~10.0 thể lực (%.2f -> %.2f, mất %.2f)" % [stam_sprint_0, foxy.get_stamina(), sprint_loss])

	# Thể lực < 10: chặn Dash hoàn toàn
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.BACK)
	foxy.set_stamina(60.0)
	foxy.spend_stamina(52.0) # còn 8.0 và kích hoạt delay hồi phục 0.8s
	foxy._dash_cd = 0.0
	check(not foxy.can_dash(), "Thể lực 8 < 10 → can_dash() = false")
	await tap("dash")
	check(state() == "idle" and is_equal_approx(foxy.get_stamina(), 8.0), "Bấm Dash khi còn 8 thể lực bị chặn, giữ idle và không mất thêm thể lực (state=%s, stam=%.2f)" % [state(), foxy.get_stamina()])

	# Chạy đến khi cạn thể lực về 0 -> tự động tắt chạy nhanh về tốc độ thường 0.8x
	await reset_at(Vector3(-6.0, 0.0, 4.0), Vector3.RIGHT)
	foxy.set_stamina(12.0)
	foxy._stamina_regen_delay_timer = 0.0
	foxy._dash_cd = 0.0
	Input.action_press("right")
	await tap("dash")
	n = 0
	while state() == "dash" and n < 50:
		await physics_frame
		n += 1
	await frames(45) # > 0.4s đủ rút cạn 2.0 thể lực còn lại với mức 5/s
	Input.action_release("right")
	check(is_equal_approx(foxy.get_stamina(), 0.0) and not foxy.is_sprinting and is_equal_approx(foxy.movement_speed, foxy.base_movement_speed * 0.8), "Khi chạy cạn thể lực về 0 → tự tắt sprint về đi thường 0.8x (stam=%.2f, sprinting=%s, spd=%.2f)" % [foxy.get_stamina(), str(foxy.is_sprinting), foxy.movement_speed])

	# Ngừng chạy -> sau delay hồi phục tăng thể lực lên và Dash lại được
	await frames(90) # 1.5s (> delay 0.8s)
	check(foxy.get_stamina() >= 12.0 and foxy.can_dash(), "Ngừng chạy giúp hồi thể lực (0 -> %.2f) và cho phép Dash trở lại" % foxy.get_stamina())
	foxy.set_stamina(foxy.max_stamina)

	# [22b] Giữ E Kiếm tiêu 1 nội tại mỗi 0.2 giây, hết nội tại tự chuyển sang nhả E (Skill_e_sword2 nổ vòng kiếm)
	print("[22b] Giữ E Kiếm tiêu 1 nội tại/0.2s, Gun scale=1.5 & tự chuyển sang nhả E khi cạn nội tại")
	var gun_node := foxy.weapon_holder.get_node_or_null("Gun") as Node3D
	check(gun_node != null and gun_node.scale.is_equal_approx(Vector3.ONE * 1.5), "Gun scale = 1.5 (%s)" % [gun_node.scale if gun_node else Vector3.ZERO])
	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	await reset_at(Vector3(0.0, 0.0, 4.0), Vector3.FORWARD)
	foxy.set_passive(8)
	Input.action_press("skill_e")
	await frames(4)
	check(state() == "skill_e" and foxy.get_passive() == 2, "Vào E Kiếm với 8 nội tại → tiêu 6 còn 2 (actual=%d)" % foxy.get_passive())
	await frames(14) # > 0.2s (4+14 = 18f = 0.30s)
	check(state() == "skill_e" and ap.current_animation == "Skill_e_sword1" and foxy.get_passive() == 1, "Giữ E sau 0.2s tiêu thêm 1 nội tại (2 -> %d)" % foxy.get_passive())
	await frames(12) # > 0.4s (30f = 0.50s)
	check(state() == "skill_e" and ap.current_animation == "Skill_e_sword1" and foxy.get_passive() == 0, "Giữ E sau 0.4s tiêu thêm 1 nội tại (1 -> %d)" % foxy.get_passive())
	await frames(14) # > 0.6s, hết nội tại dù vẫn đang giữ E -> tự chuyển sang Skill_e_sword2
	check(state() == "skill_e" and ap.current_animation == "Skill_e_sword2", "Hết nội tại tự động chuyển sang nhả E (Skill_e_sword2) dù vẫn giữ phím E (anim=%s)" % ap.current_animation)
	Input.action_release("skill_e")
	n = 0
	while state() == "skill_e" and n < 180:
		await physics_frame
		n += 1
	check(state() == "idle" and foxy.get_passive() == 0, "Sau khi vòng kiếm nổ xong tự trở về idle")
