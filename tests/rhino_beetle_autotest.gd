extends SceneTree
# Kiểm tra Bọ sừng huyết tinh (tinh anh map Rừng) trong levels/forest/forest_main.tscn (đấu trường khu 5, đợt 4).
# Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/rhino_beetle_autotest.gd
# Kiểm: có trong đợt 4 (ẩn tới lượt) · báo đòn ("!" + vệt đỏ) · húc trúng · gọi ấu trùng bay về phía Foxy và cắn ·
#       ấu trùng tự tan · hạ được bọ sừng · model dùng màu đỉnh (bóng khe) làm albedo.

var lvl: Node3D
var p: CharacterBody3D
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	lvl = load("res://levels/forest/forest_main.tscn").instantiate()
	get_root().add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	await frames(10)
	var b: ForestEnemy = lvl.get_node("Gameplay/Z5_DauTruong/Arena/Wave4/RhinoBeetle0")
	check(b != null and b is ForestRhinoBeetle, "Bọ sừng nằm trong đợt 4 của đấu trường khu 5")
	check(not b.active, "chưa tới lượt thì ẩn")
	check(b.model != null and b.anim != null and b.anim.has_animation(&"Summon"), "nạp model + clip Summon")
	var mi := b.model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	# thân gộp 1 lần vẽ (EnemyBody): màu đỉnh nướng vào mesh gộp, shader đọc COLOR; không gộp thì vật liệu gốc bật màu đỉnh
	var body := preload("res://entities/enemies/enemy_body.gd")
	var mat: Material = mi.material_override if mi.material_override else mi.get_active_material(0)
	var merged := mat is ShaderMaterial and (mat as ShaderMaterial).shader == body.SHADER
	check(merged or (mat is BaseMaterial3D and (mat as BaseMaterial3D).vertex_color_use_as_albedo), "thân dùng màu đỉnh (bóng khe) làm albedo")
	# Cho đấu trường "chạy tới đợt 4": bật thẳng con bọ, đặt Foxy trước mặt nó
	b.spawn_in()
	b.sleep_distance = 0.0
	await frames(30)
	var hp: PlayerHealth = p.get_node("Health")
	hp.heal_full()
	p.global_position = b.global_position + Vector3(0, 0.3, 3.0)   # 12/2026: chỉ húc khi Foxy áp sát (< 4 m)
	p.velocity = Vector3.ZERO
	b._summon_cd = 99.0       # đòn đầu: húc
	b._dive_cd = 99.0
	var saw_alert := false
	var saw_lane := false
	var saw_pose := false
	var hit := false
	var hp0 := hp.hp
	for i in 300:
		await frames(2)
		if b.state == ForestEnemy.State.WINDUP:
			saw_alert = saw_alert or b.is_alert_visible()
			saw_lane = saw_lane or (b._warn_lane != null and b._warn_lane.visible)
			saw_pose = saw_pose or (b._pose != null and b._pose.rotation.x < -0.05)
		if hp.hp < hp0:
			hit = true
			break
		p.velocity = Vector3.ZERO
	check(saw_alert and saw_pose and not saw_lane, "báo đòn húc: dấu ! + ngả người lấy đà, không vệt đỏ (%s, %s, %s)" % [saw_alert, saw_pose, saw_lane])
	check(hit, "húc sừng trúng Foxy đứng yên (máu %d → %d)" % [hp0, hp.hp])
	# Kỹ năng: gọi ấu trùng
	await frames(120)
	hp.heal_full()
	p.global_position = b.global_position + Vector3(0, 0.3, 5.0)
	b._summon_cd = 0.0
	var larvae: Array = []
	for i in 400:
		await frames(2)
		larvae = b.get_parent().get_children().filter(func(n): return n is ForestBeetleLarva)
		if larvae.size() > 0:
			break
	check(larvae.size() == b.larva_count, "gọi ra %d ấu trùng (%d)" % [b.larva_count, larvae.size()])
	var l0: Node3D = larvae[0] if larvae.size() > 0 else null
	var d0 := l0.global_position.distance_to(p.global_position) if l0 else 0.0
	hp0 = hp.hp
	var bitten := false
	for i in 240:
		await frames(2)
		p.velocity = Vector3.ZERO
		if hp.hp < hp0:
			bitten = true
			break
	check(bitten, "ấu trùng bay tới cắn Foxy (cách ban đầu %.1f m)" % d0)
	b.set_active(false)        # tạm cất bọ sừng để nó không thả đợt ấu trùng mới trong lúc chờ
	await frames(60 * 9)
	b.set_active(true)
	var left := b.get_parent().get_children().filter(func(n): return n is ForestBeetleLarva and is_instance_valid(n))
	check(left.is_empty(), "ấu trùng tự tan / cắn xong tan (còn %d)" % left.size())
	# Hạ bọ sừng
	p.global_position = b.global_position + Vector3(0, 0.3, 20.0)
	var n := 0
	while is_instance_valid(b) and not b.is_dead() and n < 80:
		b.take_hit(10.0, b.forward())
		n += 1
		await frames(6)
	check(is_instance_valid(b) == false or b.is_dead(), "hạ bọ sừng sau %d nhát" % n)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
