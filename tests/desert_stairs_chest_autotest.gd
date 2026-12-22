extends SceneTree

## Map Sa mạc: (1) đi bộ (chỉ giữ phím hướng, không nhảy) lên được mọi cầu thang + bậc thềm Đền Cổ Sa Thạch phía bắc;
## (2) mọi bãi quái có rương thưởng: hạ hết quái → rương hết phong ấn, kể cả khi Hổ mang cồn cát lột da
## ("xác rắn" còn nằm đó lúc hạ con thật – trước đây xác rắn bị đếm là quái, tan đi không báo → rương kẹt khóa).
## Rắn cát ngụy trang còn sót lại cuối đợt phải tự chui ra.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/desert_stairs_chest_autotest.gd

const SCENE := "res://levels/desert/desert.tscn"
const KEYS := {"N": &"up", "S": &"down", "E": &"right", "W": &"left"}
## Tâm Đền Cổ Sa Thạch
const TEMPLE := Vector3(14.0, 13.0, -68.5)
var lv: Node3D
var p: CharacterBody3D
var _fails := 0


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func put(v: Vector3) -> void:
	p.global_position = v
	p.velocity = Vector3.ZERO
	await frames(20)


## Giữ phím hướng `dir` tối đa `sec` giây, tới khi đi được `dist` mét → quãng đã đi theo hướng đó
func hold(dir: String, dist: float, sec: float) -> float:
	var d: Vector3 = {"N": Vector3.FORWARD, "S": Vector3.BACK, "E": Vector3.RIGHT, "W": Vector3.LEFT}[dir]
	var a := p.global_position
	Input.action_press(KEYS[dir])
	var got := 0.0
	for i in int(sec * 60.0):
		await physics_frame
		got = (p.global_position - a).dot(d)
		if got >= dist:
			break
	Input.action_release(KEYS[dir])
	await frames(10)
	return got


func _run() -> void:
	lv = (load(SCENE) as PackedScene).instantiate()
	root.add_child(lv)
	await frames(20)
	p = get_first_node_in_group("player")
	p.set("camera_focus_enabled", false)
	var hp := p.get_node("Health")
	hp.set("immune", true)
	# cổng câu đố chắn ngay đầu / giữa cầu thang: bỏ đi, ở đây chỉ kiểm tra bậc
	for g in ["Gate_WatchtowerBasin", "Gate_TempleDescent"]:
		lv.get_node("Gameplay/Progression/" + g).queue_free()
	await _stairs()
	await _temple()
	await _chests()
	print("DESERT_STAIRS_CHEST %s (%d lỗi)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(_fails)


func _stairs() -> void:
	for st in lv.get_node("Stairs").get_children():
		var s := st as Node3D
		var up := -s.global_transform.basis.z
		var side := s.global_transform.basis.x
		var dir := ("E" if up.x > 0.0 else "W") if absf(up.x) > 0.5 else ("S" if up.z > 0.0 else "N")
		var back: String = {"N": "S", "S": "N", "E": "W", "W": "E"}[dir]
		var len_m: float = s.get("stair_length")
		var h: float = s.get("stair_height")
		for k: float in [-0.3, 0.0, 0.3]:
			var lane: Vector3 = side * k * float(s.get("stair_width"))
			await put(s.global_position + lane - up * (len_m * 0.5 + 0.9) + Vector3.UP * 0.6)
			var y0 := p.global_position.y
			var got := await hold(dir, len_m + 1.8, 5.0)
			check("%s_len_%.1f" % [s.name, k], got >= len_m + 1.7 and p.global_position.y > s.global_position.y + h - 0.3,
				"đi %.2f / %.2f m, y %.2f → %.2f (đỉnh %.2f) tại %s" % [got, len_m + 1.8, y0, p.global_position.y, s.global_position.y + h, p.global_position])
			var down := await hold(back, len_m + 1.0, 5.0)
			check("%s_xuong_%.1f" % [s.name, k], down >= len_m + 0.9, "đi %.2f m" % down)


func _temple() -> void:
	for x: float in [-2.4, -1.2, 0.0, 1.2, 2.4]:
		await put(TEMPLE + Vector3(x, 0.6, 8.6))
		var got := await hold("N", 5.6, 4.0)
		check("den_len_%.1f" % x, got >= 5.5 and p.global_position.y > TEMPLE.y + 0.8,
			"đi %.2f m, y %.2f, tại %s" % [got, p.global_position.y, p.global_position])
		var down := await hold("S", 5.0, 4.0)
		check("den_xuong_%.1f" % x, down >= 4.9 and p.global_position.y < TEMPLE.y + 0.3, "đi %.2f m, y %.2f" % [down, p.global_position.y])


	# bệ thờ trong đền (chỗ đặt rương): từ sảnh đi thẳng lên, không nhảy
	for x: float in [-0.9, 0.9]:
		await put(TEMPLE + Vector3(x, 1.6, 0.5))
		await hold("N", 3.4, 3.0)
		check("be_tho_len_%.1f" % x, p.global_position.y > TEMPLE.y + 1.3, "y %.2f, tại %s" % [p.global_position.y, p.global_position])


func _chests() -> void:
	for a in lv.get_node("Gameplay/Arenas").get_children():
		# so đường dẫn script thay vì `is ArenaEncounter` (script dùng autoload không biên dịch được khi chạy `--script`)
		var sc := a.get_script() as Script
		if sc == null or not sc.resource_path.ends_with("components/arena_encounter.gd") or a.get("reward_gates").is_empty():
			continue
		var chest := a.get_node(a.reward_gates[0])
		await put(a.global_position + Vector3.UP * 0.5)
		var molted := false
		a.start()
		for f in 60 * 40:
			await physics_frame
			p.global_position = a.global_position + Vector3(0, 0.5, 0)
			p.velocity = Vector3.ZERO
			if a.done:
				break
			if f % 30 != 0 or a.wave < 0:
				continue
			# quái thường trước, Hổ mang sau cùng (lúc đó xác rắn là con duy nhất còn lại trong đợt)
			var list: Array = a._waves[a.wave].get_children()
			var others := list.any(func(x: Node) -> bool: return x.has_method("take_hit") and not x.is_dead() and x.get("is_skin") == null)
			var boss_snake := list.any(func(x: Node) -> bool: return x.get("is_skin") == false and not x.is_dead())
			for e in list:
				if boss_snake and e.has_method("wake_ambush") and e.get("is_skin") == null and e.is_ambush_hidden():
					e.wake_ambush()   # rắn ngụy trang tự chui ra đã kiểm ở Arena04
				if not e.has_method("take_hit") or e.is_dead() or not e.is_in_group("enemy"):
					continue
				if e.get("is_skin") == true:
					continue   # người chơi không đụng tới xác rắn – nó tự tan
				if e.get("is_skin") != null and others:
					continue
				if e.get("is_skin") != null and not e.get("_summoned") and e.hp > e.max_hp * 0.5:
					e.hp = e.max_hp * 0.45   # tụt dưới nửa máu → lột da, hạ con thật ở lượt sau
					e.take_hit(1.0, p.global_position)
					molted = true
				else:
					e.hp = 0.5
					e.take_hit(50.0, p.global_position)
		await frames(10)
		var left := []
		if a.wave >= 0 and a.wave < a._waves.size():
			for e in a._waves[a.wave].get_children():
				left.append("%s dead=%s" % [e.name, e.get("state")])
		check("ruong_%s" % a.name, a.done and not chest.is_locked, "đợt %d, còn %s%s" % [a.wave + 1, left, " (Hổ mang đã lột da)" if molted else ""])
