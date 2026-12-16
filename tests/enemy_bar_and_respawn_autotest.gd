extends SceneTree

## Tự kiểm tra:
## 1. Thanh máu quái (thường & tinh anh) không dùng billboard_mode làm vỡ scale thành ô vuông khổng lồ.
## 2. Quái tự hồi sinh về `home` khi rơi vào nước / deadzone (KillZone), dung nham (LavaHazardZone, LavaFlow),
##    rơi sâu khỏi map, hoặc kẹt vào tường / đất, đồng thời không hồi sinh nhầm khi đứng dưới trần hang.
## Chạy:
##   godot --headless --fixed-fps 60 --path . --script res://tests/enemy_bar_and_respawn_autotest.gd

const RABBIT_SCRIPT := preload("res://entities/enemies/forest/rabbit.gd")
const WOLF_SCRIPT := preload("res://entities/enemies/forest/night_wolf.gd")
const FROG_SCRIPT := preload("res://entities/enemies/swamp/swamp_poison_frog.gd")

var fails := 0
var arena: Node3D


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _make_box_body(pos: Vector3, size: Vector3, layer: int = 1) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = layer
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	sb.add_child(cs)
	arena.add_child(sb)
	sb.global_position = pos
	return sb


func _spawn(script: Script, at: Vector3) -> ForestEnemy:
	var e := script.new() as ForestEnemy
	e.use_type_stats = false
	e.sleep_distance = 0.0
	e.patrol_radius = 0.0
	e.detect_radius = 0.0
	arena.add_child(e)
	e.global_position = at
	e.home = at
	return e


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	arena = Node3D.new()
	root.add_child(arena)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 12.0, 10.0)
	cam.look_at_from_position(cam.position, Vector3.ZERO, Vector3.UP)
	arena.add_child(cam)
	cam.current = true

	# Sàn phẳng ở y = 0
	_make_box_body(Vector3(0.0, -0.5, 0.0), Vector3(80.0, 1.0, 80.0), 1)
	await frames(2)

	print("== 1. Thanh máu quái không bị ô vuông billboard ==")
	var rabbit := _spawn(RABBIT_SCRIPT, Vector3(-4.0, 0.05, 0.0))
	var wolf := _spawn(WOLF_SCRIPT, Vector3(4.0, 0.05, 0.0))
	await frames(3)
	rabbit.hp = rabbit.max_hp * 0.5
	rabbit._update_bar()
	wolf.hp = wolf.max_hp * 0.5
	wolf._update_bar()

	for tag_e in [["Thỏ thường", rabbit], ["Sói tinh anh", wolf]]:
		var label: String = tag_e[0]
		var e: ForestEnemy = tag_e[1]
		var bar := e.get_node_or_null("HpBar") as Node3D
		var bg := bar.get_node_or_null("Bg") as MeshInstance3D if bar else null
		var fill := bar.get_node_or_null("Fill") as MeshInstance3D if bar else null
		var bm := bg.material_override as StandardMaterial3D if bg else null
		var fm := fill.material_override as StandardMaterial3D if fill else null
		check(bar != null and bg != null and fill != null, "%s có HpBar/Bg/Fill" % label)
		check(bm != null and bm.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED, "%s Bg tắt billboard_mode" % label)
		check(fm != null and fm.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED, "%s Fill tắt billboard_mode" % label)
		check(bm != null and bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "%s Bg bật transparency alpha" % label)
		check(fm != null and fm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "%s Fill bật transparency alpha" % label)
		check(fill != null and fill.scale.y <= 0.1 and absf(fill.scale.x - 0.94 * 0.5) < 0.02, "%s Fill giữ đúng tỉ lệ thanh máu (%s)" % [label, str(fill.scale if fill else Vector3.ZERO)])

	print("== 2. KillZone nước & vực hồi sinh quái, giữ nguyên máu ==")
	var kz_water := KillZone.new()
	kz_water.name = "WaterKillZone"
	kz_water.fall_kind = "water"
	var kz_cs := CollisionShape3D.new()
	var kz_box := BoxShape3D.new()
	kz_box.size = Vector3(4.0, 3.0, 4.0)
	kz_cs.shape = kz_box
	kz_water.add_child(kz_cs)
	arena.add_child(kz_water)
	kz_water.global_position = Vector3(-16.0, 0.5, 0.0)
	check((kz_water.collision_mask & 4) != 0, "KillZone bật mask layer 3 (quái)")

	rabbit.hp = 12.0
	rabbit.global_position = Vector3(-16.0, 0.5, 0.0)
	await frames(6)
	check(rabbit.global_position.distance_to(rabbit.home) < 0.8, "Quái rơi vào KillZone nước tự về home")
	check(absf(rabbit.hp - 12.0) < 0.01, "Quái hồi sinh về home giữ nguyên máu hiện tại (12)")

	var kz_void := KillZone.new()
	kz_void.name = "VoidKillZone"
	kz_void.fall_kind = "void"
	var kv_cs := CollisionShape3D.new()
	var kv_box := BoxShape3D.new()
	kv_box.size = Vector3(4.0, 3.0, 4.0)
	kv_cs.shape = kv_box
	kz_void.add_child(kv_cs)
	arena.add_child(kz_void)
	kz_void.global_position = Vector3(-22.0, 0.5, 0.0)
	await frames(45) # đợi hết _respawn_cd 0.6 s
	rabbit.global_position = Vector3(-22.0, 0.5, 0.0)
	await frames(6)
	check(rabbit.global_position.distance_to(rabbit.home) < 0.8, "Quái rơi vào KillZone deadzone tự về home")

	print("== 3. LavaHazardZone & LavaFlow hồi sinh quái ==")
	var lhz := LavaHazardZone.new()
	var lh_cs := CollisionShape3D.new()
	var lh_box := BoxShape3D.new()
	lh_box.size = Vector3(4.0, 3.0, 4.0)
	lh_cs.shape = lh_box
	lhz.add_child(lh_cs)
	arena.add_child(lhz)
	lhz.global_position = Vector3(16.0, 0.5, 0.0)
	check((lhz.collision_mask & 4) != 0, "LavaHazardZone bật mask layer 3 (quái)")

	await frames(45)
	rabbit.global_position = Vector3(16.0, 0.5, 0.0)
	await frames(6)
	check(rabbit.global_position.distance_to(rabbit.home) < 0.8, "Quái chạm LavaHazardZone tự về home")

	var lf := LavaFlow.new()
	lf.points = PackedVector3Array([Vector3(-2.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.0)])
	lf.width = 3.0
	arena.add_child(lf)
	lf.global_position = Vector3(24.0, 0.0, 0.0)
	check((lf.collision_mask & 4) != 0, "LavaFlow bật mask layer 3 (quái)")

	await frames(45)
	rabbit.global_position = Vector3(24.0, 0.2, 0.0)
	await frames(6)
	check(rabbit.global_position.distance_to(rabbit.home) < 0.8, "Quái chạm LavaFlow tự về home")

	print("== 4. Rơi sâu dưới home.y - 12 m tự về home ==")
	await frames(45)
	rabbit.global_position = Vector3(rabbit.home.x, rabbit.home.y - 13.0, rabbit.home.z)
	await frames(3)
	check(rabbit.global_position.distance_to(rabbit.home) < 0.8, "Quái rơi sâu dưới vực tự về home")

	print("== 5. Kẹt trong tường / khối đặc tự về home ==")
	var wall_box := _make_box_body(Vector3(0.0, 1.0, -14.0), Vector3(4.0, 3.0, 4.0), 1)
	await frames(45)
	rabbit.global_position = Vector3(0.0, 0.2, -14.0)
	await frames(70) # > EMBED_STUCK_TIME (0.75 s) + HAZARD_CHECK_INTERVAL
	check(rabbit.global_position.distance_to(rabbit.home) < 0.8, "Quái kẹt trong tường/khối đặc tự về home")
	wall_box.queue_free()

	print("== 6. Đứng dưới trần hang thấp (+2.5 m) KHÔNG hồi sinh nhầm ==")
	_make_box_body(Vector3(10.0, 2.9, 10.0), Vector3(8.0, 0.8, 8.0), 1) # đáy trần ở y = 2.5 m
	var cave_wolf := _spawn(WOLF_SCRIPT, Vector3(10.0, 0.05, 10.0))
	await frames(3)
	cave_wolf.global_position = Vector3(11.5, 0.05, 10.0)
	await frames(75)
	check(cave_wolf.global_position.distance_to(Vector3(11.5, 0.05, 10.0)) < 0.5, "Quái đứng dưới trần hang +2.5 m không bị hồi sinh nhầm")

	print("== 7. Trường hợp miễn trừ (Ếch lặn & Boss) ==")
	var frog := _spawn(FROG_SCRIPT, Vector3(-10.0, 0.05, 10.0))
	var boss_rabbit := _spawn(RABBIT_SCRIPT, Vector3(-12.0, 0.05, 10.0))
	boss_rabbit.add_to_group("boss")
	await frames(3)
	check(not frog.can_hazard_respawn(), "SwampPoisonFrog không tự hồi sinh khỏi nước")
	check(not boss_rabbit.can_hazard_respawn(), "Node thuộc group boss không tự kích hoạt respawn_to_home")

	arena.queue_free()
	await frames(2)
	if fails > 0:
		printerr("ENEMY BAR & RESPAWN AUTOTEST FAILED (%d fails)" % fails)
		quit(1)
		return
	print("ENEMY BAR & RESPAWN AUTOTEST PASSED")
	quit(0)
