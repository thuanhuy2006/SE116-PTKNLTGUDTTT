extends SceneTree

## Kiểm thử tự động hệ thống VFX cảm giác chiến đấu & hiệu ứng màn hình (CombatFeelVfx):
## 1. Cấu trúc ScreenVfxLayer (layer 0, nằm dưới GameHud, không chặn chuột, tự ẩn khi nhàn rỗi).
## 2. Hitstop (khựng khung hình) khi nhân vật bị đánh trúng & khi đánh trúng quái + tự khôi phục time_scale=1.0.
## 3. Hiệu ứng tơ nhện trắng + làm mờ rìa màn hình khi bị Nhện rừng (ForestSpider) bắn trúng.
## 4. Hiệu ứng viền đỏ cảnh báo khi máu thấp (<= 35% HP), mạnh dần khi HP cực thấp và tắt khi hồi máu.
## 5. Nháy hồi máu, sương độc vũng độc và bụi tiếp đất sau nhảy.

var passed := 0
var failed := 0
var failures: Array[String] = []
var scene: Node3D
var foxy: Foxy3D


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS  ", msg)
	else:
		failed += 1
		failures.append(msg)
		print("  FAIL  ", msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	scene = load("res://tests/foxy_3d_test.tscn").instantiate()
	root.add_child(scene)
	foxy = scene.get_node("Foxy3D") as Foxy3D
	# Đặt max_health = 100 giống các màn chơi thật (forest / desert / swamp)
	foxy.max_health = 100
	foxy.health_node.max_hp = 100
	foxy.health_node.hp = 100
	foxy.health = 100
	foxy.combat_vfx.update_health(100, 100)
	await frames(6)

	print("[1] Khởi tạo CombatFeelVfx & ScreenVfxOverlay")
	var cv := foxy.combat_vfx
	var layer := cv.get_node_or_null("ScreenVfxLayer") as CanvasLayer if cv != null else null
	var rect := layer.get_node_or_null("ScreenVfxOverlay") as ColorRect if layer != null else null
	var mat := rect.material as ShaderMaterial if rect != null else null
	check(cv != null and layer != null and rect != null and mat != null and mat.shader != null,
		"Gắn đủ CombatFeelVfx + ScreenVfxLayer + ScreenVfxOverlay + ShaderMaterial")
	check(layer != null and layer.layer == 0 and rect != null and rect.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"ScreenVfxLayer nằm ở layer 0 (dưới GameHud) và không chặn tương tác chuột")
	var st0 := foxy.get_screen_vfx_state()
	check(not bool(st0["overlay_visible"]) and float(st0["low_hp_amount"]) < 0.01 and float(st0["web_amount"]) < 0.01,
		"Khi đầy máu và không dính hiệu ứng: overlay tự ẩn (visible=%s)" % str(st0["overlay_visible"]))

	print("[2] Hitstop (khựng khung hình) & nháy đỏ khi nhân vật bị đánh trúng")
	foxy.global_position = Vector3(0.0, 0.0, 4.0)
	foxy.health_node.set("_invuln", 0.0)
	var sparks_before := int(foxy.get_screen_vfx_state()["hit_spark_count"])
	foxy.health_node.damage(20, foxy.global_position + Vector3(1.0, 0.0, 0.0))
	var ts_on_hit := Engine.time_scale
	var st_hit := foxy.get_screen_vfx_state()
	check(ts_on_hit < 0.25 and bool(st_hit["hitstop_active"]) and int(st_hit["player_hurt_hitstop_count"]) >= 1,
		"Nhân vật trúng đòn kích hoạt khựng khung hình (time_scale=%.3f, count=%d)" % [ts_on_hit, int(st_hit["player_hurt_hitstop_count"])])
	check(float(st_hit["damage_flash"]) > 0.7 and int(st_hit["hit_spark_count"]) > sparks_before,
		"Nhân vật trúng đòn nháy viền đỏ (flash=%.2f) và bật tia lửa va chạm 3D" % float(st_hit["damage_flash"]))
	await frames(10)
	check(is_equal_approx(Engine.time_scale, 1.0) and not bool(foxy.get_screen_vfx_state()["hitstop_active"]),
		"Sau hitstop tự khôi phục Engine.time_scale = 1.0 (thực tế: %.3f)" % Engine.time_scale)

	print("[3] Hitstop & tia lửa va chạm khi đánh trúng quái")
	foxy.revive()
	foxy.knockback_timer = 0.0
	foxy.fsm.change_state(foxy.fsm.states.idle)
	foxy.global_position = Vector3(0.0, 0.0, 4.0)
	foxy.face_direction(Vector3.BACK, true)
	foxy.switch_weapon(Foxy3D.WEAPON_SWORD)
	await frames(6)
	var mob := LowPolyMob.new()
	mob.mob_type = LowPolyMob.MobType.THORN_BRUTE
	scene.add_child(mob)
	mob.max_hp = 500.0
	mob.hp = 500.0
	mob.speed = 0.0
	mob.global_position = Vector3(0.0, 0.05, 5.3)
	await frames(3)
	var enemy_hs_before := int(foxy.get_screen_vfx_state()["enemy_hit_hitstop_count"])
	var spark_e_before := int(foxy.get_screen_vfx_state()["hit_spark_count"])
	var saw_enemy_slowdown := false
	Input.action_press("attack")
	await frames(2)
	Input.action_release("attack")
	for _i in range(28):
		if Engine.time_scale < 0.25:
			saw_enemy_slowdown = true
		await process_frame
	await frames(10)
	var st_atk := foxy.get_screen_vfx_state()
	check(saw_enemy_slowdown and int(st_atk["enemy_hit_hitstop_count"]) > enemy_hs_before,
		"Đánh trúng quái kích hoạt hitstop khựng đòn (enemy_hitstop=%d)" % int(st_atk["enemy_hit_hitstop_count"]))
	check(int(st_atk["hit_spark_count"]) > spark_e_before and is_equal_approx(Engine.time_scale, 1.0),
		"Đánh trúng quái bật tia lửa 3D và trả time_scale về 1.0 (sparks=%d)" % int(st_atk["hit_spark_count"]))
	mob.queue_free()
	await frames(3)

	print("[4] Nhện rừng phun tơ trúng → phủ tơ trắng & làm mờ rìa màn hình")
	foxy.revive()
	foxy.knockback_timer = 0.0
	foxy.fsm.change_state(foxy.fsm.states.idle)
	foxy.global_position = Vector3(0.0, 0.0, 4.0)
	await frames(4)
	var spider := ForestSpider.new()
	scene.add_child(spider)
	spider.global_position = Vector3(0.0, 0.05, 7.5)
	await frames(3)
	spider.web_hit(foxy)
	spider.queue_free()
	await frames(12)
	var st_web := foxy.get_screen_vfx_state()
	check(bool(st_web["overlay_visible"]) and float(st_web["web_amount"]) > 0.7 and float(st_web["web_blur_strength"]) > 0.6,
		"Trúng tơ nhện hiện tơ trắng & làm mờ rìa màn hình (web=%.2f, blur=%.2f)" % [float(st_web["web_amount"]), float(st_web["web_blur_strength"])])
	# Đợi hết thời gian tơ (~2.0s) + tan dần (~0.6s)
	await frames(175)
	var st_web_end := foxy.get_screen_vfx_state()
	check(float(st_web_end["web_amount"]) < 0.02 and float(st_web_end["web_blur_strength"]) < 0.02,
		"Hết thời gian dính tơ, lớp tơ & làm mờ tự tan sạch (web=%.2f)" % float(st_web_end["web_amount"]))
	await frames(3)

	print("[5] Viền đỏ cảnh báo khi máu thấp & hiệu ứng hồi máu")
	foxy.revive()
	await frames(6)
	foxy.health_node.set("_invuln", 0.0)
	foxy.health_node.damage(70, foxy.global_position + Vector3(1.0, 0.0, 0.0)) # 100 -> 30 HP (30% <= 35%)
	await frames(32)
	var st_low1 := foxy.get_screen_vfx_state()
	check(bool(st_low1["overlay_visible"]) and float(st_low1["low_hp_amount"]) >= 0.45,
		"Máu thấp 30%% hiện viền đỏ xung quanh màn hình (low_hp=%.2f)" % float(st_low1["low_hp_amount"]))
	foxy.health_node.set("_invuln", 0.0)
	foxy.health_node.damage(20, foxy.global_position + Vector3(1.0, 0.0, 0.0)) # 30 -> 10 HP (10%)
	await frames(32)
	var st_low2 := foxy.get_screen_vfx_state()
	check(float(st_low2["low_hp_amount"]) > float(st_low1["low_hp_amount"]) + 0.15,
		"Máu cực thấp 10%% viền đỏ đậm hơn rõ rệt (%.2f -> %.2f)" % [float(st_low1["low_hp_amount"]), float(st_low2["low_hp_amount"])])
	# Hồi đầy máu → bật ánh hồi máu và tắt viền đỏ máu thấp
	foxy.health_node.heal_full()
	await frames(3)
	var st_heal := foxy.get_screen_vfx_state()
	check(float(st_heal["heal_flash"]) > 0.4,
		"Hồi máu kích hoạt ánh sáng viền hồi phục (heal_flash=%.2f)" % float(st_heal["heal_flash"]))
	await frames(45)
	var st_clean := foxy.get_screen_vfx_state()
	check(float(st_clean["low_hp_amount"]) < 0.02 and not bool(st_clean["overlay_visible"]),
		"Sau khi hồi đầy máu, viền đỏ máu thấp tắt hẳn và overlay ẩn đi")

	print("[6] Sương độc vũng độc & bụi tiếp đất khi nhảy")
	foxy.trigger_poison_screen_effect(0.55)
	await frames(14)
	check(float(foxy.get_screen_vfx_state()["poison_amount"]) > 0.4,
		"Đứng trong vũng độc hiện sương độc rìa màn hình (poison=%.2f)" % float(foxy.get_screen_vfx_state()["poison_amount"]))
	await frames(75)
	check(float(foxy.get_screen_vfx_state()["poison_amount"]) < 0.02,
		"Rời vũng độc sương độc tự tan sạch")

	var dust_before := int(foxy.get_screen_vfx_state()["landing_dust_count"])
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	for _i in range(90):
		await physics_frame
		if int(foxy.get_screen_vfx_state()["landing_dust_count"]) > dust_before:
			break
	check(int(foxy.get_screen_vfx_state()["landing_dust_count"]) > dust_before,
		"Tiếp đất sau cú nhảy tạo vòng bụi 3D dưới chân (dust=%d)" % int(foxy.get_screen_vfx_state()["landing_dust_count"]))

	print("\nKẾT QUẢ COMBAT VFX: %d PASS, %d FAIL" % [passed, failed])
	for f in failures:
		print("  - ", f)
	quit(0 if failed == 0 else 1)
