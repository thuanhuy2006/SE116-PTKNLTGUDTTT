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

	release_all()
	print("\nKẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	scene.free()
	quit(1 if failures.size() > 0 else 0)
