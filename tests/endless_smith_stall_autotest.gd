extends SceneTree

## Kiểm tra quầy Bác Thợ Rèn ngoài cổng Bắc của Đấu trường Vô Tận (entities/endless/endless_smith_stall.gd):
## xong bước chọn / xong trận → cổng hạ, Cửa hàng chưa mở; Foxy vào vòng sáng → mở; đóng rồi phải ra khỏi vòng mới mở
## lại; "Ra sân!" → cổng đóng, quái ra xa Foxy; trận Vệ Thần → Foxy về giữa sân; quầy nhẹ, không đèn, không cản sân.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_smith_stall_autotest.gd

const ARENA := "res://levels/endless/endless_arena.tscn"
const SHOP := "res://ui/endless/endless_shop_overlay.tscn"

var passes := 0
var failures: Array[String] = []
var erm: Node
var sm: Node
var arena: Node3D
var stall: Node3D
var player: Node3D
var _backup := {}


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
	else:
		failures.append(label)
	print("  PASS  " if cond else "  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	erm = root.get_node("EndlessRunManager")
	sm = root.get_node("SaveManager")
	_sections(true)
	erm.start_new_run(11)
	arena = (load(ARENA) as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	await frames(5)
	stall = arena.get_node_or_null("SmithStall")
	player = arena.get_node("Player")
	check(stall != null, "sân có quầy SmithStall")
	if stall != null:
		await t_light()
		await t_prepare()
		await t_ring()
		await t_round()
		await t_golem()
		t_spawn_far()
	arena.free()
	paused = false
	erm.leave_run()
	_sections(false)
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	quit(0 if failures.is_empty() else 1)


## Cất / trả lại run đang lưu của người chơi.
func _sections(save: bool) -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
		if save:
			_backup[sec] = {}
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				if save:
					_backup[sec][k] = cfg.get_value(sec, k)
				sm.set_value(sec, k, null)
		if not save:
			for k in _backup[sec]:
				sm.set_value(sec, k, _backup[sec][k])


func _shop() -> Control:
	var layer := arena.get_node_or_null("EndlessUI")
	if layer != null:
		for c in layer.get_children():
			if c.scene_file_path == SHOP:
				return c
	return null


func _shop_open() -> bool:
	return _shop() != null and bool(_shop().get("is_open"))


func _put(p: Vector3) -> void:
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _gate_y() -> float:
	return (arena.get_node("GuardianArena/GateNorth") as Node3D).position.y


func t_light() -> void:
	print("[1] Quầy nhẹ, không đèn, không cản vùng đánh")
	var draws := 0
	for m: MeshInstance3D in stall.find_children("*", "MeshInstance3D", true, false):
		draws += m.mesh.get_surface_count() if m.mesh != null and (m.visible or m.name == "Ring") else 0
	draws += stall.find_children("*", "CPUParticles3D", true, false).size() + stall.find_children("*", "Sprite3D", true, false).size()
	check(draws <= 10, "quầy ≤ 10 lần vẽ (%d)" % draws)
	check(stall.find_children("*", "Light3D", true, false).is_empty(), "không thêm đèn")
	var near := INF
	for c: CollisionShape3D in stall.find_children("*", "CollisionShape3D", true, false):
		near = minf(near, Vector2(c.global_position.x, c.global_position.z).length())
	check(near > 19.0, "va chạm (nếu có) nằm ngoài tường vô hình (%.1f m)" % near)


func t_prepare() -> void:
	print("[2] Chọn vũ khí / Lõi xong → quầy mở cổng")
	check(not bool(stall.get("is_open")) and is_zero_approx(_gate_y()), "đang chọn vũ khí: cổng đóng")
	arena.call("close_ui")
	erm.choose_weapon(&"Sword")
	erm.choose_augment(0)
	arena.call("open_state_ui")
	await frames(80)
	check(bool(stall.get("is_open")) and _gate_y() < -2.4, "cổng Bắc hạ xuống, quầy mở")
	check(not _shop_open() and not paused, "Cửa hàng chưa tự mở, Foxy đi lại được")


func t_ring() -> void:
	print("[3] Vòng sáng trước quầy")
	var ring: Vector3 = stall.call("ring_center")
	check(Vector2(ring.x, ring.z).length() < 17.0, "vòng sáng nằm trong vùng đi được")
	_put(ring + Vector3(0, 0.1, 0))
	await frames(6)
	check(_shop_open() and paused, "bước vào vòng → Cửa hàng mở")
	_shop().call("close")
	await frames(30)
	check(not _shop_open(), "đóng lúc còn đứng trong vòng → không bật lại")
	_put(ring + Vector3(0, 0.1, 5))
	await frames(6)
	_put(ring + Vector3(0, 0.1, 0))
	await frames(6)
	check(_shop_open(), "ra khỏi vòng rồi vào lại → mở")
	_shop().call("close")
	_put(Vector3(0, 0.1, 4))
	await frames(6)
	check(bool(arena.call("request_shop")) and _shop_open(), "mở từ xa (phím B / nút Túi) vẫn được")


func t_round() -> void:
	print("[4] Ra sân, dọn sạch, quầy mở lại")
	(_shop().find_child("StartButton", true, false) as Button).pressed.emit()
	await frames(80)
	check(erm.state == erm.RunState.COMBAT_WAVE and not bool(stall.get("is_open")) and is_zero_approx(_gate_y()), "Ra sân! → vào trận, cổng đóng")
	_put(stall.call("ring_center") + Vector3(0, 0.1, 0))
	await frames(10)
	check(not _shop_open(), "đang đánh: đứng trước cổng không mở Cửa hàng")
	_put(Vector3(0, 0.1, 4))
	var dir: Node = arena.get_node("WaveDirector")
	dir.set("telegraph_time", 0.05)
	player.get("health_node").set("_invuln", 99999.0)
	for i in 1500:
		await process_frame
		for e in dir.call("alive_enemies"):
			if is_instance_valid(e) and not bool(e.call("is_dead")):
				e.set("hp", 0.0)
				e.call("_die", Vector3.FORWARD)
		if not bool(dir.get("running")):
			break
	await frames(5)
	check(not bool(stall.get("is_open")), "chưa nhặt cục máu: cổng còn đóng")
	if arena.get("heal_orb") != null:
		arena.get("heal_orb").call("collect", player)
	await frames(80)
	check(erm.state == erm.RunState.SHOP and bool(stall.get("is_open")) and not _shop_open(), "nhặt cục máu → cổng mở, Cửa hàng chờ Foxy tới quầy")


func t_golem() -> void:
	print("[5] Trận Vệ Thần trên sân này: Foxy về chỗ xuất phát")
	erm.stage = 2
	erm.stage_boss = &"golem"   # Vệ Thần không còn trong vòng Boss – đặt tay để thử trận Boss ngay trên sân
	erm.round_index = 5
	_put(stall.call("ring_center") + Vector3(0, 0.1, 0))
	await frames(4)
	arena.call("start_round")
	await frames(2)
	var sp: Vector3 = arena.get_node("SpawnPoint").global_position
	check(Vector2(player.global_position.x - sp.x, player.global_position.z - sp.z).length() < 1.5, "Foxy đứng ở SpawnPoint")
	paused = false


func t_spawn_far() -> void:
	print("[6] Quái không hiện sát Foxy")
	var dir: Node = arena.get_node("WaveDirector")
	_put(Vector3(0, 0.1, -15.9))
	var low := INF
	for i in 400:
		var p: Vector3 = dir.call("_pick_spawn_point")
		low = minf(low, Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length())
	check(low >= 6.0, "gần nhất %.1f m ≥ 6 m" % low)
