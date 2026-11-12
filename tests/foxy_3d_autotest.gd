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
	Input.action_press("right")
	await frames(40)
	check(state() == "move", "giữ right → move (thực tế: %s)" % state())
	check(ap.current_animation == "Run", "phát Run")
	check(foxy.velocity.x > 5.0, "vận tốc +X ≈ movement_speed (%.2f)" % foxy.velocity.x)
	check(foxy.forward().x > 0.95, "quay mặt về +X (forward=%s)" % foxy.forward())
	var x_before := foxy.global_position.x
	Input.action_release("right")
	await frames(3)
	check(foxy.horizontal_speed() < foxy.base_movement_speed and foxy.horizontal_speed() > 0.0, "thả phím: giảm tốc dần (%.2f)" % foxy.horizontal_speed())
	await frames(20)
	check(state() == "idle", "thả phím → idle (thực tế: %s)" % state())
	check(foxy.horizontal_speed() < 0.01, "dừng hẳn")
	check(foxy.global_position.x >= x_before, "không giật lùi")
	Input.action_press("up")
	await frames(30)
	check(foxy.velocity.z < -5.0, "up = hướng camera nhìn tới (-Z) (vz=%.2f)" % foxy.velocity.z)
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

	print("[9] Nhảy / rơi / tiếp đất")
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	await tap("jump")
	await frames(2)
	check(state() == "jump", "Space → jump (thực tế: %s)" % state())
	check(ap.current_animation == "Jump", "phát Jump")
	check(foxy.velocity.y > 0.0, "bay lên")
	var peak := 0.0
	var saw_fall := false
	n = 0
	while n < 120:
		peak = maxf(peak, foxy.global_position.y)
		if state() == "fall":
			saw_fall = true
		if saw_fall and foxy.is_on_floor() and state() == "idle":
			break
		await physics_frame
		n += 1
	check(saw_fall, "qua state fall")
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
		mob.take_damage(100.0)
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
	await tap("ultimate")
	var wait_f := 0
	while state() == "ultimate" and wait_f < 400:
		await physics_frame
		wait_f += 1
	await frames(5)
	check(state() == "idle", "Ultimate tiêu diệt quái LowPolyMob và thoát về idle an toàn không lỗi freed object (state=%s, wait_f=%d)" % [state(), wait_f])
	spawner.clear_all_enemies()

	print("[13] Vũ khí (Kiếm / Quạt / Búa scale=1), Dash, Attack_Dash, Hold & Knockup")
	await reset_at(Vector3(0, 0, -1.6), Vector3.FORWARD)
	var sw_node := foxy.weapon_holder.get_node_or_null("Sword") as Node3D
	var hm_node := foxy.weapon_holder.get_node_or_null("Hammer") as Node3D
	var fn_node := foxy.weapon_holder.get_node_or_null("Fan") as Node3D
	check(sw_node != null and sw_node.scale.is_equal_approx(Vector3.ONE), "Sword scale = 1 (%s)" % [sw_node.scale if sw_node else Vector3.ZERO])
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
	while state() == "attack_dash" and n < 60:
		await physics_frame
		n += 1
	await frames(2)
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
	var storm_mob := LowPolyMob.new()
	storm_mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(storm_mob)
	storm_mob.hp = 60.0
	storm_mob.max_hp = 60.0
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
	var hp_after_orbit := storm_mob.hp
	check(orbit_stabs >= 2 and hp_after_orbit <= hp_initial - 2.0, "kiếm bay vòng quanh đâm liên tục gây sát thương theo từng cây kiếm (stabs=%d, hp %.1f -> %.1f)" % [orbit_stabs, hp_initial, hp_after_orbit])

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
	check(explode_dealt and is_equal_approx(last_explode_dmg, float(foxy.sword_damage) * 3.0), "tất cả kiếm cắm thành vòng tròn cùng phát nổ gây sát thương x3 kiếm (dmg=%.1f)" % last_explode_dmg)
	check(state() == "idle", "sau khi kiếm nổ xong mới kết thúc Skill_e_sword2 về idle (state=%s)" % state())
	storm_mob.queue_free()

	# Quạt (Fan): Idle_fan, Dash_fan (không có Attack_Dash), combo 3 đòn (Attack_fan2 bay 1 vòng trúng mục tiêu xa), Hold_fan + Knockup_fan đẩy lùi xa, Skill_e_fan tạo lốc xoáy 3s
	await reset_at(Vector3(0, 0, 2), Vector3.FORWARD)
	check(foxy.switch_weapon(Foxy3D.WEAPON_FAN), "đổi sang vũ khí Fan thành công")
	await frames(2)
	check(ap.current_animation == "Idle_fan", "cầm Fan phát Idle_fan (anim=%s)" % ap.current_animation)
	check(foxy.sword_hitbox.damage == foxy.sword_damage, "sát thương Fan = %d" % foxy.sword_hitbox.damage)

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
	n = 0
	while state() == "dash" and n < 60:
		await physics_frame
		n += 1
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
	check(state() == "hold" and ap.current_animation == "Hold_fan", "cầm Fan giữ chuột trái phát Hold_fan (anim=%s)" % ap.current_animation)
	Input.action_release("attack")
	await frames(2)
	check(state() == "knockup" and ap.current_animation == "Knockup_fan", "thả chuột trái sau 1s phát Knockup_fan (anim=%s)" % ap.current_animation)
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
	check(ap.get_animation("Run_fan").loop_mode == Animation.LOOP_LINEAR, "Run_fan được bật lặp tự động")
	Input.action_press("right")
	await frames(4)
	check(state() == "move" and ap.current_animation == "Run_fan", "cầm Fan di chuyển phát Run_fan (anim=%s)" % ap.current_animation)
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
	check(foxy.sword_hitbox.damage == foxy.sword_damage * 3 and foxy.attack_damage == 3, "sát thương Hammer gấp 3 lần kiếm (damage=%d)" % foxy.sword_hitbox.damage)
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
	check(dummy.last_damage == 3.0, "mục tiêu nhận đúng 3 sát thương từ Búa (last_damage=%.1f)" % dummy.last_damage)

	# Kiểm tra Attack_hammer1 (collider tròn bao quanh/trước mặt Foxy + đẩy lùi nhẹ + làm chậm 1s)
	# và Attack_hammer2 (chỉ gây sát thương tròn khi đập búa xuống đất + đẩy lùi nhẹ + làm chậm 1s)
	var atk_hm_mob := LowPolyMob.new()
	atk_hm_mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(atk_hm_mob)
	atk_hm_mob.hp = 120.0
	atk_hm_mob.max_hp = 120.0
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
	check(checked_atk2_early and is_equal_approx(hp_atk2_early, hp_atk1_0 - 3.0) and atk_hm_mob.hp < hp_atk2_early and d_atk2_after > 1.5, "Attack_hammer2 chưa gây sát thương khi giơ búa, chỉ gây sát thương tròn + đẩy lùi nhẹ khi đập búa xuống đất (hp %.1f -> %.1f)" % [hp_atk2_early, atk_hm_mob.hp])
	check(atk_hm_mob.is_slowed() and is_equal_approx(foxy.hammer_slow_duration, 1.0), "đòn đánh của Búa gây làm chậm quái trong 1s sau khi trúng đòn (slow_timer=%.2fs)" % atk_hm_mob.slow_timer)
	atk_hm_mob.queue_free()

	# Hold_hammer < 1s → thả ra về Idle
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	Input.action_press("attack")
	await frames(32)
	check(state() == "hold" and ap.current_animation == "Hold_hammer", "cầm Hammer giữ chuột trái phát Hold_hammer (anim=%s)" % ap.current_animation)
	Input.action_release("attack")
	await frames(2)
	check(state() == "idle", "Hold_hammer chưa đủ 1s thả ra → về idle (state=%s)" % state())

	# Hold_hammer 3 mốc (1s Aura Xanh, 3s Aura Vàng, 5s Aura Đỏ) & Knockup_hammer + Rung màn hình
	var hm_mob := LowPolyMob.new()
	hm_mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(hm_mob)
	hm_mob.hp = 120.0
	hm_mob.max_hp = 120.0
	hm_mob.speed = 0.0

	# Mốc 1 (1s - Aura Xanh): phạm vi tròn rộng, đẩy lùi nhẹ, không choáng
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	hm_mob.global_position = Vector3(0.0, 0.05, 6.2)
	hm_mob.stun_timer = 0.0
	hm_mob.knockdown_timer = 0.0
	var dist_t1_before := foxy.global_position.distance_to(hm_mob.global_position)
	Input.action_press("attack")
	await frames(70) # ~1.16s (>= 1s, < 3s)
	var h_st = foxy.fsm.states.hold
	check(h_st.charge_tier == 1 and h_st.current_aura_color.is_equal_approx(h_st.hammer_tier1_aura_color), "giữ Hammer 1 giây → Mốc 1 Aura Xanh (tier=%d)" % h_st.charge_tier)
	Input.action_release("attack")
	await frames(2)
	check(state() == "knockup" and ap.current_animation == "Knockup_hammer", "thả sau 1s phát Knockup_hammer (anim=%s)" % ap.current_animation)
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

	# Mốc 2 (3s - Aura Vàng): phạm vi to hơn 1 tí, đẩy lùi xa hơn 1 tí và gây choáng
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	hm_mob.global_position = Vector3(0.0, 0.05, 6.2)
	hm_mob.velocity = Vector3.ZERO
	hm_mob._knockback_vel = Vector3.ZERO
	hm_mob.stun_timer = 0.0
	hm_mob.knockdown_timer = 0.0
	var dist_t2_before := foxy.global_position.distance_to(hm_mob.global_position)
	Input.action_press("attack")
	await frames(190) # ~3.16s (>= 3s, < 5s)
	check(h_st.charge_tier == 2 and h_st.current_aura_color.is_equal_approx(h_st.hammer_tier2_aura_color), "giữ Hammer 3 giây → Mốc 2 Aura Vàng (tier=%d)" % h_st.charge_tier)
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

	# Mốc 3 (5s - Aura Đỏ): phạm vi lớn nhất, đẩy rất xa, đánh ngã và choáng lâu hơn 1s so với Aura Vàng
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	hm_mob.global_position = Vector3(0.0, 0.05, 6.2)
	hm_mob.velocity = Vector3.ZERO
	hm_mob._knockback_vel = Vector3.ZERO
	hm_mob.stun_timer = 0.0
	hm_mob.knockdown_timer = 0.0
	var dist_t3_before := foxy.global_position.distance_to(hm_mob.global_position)
	Input.action_press("attack")
	await frames(310) # ~5.16s (>= 5s)
	check(h_st.charge_tier == 3 and h_st.current_aura_color.is_equal_approx(h_st.hammer_tier3_aura_color), "giữ Hammer 5 giây → Mốc 3 Aura Đỏ (tier=%d)" % h_st.charge_tier)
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
	for _i in range(42):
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
	while state() == "attack_dash" and n < 80:
		await physics_frame
		n += 1
	await frames(8)
	var dist_hd_after := foxy.global_position.distance_to(hm_mob.global_position)
	check(hm_mob.hp < hp_hd_0 and foxy.last_screen_shake_intensity > 0.0 and dist_hd_after > 1.8 and hm_mob.is_slowed(), "Hammer_dash tấn công hình tròn tại vị trí búa đập xuống kèm rung nhẹ (shake=%.2f), đẩy lùi và làm chậm 1s" % foxy.last_screen_shake_intensity)
	hm_mob.queue_free()

	# Kiểm tra các animation riêng còn lại của Búa (Hammer): Run_hammer, Jump_hammer, Fall_hammer, Dash_hammer, Hurt_hammer
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	check(ap.get_animation("Run_hammer").loop_mode == Animation.LOOP_LINEAR, "Run_hammer được bật lặp tự động")
	Input.action_press("right")
	await frames(4)
	check(state() == "move" and ap.current_animation == "Run_hammer", "cầm Hammer di chuyển phát Run_hammer (anim=%s)" % ap.current_animation)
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

	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)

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
	await frames(40)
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


func _make_mob(pos: Vector3, hp_val: float = 60.0) -> LowPolyMob:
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


func _test_gun() -> void:
	print("[14] Súng (Gun): đổi vũ khí, Skill E cường hóa, combo bắn tự nhắm, Hold → Kameha, Gun_dash kiểu Billy")
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	check(foxy.switch_weapon(Foxy3D.WEAPON_GUN), "switch_weapon(Gun) thành công")
	var gun_node := foxy.get_gun_node()
	check(gun_node != null and gun_node.visible, "WeaponHolder có node Gun và đang hiện")
	check(gun_node != null and gun_node.find_child("MuzzlePoint", true, false) != null, "Gun có MuzzlePoint ở đầu nòng")
	await frames(6)
	check(ap.current_animation == "Idle_gun", "cầm Gun đứng yên phát Idle_gun (anim=%s)" % ap.current_animation)

	# --- Skill E: bật / tắt cường hóa ---
	foxy.set_gun_enhanced(false)
	await tap("skill_e")
	check(foxy.is_gun_enhanced and foxy.gun_enhance_aura_node != null and foxy.gun_enhance_aura_node.visible, "bấm E lần 1 → bật cường hóa, quanh súng phát sáng")
	check(state() != "skill_e", "E khi cầm Gun không khóa nhân vật (state=%s)" % state())
	await frames(4)
	check(foxy.is_gun_enhanced, "giữ nguyên trạng thái bật (không tự đảo mỗi frame)")
	await tap("skill_e")
	check(not foxy.is_gun_enhanced and not foxy.gun_enhance_aura_node.visible, "bấm E lần 2 → tắt cường hóa và tắt phát sáng")

	# --- Combo bắn tự nhắm ---
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	var aim_mob := _make_mob(Vector3(6.0, 0.05, 4.0), 200.0)   # đứng bên phải (+X), Foxy đang nhìn +Z
	await frames(3)
	var hp0 := aim_mob.hp
	var atk_st = foxy.fsm.states.attack
	await tap("attack")
	await frames(1)
	check(state() == "attack" and ap.current_animation == "Attack_gun1", "bấm chuột trái phát Attack_gun1 (anim=%s)" % ap.current_animation)
	check(foxy.forward().x > 0.95, "bấm chuột trái tự quay về mục tiêu gần nhất (forward=%s)" % foxy.forward())
	check(atk_st.gun_shots_fired_in_swing == 0, "Attack_gun1 chưa bắn khi súng chưa giật lên")
	var seen: Array[String] = []
	var bullet_speed_ok := false
	var n := 0
	while state() == "attack" and n < 360:
		var cur := ap.current_animation
		if not cur.is_empty() and (seen.is_empty() or seen[-1] != cur):
			seen.append(cur)
		if is_instance_valid(atk_st.last_gun_bullet):
			var b: GunBullet = atk_st.last_gun_bullet
			if b.speed >= 30.0 and b._traveled > 0.0 and b._traveled < 5.0:
				bullet_speed_ok = true
		if atk_st.combo_index < 2 and not atk_st._queued and atk_st._t() > atk_st._timing.y + 0.02:
			await tap("attack")
		else:
			await physics_frame
		n += 1
	check(seen == ["Attack_gun1", "Attack_gun2", "Attack_gun3"], "combo 3 đòn của Súng: %s" % [seen])
	check(atk_st.total_gun_shots_in_combo == 5, "Attack_gun1 1 viên + Attack_gun2 1 viên + Attack_gun3 3 viên = 5 (thực tế %d)" % atk_st.total_gun_shots_in_combo)
	var r: Array[float] = atk_st.gun_shot_ratios_fired
	var sync_ok := r.size() == 5 and absf(r[0] - 0.70) < 0.04 and absf(r[1] - 0.717) < 0.04 and absf(r[2] - 0.333) < 0.04 and absf(r[3] - 0.50) < 0.04 and absf(r[4] - 0.65) < 0.04
	check(sync_ok, "đạn bay ra khớp frame súng giật (ratios=%s)" % [r])
	check(bullet_speed_ok, "đạn là đạn bay tốc độ cao (không hitscan)")
	await frames(20)
	check(aim_mob.hp < hp0, "đạn tự nhắm trúng quái bên hông (hp %.1f → %.1f)" % [hp0, aim_mob.hp])

	# --- Đạn cường hóa đẩy lùi ---
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	aim_mob.global_position = Vector3(0.0, 0.05, 9.0)
	aim_mob.velocity = Vector3.ZERO
	await frames(3)
	foxy.set_gun_enhanced(true)
	var d0 := aim_mob.global_position.distance_to(foxy.global_position)
	var eb: GunBullet = foxy.spawn_gun_bullet(Vector3.BACK)
	check(eb.is_enhanced, "đạn bắn khi cường hóa có cờ is_enhanced")
	await frames(30)
	var d1 := aim_mob.global_position.distance_to(foxy.global_position)
	check(d1 > d0 + 0.8, "đạn cường hóa đẩy lùi quái (%.2fm → %.2fm)" % [d0, d1])
	foxy.set_gun_enhanced(false)
	aim_mob.queue_free()

	# --- Hold_gun → nòng sáng → Knockup_gun Kameha xuyên thấu ---
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	var line_mobs: Array[LowPolyMob] = []
	var line_hp: Array[float] = []
	for z in [7.0, 10.0, 13.0]:
		var m := _make_mob(Vector3(0.0, 0.05, z), 200.0)
		line_mobs.append(m)
		line_hp.append(m.hp)
	await frames(3)
	Input.action_press("attack")
	await frames(36)
	check(state() == "hold" and ap.current_animation == "Hold_gun", "cầm Gun giữ chuột trái phát Hold_gun (anim=%s)" % ap.current_animation)
	check(not foxy.is_gun_barrel_glowing, "giữ chưa đủ 1s nòng súng chưa sáng")
	await frames(36)
	check(foxy.is_gun_barrel_glowing and foxy.gun_barrel_glow_node != null and foxy.gun_barrel_glow_node.visible, "giữ quá 1s nòng súng phát sáng nhẹ")
	Input.action_release("attack")
	await frames(2)
	check(state() == "knockup" and ap.current_animation == "Knockup_gun", "thả sau 1s phát Knockup_gun (anim=%s)" % ap.current_animation)
	check(not foxy.is_gun_barrel_glowing, "thả chuột tắt sáng nòng súng")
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
	for m in line_mobs:
		m.queue_free()

	# --- Dash_gun → Gun_dash xoay tròn spam đạn ---
	await reset_at(Vector3(0, 0, 4.0), Vector3.BACK)
	var ring_mobs: Array[LowPolyMob] = []
	var ring_hp: Array[float] = []
	for p in [Vector3(-4.0, 0.05, 8.0), Vector3(4.0, 0.05, 8.0), Vector3(0.0, 0.05, -1.0)]:
		var m := _make_mob(p, 200.0)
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
