extends SceneTree

## Kiểm tra tự động hệ 3 Ấn Núi theo nhóm.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/mountain_seals_autotest.gd -- <nhóm|all>

const STAKE_SCENE := "res://entities/objects/mountain/mountain_resonance_stake.tscn"
const FAKE_PLAYER := "res://tests/mountain_seal_fake_player.gd"
const VINES_SCENE := "res://entities/objects/mountain/mountain_hollow_vines.tscn"
const BELL_SCENE := "res://entities/objects/mountain/mountain_chain_bell.tscn"
const ASH_SCENE := "res://entities/objects/mountain/mountain_ash_heap.tscn"
const GATE_SCENE := "res://entities/objects/mountain/caldera_forge_citadel.tscn"
const STONE_SCENE := "res://entities/objects/mountain/basalt_stepping_stone.tscn"
const RUNE_GATE_SCENE := "res://entities/objects/mountain/mountain_rune_gate.tscn"
const RISING_SCRIPT := "res://components/mountain/mountain_rising_stones.gd"
const DIRECTOR_SCRIPT := "res://components/mountain/mountain_seal_director.gd"
const CHEST_SCRIPT := "res://components/pickups/treasure_chest.gd"
const GROUPS := ["stake", "covers", "gate", "director", "savekey"]
var _cleared_count := 0

var passes := 0
var failures: Array[String] = []
var _saved_cleared: Array = []
var _latched_count := 0


func _initialize() -> void:
	var sm := root.get_node_or_null("SaveManager")
	if sm != null and sm.has_method("get_value"):
		_saved_cleared = (sm.call("get_value", "progress_world", "cleared_nodes", []) as Array).duplicate()
		sm.call("set_value", "progress_world", "cleared_nodes", [])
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


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var want: Array = GROUPS if args.is_empty() or args.has("all") else args
	if want.has("stake"):
		await _group_stake()
	if want.has("covers"):
		await _group_covers()
	if want.has("gate"):
		await _group_gate()
	if want.has("director"):
		await _group_director()
	if want.has("savekey"):
		await _group_savekey()
	var sm := root.get_node_or_null("SaveManager")
	if sm != null and sm.has_method("set_value"):
		sm.call("set_value", "progress_world", "cleared_nodes", _saved_cleared)
	print("=== %d PASS / %d FAIL ===" % [passes, failures.size()])
	for f in failures:
		print("  FAILED: ", f)
	quit(1 if not failures.is_empty() else 0)


## Dựng 3 cọc cách nhau 3 m, nối latch_partners, + Foxy giả.
func _make_stakes() -> Dictionary:
	var holder := Node3D.new()
	root.add_child(holder)
	var player := (load(FAKE_PLAYER) as GDScript).new() as CharacterBody3D
	holder.add_child(player)
	var packed := load(STAKE_SCENE) as PackedScene
	var stakes: Array[MountainResonanceStake] = []
	for i in 3:
		var s := packed.instantiate() as MountainResonanceStake
		s.name = "Stake%d" % (i + 1)
		s.position = Vector3(i * 3.0, 0, 0)
		holder.add_child(s)
		stakes.append(s)
	for i in 3:
		for j in 3:
			if i != j:
				stakes[i].latch_partners.append(stakes[i].get_path_to(stakes[j]))
	_latched_count = 0
	for s in stakes:
		s.latched.connect(func() -> void: _latched_count += 1)
	return {"holder": holder, "player": player, "stakes": stakes}


func _group_stake() -> void:
	print("=== stake ===")
	# t_stake_skill_e
	var d := _make_stakes()
	await frames(2)
	var st: Array = d["stakes"]
	for s: MountainResonanceStake in st:
		s.on_hammer_wave_hit(s.global_position, &"hammer_skill_e")
	check(not st[0].is_on and not st[1].is_on and not st[2].is_on, "t_stake_skill_e: Skill E không kích cọc")
	(d["holder"] as Node).queue_free()
	await frames(2)

	# t_stake_single
	d = _make_stakes()
	await frames(2)
	st = d["stakes"]
	st[0].on_tail_hit(Vector3.ZERO, false)
	check(st[0].is_on, "t_stake_single: Búa đập → sáng")
	await frames(390)
	check(not st[0].is_on and not st[0].is_latched, "t_stake_single: hết 6 s tắt, không khóa")
	(d["holder"] as Node).queue_free()
	await frames(2)

	# t_stake_hold
	d = _make_stakes()
	await frames(2)
	st = d["stakes"]
	for s: MountainResonanceStake in st:
		s.on_hammer_wave_hit(s.global_position, &"hammer_hold")
	check(st[0].is_latched and st[1].is_latched and st[2].is_latched, "t_stake_hold: đập tụ lực cả 3 → khóa")
	check(_latched_count == 3, "t_stake_hold: latched phát đúng 3 lần (có %d)" % _latched_count)
	(d["holder"] as Node).queue_free()
	await frames(2)

	# t_stake_sword
	d = _make_stakes()
	await frames(2)
	st = d["stakes"]
	(d["player"] as Node).set("current_weapon", &"Sword")
	st[0].on_tail_hit(Vector3.ZERO, false)
	check(not st[0].is_on, "t_stake_sword: Kiếm không kích cọc")
	(d["holder"] as Node).queue_free()
	await frames(2)

	# t_stake_cover
	d = _make_stakes()
	await frames(2)
	st = d["stakes"]
	var src := GDScript.new()
	src.source_code = "extends Node3D\nvar is_on := false\nvar blocked_hint := \"X\"\n"
	src.reload()
	var cover := Node3D.new()
	cover.set_script(src)
	cover.name = "Cover"
	(d["holder"] as Node).add_child(cover)
	st[2].cover_source = st[2].get_path_to(cover)
	var cover_hud := HudStub.new()
	cover_hud.add_to_group("hud")
	(d["holder"] as Node).add_child(cover_hud)
	for s: MountainResonanceStake in st:
		s.on_hammer_wave_hit(s.global_position, &"hammer_hold")
	check(not st[2].is_on, "t_stake_cover: cọc bị che không sáng")
	check(cover_hud.msgs == ["X"], "t_stake_cover: Búa tụ lực đập cọc bị che → HUD blocked_hint (có %s)" % str(cover_hud.msgs))
	check(not st[0].is_latched and not st[1].is_latched and not st[2].is_latched, "t_stake_cover: chưa cọc nào khóa")
	check(not st[2].can_highlight(), "t_stake_cover: bị che không sáng viền")
	cover.set("is_on", true)
	check(st[2].can_highlight(), "t_stake_cover: gỡ che → sáng viền")
	for s: MountainResonanceStake in st:
		s.on_hammer_wave_hit(s.global_position, &"hammer_hold")
	check(st[0].is_latched and st[1].is_latched and st[2].is_latched, "t_stake_cover: gỡ che → cả 3 khóa")
	(d["holder"] as Node).queue_free()
	await frames(2)

	# t_stake_cover_nohint: vật che không có `blocked_hint` → không hiện "<null>"
	d = _make_stakes()
	await frames(2)
	st = d["stakes"]
	var src2 := GDScript.new()
	src2.source_code = "extends Node3D
var is_on := false
"
	src2.reload()
	var cover2 := Node3D.new()
	cover2.set_script(src2)
	(d["holder"] as Node).add_child(cover2)
	st[0].cover_source = st[0].get_path_to(cover2)
	var hud2 := HudStub.new()
	hud2.add_to_group("hud")
	(d["holder"] as Node).add_child(hud2)
	st[0].on_tail_hit(Vector3.ZERO, false)
	st[0].set("_hint_cd", 0.0)
	st[0].on_hammer_wave_hit(st[0].global_position, &"hammer_hold")
	check(hud2.msgs.is_empty(), "t_stake_cover_nohint: không có blocked_hint → không nhắc (có %s)" % str(hud2.msgs))
	(d["holder"] as Node).queue_free()
	await frames(2)


## Dựng 1 màn dây leo + Foxy giả (cầm `weapon`).
func _make_vines(weapon: StringName) -> Dictionary:
	var holder := Node3D.new()
	root.add_child(holder)
	var player := (load(FAKE_PLAYER) as GDScript).new() as CharacterBody3D
	player.set("current_weapon", weapon)
	holder.add_child(player)
	var v := (load(VINES_SCENE) as PackedScene).instantiate() as StaticBody3D
	holder.add_child(v)
	_cleared_count = 0
	v.connect("cleared", func() -> void: _cleared_count += 1)
	return {"holder": holder, "vines": v}


func _group_covers() -> void:
	print("=== covers ===")
	# t_vines_sword
	var d := _make_vines(&"Sword")
	await frames(2)
	var v: StaticBody3D = d["vines"]
	v.on_tail_hit(Vector3.ZERO, false)
	check(not v.is_on, "t_vines_one_hit: 1 nhát Kiếm chưa đứt")
	check(v.can_highlight(), "t_vines_one_hit: còn sáng viền")
	v.on_tail_hit(Vector3.ZERO, false)
	check(v.is_on, "t_vines_sword: 2 nhát Kiếm → is_on")
	check((v.get_node("Col") as CollisionShape3D).disabled, "t_vines_sword: tắt va chạm")
	check(not v.can_highlight(), "t_vines_sword: hết sáng viền")
	await frames(60)
	check(not (v.get_node("Model/Curtain") as Node3D).visible, "t_vines_sword: Curtain ẩn sau 1 s")
	check(not (v.get_node("Model/Blooms") as Node3D).visible, "t_vines_sword: Blooms ẩn sau 1 s")
	check(_cleared_count == 1, "t_vines_sword: cleared đúng 1 lần (có %d)" % _cleared_count)
	v.on_tail_hit(Vector3.ZERO, false)
	check(_cleared_count == 1, "t_vines_sword: chém tiếp không phát lại")
	(d["holder"] as Node).queue_free()
	await frames(2)

	# t_vines_wrong
	for w: StringName in [&"Hammer", &"Fan", &"Gun"]:
		d = _make_vines(w)
		await frames(2)
		v = d["vines"]
		for i in 3:
			v.on_tail_hit(Vector3.ZERO, false)
		check(not v.is_on, "t_vines_wrong: %s không chém được" % w)
		(d["holder"] as Node).queue_free()
		await frames(2)

	# --- Đống tro núi lửa (Quạt) ---
	await _group_ash()

	# --- Giá chuông xích (Súng) ---
	await _group_bell()


## Xóa dấu "đã gỡ che" trong SaveManager (khóa theo đường dẫn node nên dễ dính giữa các ca).
func _clear_cleared_marks() -> void:
	var sm := root.get_node_or_null("SaveManager")
	if sm != null and sm.has_method("set_value"):
		sm.call("set_value", "progress_world", "cleared_nodes", [])


func _make_ash(weapon: StringName, tag: String) -> Dictionary:
	_clear_cleared_marks()
	var holder := Node3D.new()
	holder.name = "AshHolder_%s" % tag
	root.add_child(holder)
	var player := (load(FAKE_PLAYER) as GDScript).new() as CharacterBody3D
	player.set("current_weapon", weapon)
	holder.add_child(player)
	var a := (load(ASH_SCENE) as PackedScene).instantiate() as StaticBody3D
	holder.add_child(a)
	_cleared_count = 0
	a.connect("cleared", func() -> void: _cleared_count += 1)
	return {"holder": holder, "ash": a}


func _group_ash() -> void:
	var d := _make_ash(&"Fan", "wind")
	await frames(2)
	var a: StaticBody3D = d["ash"]
	check(a.is_in_group("wind_pushable") and a.is_in_group("no_gun_auto_aim"), "t_ash_wind: đủ group")
	a.apply_wind_impulse(Vector3(3, 0, 0))
	check(a.is_on, "t_ash_wind: gió → is_on")
	check((a.get_node("Col") as CollisionShape3D).disabled, "t_ash_wind: tắt va chạm")
	check(not a.can_highlight(), "t_ash_wind: hết sáng viền")
	await frames(60)
	check((a.get_node("Model/Rocks") as Node3D).visible, "t_ash_wind: Rocks vẫn còn")
	check(not (a.get_node("Model/Embers") as Node3D).visible, "t_ash_wind: Embers ẩn sau 1 s")
	check(_cleared_count == 1, "t_ash_wind: cleared đúng 1 lần")
	a.apply_wind_impulse(Vector3(3, 0, 0))
	check(_cleared_count == 1, "t_ash_wind: thổi tiếp không phát lại")
	(d["holder"] as Node).queue_free()
	await frames(2)

	d = _make_ash(&"Fan", "hit")
	await frames(2)
	a = d["ash"]
	a.on_tail_hit(Vector3.ZERO, false)
	check(a.is_on, "t_ash_fan_hit: Quạt đánh → is_on")
	(d["holder"] as Node).queue_free()
	await frames(2)

	for w: StringName in [&"Hammer", &"Sword", &"Gun"]:
		d = _make_ash(w, "wrong_%s" % w)
		await frames(2)
		a = d["ash"]
		a.on_tail_hit(Vector3.ZERO, false)
		if a.has_method("on_hammer_wave_hit"):
			a.call("on_hammer_wave_hit", a.global_position, &"hammer_hold")
		check(not a.is_on, "t_ash_wrong: %s không phá được" % w)
		(d["holder"] as Node).queue_free()
		await frames(2)
	_clear_cleared_marks()


func _make_bell(weapon: StringName, tag: String) -> Dictionary:
	_clear_cleared_marks()
	var holder := Node3D.new()
	holder.name = "BellHolder_%s" % tag
	root.add_child(holder)
	var player := (load(FAKE_PLAYER) as GDScript).new() as CharacterBody3D
	player.set("current_weapon", weapon)
	holder.add_child(player)
	var b := (load(BELL_SCENE) as PackedScene).instantiate() as StaticBody3D
	holder.add_child(b)
	_cleared_count = 0
	b.connect("cleared", func() -> void: _cleared_count += 1)
	return {"holder": holder, "bell": b}


func _group_bell() -> void:
	var d := _make_bell(&"Gun", "gun")
	await frames(2)
	var b: StaticBody3D = d["bell"]
	var tb := b.get_node("TargetBody") as StaticBody3D
	var bell_y0: float = (b.get_node("Model/Bell") as Node3D).position.y
	check(b.can_highlight(), "t_bell_gun: còn sáng viền")
	tb.on_tail_hit(Vector3.ZERO, false)
	check(b.is_on, "t_bell_gun: Súng bắn bia → is_on")
	check(not b.can_highlight(), "t_bell_gun: hết sáng viền")
	await frames(90)
	var rise: float = (b.get_node("Model/Bell") as Node3D).position.y - bell_y0
	check(rise >= 2.4, "t_bell_gun: chuông nâng >= 2.4 m (được %.2f)" % rise)
	check((b.get_node("BellCol") as CollisionShape3D).disabled, "t_bell_gun: tắt va chạm chuông")
	check(not (b.get_node("Model/ChainLock") as Node3D).visible, "t_bell_gun: khóa xích vỡ")
	check(not (b.get_node("PostColL") as CollisionShape3D).disabled and not (b.get_node("PostColR") as CollisionShape3D).disabled, "t_bell_gun: giữ va chạm 2 trụ")
	check(_cleared_count == 1, "t_bell_gun: cleared đúng 1 lần (có %d)" % _cleared_count)
	tb.on_tail_hit(Vector3.ZERO, false)
	check(_cleared_count == 1, "t_bell_gun: bắn tiếp không phát lại")
	_check_chain_and_target(b, "t_bell_chain_live")
	(d["holder"] as Node).queue_free()
	await frames(2)

	# t_bell_chain_instant – nạp lại từ save: áp ngay, xích vẫn dính đối trọng.
	d = _make_bell(&"Gun", "instant")
	await frames(2)
	b = d["bell"]
	var gap0 := _chain_gap(b)
	check(gap0 <= 0.1, "t_bell_chain_instant: trước khi gỡ xích dính đối trọng (hở %.3f m)" % gap0)
	b.call("set_cleared", true)
	await frames(2)
	_check_chain_and_target(b, "t_bell_chain_instant")
	(d["holder"] as Node).queue_free()
	await frames(2)

	for w: StringName in [&"Sword", &"Hammer"]:
		d = _make_bell(w, "wrong_%s" % w)
		await frames(2)
		b = d["bell"]
		(b.get_node("TargetBody") as StaticBody3D).on_tail_hit(Vector3.ZERO, false)
		check(not b.is_on, "t_bell_wrong: %s không phá được" % w)
		(d["holder"] as Node).queue_free()
		await frames(2)

	d = _make_bell(&"Gun", "height")
	await frames(2)
	b = d["bell"]
	tb = b.get_node("TargetBody") as StaticBody3D
	var dy: float = tb.global_position.y - b.global_position.y
	check(dy >= 0.5 and dy <= 1.5, "t_bell_target_height: TargetBody cách gốc %.2f m" % dy)
	var cs := tb.get_node("Col") as CollisionShape3D
	var top: float = tb.global_position.y + cs.position.y + (cs.shape as BoxShape3D).size.y * 0.5
	check(top - b.global_position.y >= 4.0, "t_bell_target_height: hộp phủ tới %.2f m" % (top - b.global_position.y))
	(d["holder"] as Node).queue_free()
	await frames(2)
	_clear_cleared_marks()


## Khóa lưu của màn vừa thêm vào root khi current_scene vẫn là màn khác (như RegionTravel:
## add_child trước, đổi current_scene sau) phải mang đường dẫn của CHÍNH màn đó.
func _group_savekey() -> void:
	print("=== savekey ===")
	var sm := root.get_node_or_null("SaveManager")
	if sm == null or not sm.has_method("node_key"):
		check(false, "t_savekey: có SaveManager.node_key")
		return
	var old_scene := (load(STAKE_SCENE) as PackedScene).instantiate()
	root.add_child(old_scene)
	current_scene = old_scene
	var new_scene := (load(BELL_SCENE) as PackedScene).instantiate()
	var chest := (load(CHEST_SCRIPT) as GDScript).new() as Node3D
	chest.name = "ChestKeyProbe"
	new_scene.add_child(chest)
	var keys := {}
	new_scene.ready.connect(func() -> void:
		keys["ready"] = String(sm.call("node_key", new_scene.get_node("TargetBody")))
		keys["chest"] = String(chest.call("_chest_save_id")))
	root.add_child(new_scene)
	await frames(1)
	check(current_scene == old_scene, "t_savekey: current_scene vẫn là màn cũ lúc thêm màn mới")
	var want_prefix := BELL_SCENE + "::"
	check(String(keys.get("ready", "")).begins_with(want_prefix), "t_savekey: khóa trong _ready của màn mới mang đường dẫn màn mới (%s)" % keys.get("ready", ""))
	check(String(keys.get("chest", "")).begins_with(want_prefix), "t_savekey: khóa rương của màn mới mang đường dẫn màn mới (%s)" % keys.get("chest", ""))
	var k_old := String(sm.call("node_key", old_scene.get_child(0)))
	check(k_old.begins_with(STAKE_SCENE + "::"), "t_savekey: khóa màn cũ giữ đường dẫn màn cũ (%s)" % k_old)
	# Node gắn vào holder không có scene_file_path → như cũ (theo current_scene).
	var holder := Node3D.new()
	root.add_child(holder)
	var loose := Node3D.new()
	holder.add_child(loose)
	var k_loose := String(sm.call("node_key", loose))
	check(k_loose.begins_with(STAKE_SCENE + "::"), "t_savekey: holder không có đường dẫn → dùng current_scene (%s)" % k_loose)
	# Màn bị tách khỏi cây rồi gắn lại (RegionTravel giữ màn) → vẫn đúng khóa.
	root.remove_child(new_scene)
	root.add_child(new_scene)
	var k_back := String(sm.call("node_key", new_scene.get_node("TargetBody")))
	check(k_back == String(keys.get("ready", "")), "t_savekey: gắn lại màn → khóa không đổi")
	current_scene = null
	holder.queue_free()
	new_scene.queue_free()
	old_scene.queue_free()
	await frames(2)


## Khoảng hở (m) giữa đáy đoạn xích treo và nóc đối trọng, theo tọa độ thế giới.
func _chain_gap(b: Node) -> float:
	var hang := b.get_node_or_null("Model/WeightChainHang") as MeshInstance3D
	if hang == null:
		hang = b.get_node("Model/WeightChain") as MeshInstance3D
	var w := b.get_node("Model/Counterweight") as MeshInstance3D
	var bottom: float = (hang.global_transform * hang.get_aabb()).position.y
	var top: float = (w.global_transform * w.get_aabb()).end.y
	return absf(bottom - top)


func _check_chain_and_target(b: Node, tag: String) -> void:
	var w := b.get_node("Model/Counterweight") as Node3D
	var gap := _chain_gap(b)
	check(w.position.y <= -1.8, "%s: đối trọng đã rơi (y %.2f)" % [tag, w.position.y])
	check(gap <= 0.1, "%s: đáy xích dính đối trọng sau khi rơi (hở %.3f m, đối trọng y %.2f)" % [tag, gap, w.position.y])
	check(b.get_node_or_null("Model/WeightChainHang") != null, "%s: tách được đoạn xích treo" % tag)
	check((b.get_node("TargetBody/Col") as CollisionShape3D).disabled, "%s: tắt va chạm bia đã ngả" % tag)


func _gate_door_enabled(g: Node, door: String) -> bool:
	var body := g.get_node("Model/%s" % door) as CollisionObject3D
	var cs := body.get_node("CollisionShape3D") as CollisionShape3D
	return body.collision_layer != 0 and not cs.disabled


func _socket_energy(g: Node, i: int) -> float:
	var mi := g.get_node("Model/GateSocket_%d" % i) as MeshInstance3D
	return (mi.material_override as StandardMaterial3D).emission_energy_multiplier


class HudStub extends Node:
	var msgs: Array = []
	func flash_message(text: String, _t: float = 2.0) -> void:
		msgs.append(text)


## Vách phong ấn (con `SealSlab` của Cổng Đại Lò Rèn).
func _slab(g: Node) -> Node3D:
	return g.get_node_or_null("SealSlab") as Node3D


## Va chạm vách: layer khác 0 và mọi CollisionShape3D đang bật.
func _slab_collision_on(s: Node) -> bool:
	if (s as CollisionObject3D).collision_layer == 0:
		return false
	for cs in s.find_children("*", "CollisionShape3D", true, false):
		if (cs as CollisionShape3D).disabled:
			return false
	return true


## Đỉnh hình vách (toạ độ thế giới) – theo AABB các mesh của vách.
func _slab_top(s: Node) -> float:
	var top := -INF
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		top = maxf(top, (m.global_transform * m.get_aabb()).end.y)
	return top


func _group_gate() -> void:
	print("=== gate ===")
	var g := (load(GATE_SCENE) as PackedScene).instantiate() as StaticBody3D
	root.add_child(g)
	await frames(2)
	var goal := g.get_node("Goal") as Area3D
	check(not goal.monitoring, "t_gate_locked: Goal.monitoring == false")
	check(_gate_door_enabled(g, "DoorLeft") and _gate_door_enabled(g, "DoorRight"), "t_gate_locked: va chạm cửa bật")
	check(not g.is_open, "t_gate_locked: is_open == false")
	# t_slab_exists: vách phong ấn đứng trước 2 cánh cửa (phía LockedArea), va chạm bật
	var slab := _slab(g)
	check(slab != null and slab.has_method("set_disc_lit") and g.call("seal_slab") == slab, "t_slab_exists: có con SealSlab (MountainForgeSeal)")
	if slab != null:
		check(_slab_collision_on(slab), "t_slab_exists: va chạm vách bật")
		var local_z: float = (g.gate_transform().affine_inverse() * slab.global_position).z
		var area_z: float = (g.gate_transform().affine_inverse() * (g.get_node("LockedArea") as Node3D).global_position).z
		check(local_z > 0.0 and area_z > 0.0, "t_slab_exists: vách ở phía LockedArea (z cục bộ %.2f)" % local_z)
		check(not bool(slab.get("is_sunk")) and slab.call("lit_count") == 0, "t_slab_exists: chưa chìm, chưa đĩa nào sáng")
	# Cổng khóa: Foxy vào vùng LockedArea → HUD nhắc, cooldown 3 s
	var hud := HudStub.new()
	hud.add_to_group("hud")
	root.add_child(hud)
	var fp := (load(FAKE_PLAYER) as GDScript).new() as CharacterBody3D
	var cs := CollisionShape3D.new()
	cs.shape = CapsuleShape3D.new()
	fp.add_child(cs)
	root.add_child(fp)
	fp.global_position = g.gate_transform() * Vector3(0, 1, 12)
	await frames(2)
	fp.global_position = g.gate_transform() * Vector3(0, 1, 4.0)
	await frames(4)
	check(hud.msgs.size() == 1 and hud.msgs[0] == g.locked_hint, "t_gate_hint: vào vùng khóa → 1 dòng locked_hint")
	fp.global_position = g.gate_transform() * Vector3(0, 1, 12)
	await frames(2)
	fp.global_position = g.gate_transform() * Vector3(0, 1, 4.0)
	await frames(4)
	check(hud.msgs.size() == 1, "t_gate_hint: cooldown 3 s chặn dòng thứ 2")
	g.set_sockets_lit(2)
	check(_socket_energy(g, 1) > _socket_energy(g, 3) and _socket_energy(g, 2) > _socket_energy(g, 3), "t_gate_sockets: socket 1, 2 sáng, 3 tối")
	var shared := (g.get_node("Model/GateSocket_3") as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
	check(shared == null or shared.emission_energy_multiplier != _socket_energy(g, 1), "t_gate_sockets: không sửa material dùng chung")
	g.set_sockets_lit(1)
	check(_socket_energy(g, 2) > _socket_energy(g, 3), "t_gate_sockets: lệnh lùi (1) không tắt socket 2")
	var rot0 := (g.get_node("Model/DoorLeft") as Node3D).rotation.y
	g.reveal(false)
	await create_timer(float(g.call("reveal_duration")) + 0.3).timeout
	check(g.is_open, "t_gate_reveal: is_open")
	check(goal.monitoring, "t_gate_reveal: Goal.monitoring")
	check(not _gate_door_enabled(g, "DoorLeft") and not _gate_door_enabled(g, "DoorRight"), "t_gate_reveal: va chạm cửa tắt")
	check(absf(rad_to_deg((g.get_node("Model/DoorLeft") as Node3D).rotation.y - rot0)) >= 90.0, "t_gate_reveal: cửa xoay ≥ 90°")
	check(_socket_energy(g, 3) > 1.0, "t_gate_reveal: socket 3 sáng")
	# Lặp: reveal(true) sau reveal(false) không lỗi, cửa vẫn mở
	var rot1 := (g.get_node("Model/DoorLeft") as Node3D).rotation.y
	g.reveal(true)
	g.reveal(false)
	check(is_equal_approx((g.get_node("Model/DoorLeft") as Node3D).rotation.y, rot1) and g.is_open, "t_gate_repeat: reveal lặp giữ cửa mở")
	g.queue_free()
	fp.queue_free()
	hud.queue_free()
	await frames(2)

	# t_slab_disc: thắp đĩa theo chỉ số, gọi lặp không tăng
	var dg := (load(GATE_SCENE) as PackedScene).instantiate() as StaticBody3D
	root.add_child(dg)
	await frames(2)
	var ds := _slab(dg)
	dg.call("set_seal_lit", 1, false)
	check(ds.call("lit_count") == 1, "t_slab_disc: lit_count == 1")
	check(float(ds.call("disc_energy", 1)) > float(ds.call("disc_energy", 0)), "t_slab_disc: đĩa 1 sáng hơn đĩa 0")
	dg.call("set_seal_lit", 1, false)
	dg.call("set_seal_lit", 1, true)
	check(ds.call("lit_count") == 1, "t_slab_disc: gọi lại vẫn 1")
	check(_socket_energy(dg, 1) > _socket_energy(dg, 2), "t_slab_disc: socket 1 sáng, 2 tối")
	check(not dg.is_open and _slab_collision_on(ds), "t_slab_disc: thắp đĩa không mở cổng")
	dg.queue_free()
	await frames(2)

	# t_slab_sink: reveal(false) → va chạm vách tắt NGAY; vách hạ hẳn rồi cửa mới mở
	var sg := (load(GATE_SCENE) as PackedScene).instantiate() as StaticBody3D
	root.add_child(sg)
	await frames(2)
	var ss := _slab(sg)
	var srot0 := (sg.get_node("Model/DoorLeft") as Node3D).rotation.y
	sg.reveal(false)
	check((ss as CollisionObject3D).collision_layer == 0, "t_slab_sink: va chạm vách tắt ngay lúc bắt đầu hạ")
	await frames(1)
	check(not _slab_collision_on(ss), "t_slab_sink: khung sau vách vẫn không va chạm")
	await create_timer(float(ss.call("sink_duration")) * 0.5).timeout
	check(not bool(ss.get("is_sunk")) and absf((sg.get_node("Model/DoorLeft") as Node3D).rotation.y - srot0) < 0.01, "t_slab_sink: đang hạ vách – cửa chưa xoay")
	await create_timer(float(sg.call("reveal_duration")) - float(ss.call("sink_duration")) * 0.5 + 0.3).timeout
	check(bool(ss.get("is_sunk")), "t_slab_sink: is_sunk")
	var top := _slab_top(ss)
	check(top <= sg.gate_transform().origin.y + 0.05, "t_slab_sink: đỉnh vách ≤ chân cổng + 0,05 (%.2f)" % top)
	check(absf(rad_to_deg((sg.get_node("Model/DoorLeft") as Node3D).rotation.y - srot0)) >= 90.0, "t_slab_sink: cửa xoay ≥ 90°")
	check((sg.get_node("Goal") as Area3D).monitoring, "t_slab_sink: Goal.monitoring")
	check(is_equal_approx(float(sg.call("reveal_duration")), float(ss.call("sink_duration")) + 1.6), "t_slab_sink: reveal_duration = SINK_TIME + DOOR_TIME")
	sg.queue_free()
	await frames(2)

	# reveal(true) tức thì + pause an toàn
	var h := (load(GATE_SCENE) as PackedScene).instantiate() as StaticBody3D
	root.add_child(h)
	await frames(2)
	h.reveal(true)
	await frames(2)
	check(h.is_open and (h.get_node("Goal") as Area3D).monitoring and absf(rad_to_deg((h.get_node("Model/DoorRight") as Node3D).rotation.y)) >= 90.0, "t_gate_instant: reveal(true) mở ngay")
	var hs := _slab(h)
	check(bool(hs.get("is_sunk")) and not _slab_collision_on(hs) and _slab_top(hs) <= h.gate_transform().origin.y + 0.05, "t_slab_instant: reveal(true) → vách chìm ngay")
	h.queue_free()
	var k := (load(GATE_SCENE) as PackedScene).instantiate() as StaticBody3D
	root.add_child(k)
	await frames(2)
	paused = true
	k.process_mode = Node.PROCESS_MODE_ALWAYS
	k.set_sockets_lit(3)
	k.reveal(false)
	await create_timer(float(k.call("reveal_duration")) + 0.3, true).timeout
	paused = false
	check(k.is_open and (k.get_node("Goal") as Area3D).monitoring and bool(_slab(k).get("is_sunk")), "t_gate_pause: reveal hoàn tất khi cây pause")
	k.queue_free()
	await frames(2)


## Dựng cảnh đủ cho bộ điều phối: Cổng Đại Lò Rèn, trụ bazan trồi (2 đá), cổng rune (không sources),
## 3 cụm × 3 cọc, Foxy giả (có Camera3D con), HUD giả, director nối tất cả. Ấn 1 → cổng rune (cổng Mỏ 1),
## Ấn 2 → trụ bazan. Đường dẫn node cố định (khóa SaveManager theo đường dẫn) → `clear_marks = false`
## để dựng lại cảnh giữ dấu đã khóa.
func _make_director(cut: bool, clear_marks := true) -> Dictionary:
	if clear_marks:
		_clear_cleared_marks()
	var holder := Node3D.new()
	holder.name = "DirectorHolder"
	root.add_child(holder)
	var hud := HudStub.new()
	hud.name = "Hud"
	hud.add_to_group("hud")
	holder.add_child(hud)
	var player := (load(FAKE_PLAYER) as GDScript).new() as CharacterBody3D
	player.name = "Player"
	player.set("camera_focus_enabled", cut)
	var pcam := Camera3D.new()
	pcam.name = "PlayerCam"
	player.add_child(pcam)
	player.position = Vector3(0, 0, 30)
	holder.add_child(player)
	var gate := (load(GATE_SCENE) as PackedScene).instantiate() as Node3D
	gate.name = "GreatForge"
	gate.position = Vector3(60, 0, -60)
	holder.add_child(gate)
	var stones := Node3D.new()
	stones.set_script(load(RISING_SCRIPT))
	stones.name = "RisingStones"
	stones.position = Vector3(-20, 0, 0)
	for k in 2:
		var st := (load(STONE_SCENE) as PackedScene).instantiate() as Node3D
		st.name = "BasaltSteppingStone_%d" % (k + 1)
		st.position = Vector3(k * 3.0, 0, 0)
		stones.add_child(st)
	holder.add_child(stones)
	var rune := (load(RUNE_GATE_SCENE) as PackedScene).instantiate() as Node3D
	rune.name = "RuneGate"
	rune.position = Vector3(20, 0, 0)
	holder.add_child(rune)
	var clusters: Array = []
	for c in 3:
		var cl: Array[MountainResonanceStake] = []
		for j in 3:
			var sk := (load(STAKE_SCENE) as PackedScene).instantiate() as MountainResonanceStake
			sk.name = "Stake_%d_%d" % [c + 1, j + 1]
			sk.position = Vector3(c * 12.0 + j * 3.0, 0, 10)
			holder.add_child(sk)
			cl.append(sk)
		for a in 3:
			for b in 3:
				if a != b:
					cl[a].latch_partners.append(cl[a].get_path_to(cl[b]))
		clusters.append(cl)
	var dir := Node3D.new()
	dir.set_script(load(DIRECTOR_SCRIPT))
	dir.name = "Director"
	var seal_paths: Array[NodePath] = []
	for cl: Array in clusters:
		seal_paths.append((cl[0] as Node).get_path())
	var reveal_paths: Array[NodePath] = [rune.get_path(), stones.get_path()]
	dir.set("seals", seal_paths)
	dir.set("reveals", reveal_paths)
	dir.set("forge_gate", gate.get_path())
	holder.add_child(dir)
	return {"holder": holder, "hud": hud, "player": player, "pcam": pcam, "gate": gate,
		"slab": _slab(gate), "stones": stones, "rune": rune, "clusters": clusters, "dir": dir}


func _hold_cluster(cl: Array) -> void:
	for s: MountainResonanceStake in cl:
		s.on_hammer_wave_hit(s.global_position, &"hammer_hold")


## Đá đã về đúng cao độ đặt (0) và bật va chạm?
func _stones_risen(stones: Node) -> bool:
	for st in stones.get_children():
		if not (st is StaticBody3D):
			continue
		if absf((st as Node3D).position.y) > 0.01:
			return false
		for cs in st.find_children("*", "CollisionShape3D", true, false):
			if (cs as CollisionShape3D).disabled:
				return false
	return true


func _free_director(d: Dictionary) -> void:
	var dir: Node = d["dir"]
	# chờ cắt cảnh (nếu có) xong rồi mới giải phóng
	var t := 0.0
	while is_instance_valid(dir) and dir.get("playing") == true and t < 8.0:
		await create_timer(0.1, true).timeout
		t += 0.1
	paused = false
	(d["holder"] as Node).queue_free()
	await frames(3)


## Vách đã chìm, cổng mở, đủ 3 đĩa sáng?
func _gate_fully_open(d: Dictionary) -> bool:
	var s: Node = d["slab"]
	return bool((d["gate"] as Node).get("is_open")) and bool(s.get("is_sunk")) and s.call("lit_count") == 3


func _group_director() -> void:
	print("=== director ===")
	# t_stones_sunk
	var d := _make_director(false)
	await frames(3)
	var stones: Node = d["stones"]
	var sunk := true
	var low := true
	for st in stones.get_children():
		if not (st is StaticBody3D):
			continue
		for cs in st.find_children("*", "CollisionShape3D", true, false):
			if not (cs as CollisionShape3D).disabled:
				sunk = false
		if (st as Node3D).position.y > -3.0:
			low = false
	check(stones.get_child_count() >= 2 and sunk, "t_stones_sunk: va chạm đá tắt")
	check(low, "t_stones_sunk: đá thấp hơn chỗ đặt ≥ 3 m")

	# t_seal1_reveal: Ấn 1 → cổng rune (cổng Mỏ 1) mở, đĩa 0 của vách sáng
	var hud: HudStub = d["hud"]
	var dir: Node = d["dir"]
	var slab: Node = d["slab"]
	var g: Node = d["gate"]
	var done_ids: Array = []
	dir.connect("seal_done", func(i: int) -> void: done_ids.append(i))
	_hold_cluster(d["clusters"][0])
	await create_timer(1.0).timeout
	check(bool((d["rune"] as Node).get("is_open")), "t_seal1_reveal: Ấn 1 → cổng rune mở")
	check(slab.call("lit_count") == 1, "t_seal1_reveal: slab.lit_count == 1")
	check(float(slab.call("disc_energy", 0)) > float(slab.call("disc_energy", 1)), "t_seal1_reveal: đĩa 0 sáng, đĩa 1 tối")
	check(_socket_energy(g, 1) > _socket_energy(g, 2), "t_seal1_reveal: socket 1 cổng sáng, 2 tối")
	check(not _stones_risen(stones), "t_seal1_reveal: trụ bazan chưa trồi")
	check(not bool(g.get("is_open")) and not bool(slab.get("is_sunk")), "t_seal1_reveal: cổng còn đóng, vách còn đứng")
	check(not paused, "t_seal1_reveal: không cắt cảnh → không dừng game")
	check(hud.msgs.has("Ấn Ký 1 / 3 đã thắp sáng!") and hud.msgs.has("Cổng đá lên Mỏ 1 đã mở!"), "t_seal1_reveal: HUD Ấn 1 (có %s)" % str(hud.msgs))
	check(done_ids == [0], "t_seal1_reveal: seal_done(0) (có %s)" % str(done_ids))

	# t_seal2_reveal: Ấn 2 → trụ bazan trồi
	_hold_cluster(d["clusters"][1])
	await create_timer(2.0).timeout
	check(_stones_risen(stones), "t_seal2_reveal: đá trồi về đúng cao độ, bật va chạm")
	check(slab.call("lit_count") == 2 and float(slab.call("disc_energy", 1)) > float(slab.call("disc_energy", 2)), "t_seal2_reveal: đĩa 1 sáng, đĩa 2 tối")
	check(hud.msgs.has("Trụ bazan đã trồi lên khỏi sông dung nham!"), "t_seal2_reveal: HUD Ấn 2")
	check(not bool(g.get("is_open")), "t_seal2_reveal: cổng còn đóng")

	# t_seal3_gate: đủ 3 ấn → vách chìm, cổng mở
	_hold_cluster(d["clusters"][2])
	await create_timer(float(g.call("reveal_duration")) + 0.5).timeout
	check(_gate_fully_open(d), "t_seal3_gate: vách chìm, Cổng Đại Lò Rèn mở, 3 đĩa sáng")
	check(hud.msgs.has("Ấn Ký 3 / 3 đã thắp sáng!") and hud.msgs.has("Phong ấn vỡ – Cổng Đại Lò Rèn đã mở!"), "t_seal3_gate: HUD Ấn 3")
	check(done_ids == [0, 1, 2], "t_seal3_gate: seal_done đủ 0, 1, 2 (có %s)" % str(done_ids))
	await _free_director(d)

	# t_cut_pause + t_cut_gate_first
	d = _make_director(true)
	await frames(3)
	var vp := root.get_viewport()
	check(vp.get_camera_3d() == d["pcam"], "t_cut_pause: ban đầu camera của Foxy")
	dir = d["dir"]
	g = d["gate"]
	_hold_cluster(d["clusters"][0])
	await frames(2)
	check(paused and dir.get("playing") == true, "t_cut_pause: đang phát → cây dừng")
	var dcam: Variant = dir.get("_cam")
	check(dcam != null and vp.get_camera_3d() == dcam, "t_cut_pause: camera hiện tại là camera của director")
	# t_cut_gate_first: 0,3 s đầu camera cắt cảnh nhìn cổng
	var near_gate := true
	var limit: float = (dir.get("gate_cam_offset") as Vector3).length() + 1.0
	var t0 := 0.0
	while t0 < 0.3:
		var c3 := vp.get_camera_3d()
		if dcam == null or c3 != dcam or c3.global_position.distance_to(g.gate_transform().origin) > limit:
			near_gate = false
		await create_timer(0.05, true).timeout
		t0 += 0.05
	check(near_gate, "t_cut_gate_first: 0,3 s đầu camera cắt cảnh ở cổng (≤ %.1f m)" % limit)
	check(float((d["slab"] as Node).call("disc_energy", 0)) > 1.0, "t_cut_gate_first: cảnh 1 đã thắp đĩa 0")
	# t_cut_repause
	paused = false
	await frames(2)
	check(paused, "t_cut_repause: bị bỏ dừng giữa cắt cảnh → dừng lại")
	var t := 0.0
	while dir.get("playing") == true and t < 6.0:
		await create_timer(0.1, true).timeout
		t += 0.1
	await frames(2)
	check(dir.get("playing") != true and not paused, "t_cut_pause: xong trong ≤ 6 s, bỏ dừng (%.1f s)" % t)
	check(vp.get_camera_3d() == d["pcam"], "t_cut_pause: trả camera của Foxy")
	var modes_ok := true
	for key: String in ["stones", "rune", "gate", "hud"]:
		if (d[key] as Node).process_mode != Node.PROCESS_MODE_INHERIT:
			modes_ok = false
	check(modes_ok, "t_cut_pause: khôi phục process_mode")
	check((d["slab"] as Node).call("lit_count") == 1 and bool((d["rune"] as Node).get("is_open")), "t_cut_pause: Ấn 1 thắp + cổng rune mở")
	await _free_director(d)

	# t_persist
	d = _make_director(false)
	await frames(3)
	var sm := root.get_node_or_null("SaveManager")
	check(sm != null, "t_persist: có SaveManager")
	if sm != null:
		for s: MountainResonanceStake in d["clusters"][0]:
			sm.call("mark_cleared", s)
	await _free_director(d)
	# dựng lại ở chế độ cắt cảnh: khôi phục KHÔNG được chiếu cảnh / dừng game / đổi camera
	d = _make_director(true, false)
	await frames(3)
	dir = d["dir"]
	check(bool((d["rune"] as Node).get("is_open")), "t_persist: cổng rune đã mở tức thì")
	check(not paused, "t_persist: không dừng game")
	check(dir.get("playing") != true, "t_persist: không phát cắt cảnh")
	check(root.get_viewport().get_camera_3d() == d["pcam"], "t_persist: camera vẫn là của Foxy")
	check(dir.get("_cam") == null, "t_persist: chưa tạo camera cắt cảnh")
	check((d["slab"] as Node).call("lit_count") == 1, "t_persist: slab.lit_count == 1")
	check(not _stones_risen(d["stones"]), "t_persist: trụ bazan chưa trồi")
	check(_socket_energy(d["gate"], 1) > _socket_energy(d["gate"], 2), "t_persist: socket 1 cổng sáng")
	await _free_director(d)
	_clear_cleared_marks()

	# t_persist_all: khóa đủ 3 cụm → vào lại: đĩa sáng, vách đã chìm, cổng mở, không cắt cảnh
	d = _make_director(false)
	await frames(3)
	if sm != null:
		for cl: Array in d["clusters"]:
			for s: MountainResonanceStake in cl:
				sm.call("mark_cleared", s)
	await _free_director(d)
	d = _make_director(true, false)
	await frames(3)
	dir = d["dir"]
	check(not paused and dir.get("playing") != true and dir.get("_cam") == null, "t_persist_all: không cắt cảnh, không dừng game")
	check(root.get_viewport().get_camera_3d() == d["pcam"], "t_persist_all: camera vẫn là của Foxy")
	check(_gate_fully_open(d), "t_persist_all: vách đã chìm, cổng mở, 3 đĩa sáng")
	check(not _slab_collision_on(d["slab"]) and (d["gate"].get_node("Goal") as Area3D).monitoring, "t_persist_all: vách hết va chạm, Goal bật")
	check(bool((d["rune"] as Node).get("is_open")) and _stones_risen(d["stones"]), "t_persist_all: cổng rune mở + trụ bazan trồi")
	await _free_director(d)
	_clear_cleared_marks()

	# t_cut_queue: 2 cụm khóa cùng khung (chế độ cắt cảnh) → chiếu lần lượt, trả camera 1 lần ở cuối
	d = _make_director(true)
	await frames(3)
	dir = d["dir"]
	var order: Array = []
	dir.connect("seal_done", func(i: int) -> void: order.append(i))
	_hold_cluster(d["clusters"][0])
	_hold_cluster(d["clusters"][1])
	await frames(2)
	var cam_leaked := false
	t = 0.0
	while dir.get("playing") == true and t < 12.0:
		if vp.get_camera_3d() == d["pcam"]:
			cam_leaked = true
		await create_timer(0.1, true).timeout
		t += 0.1
	await frames(2)
	check(order == [0, 1], "t_cut_queue: seal_done 0 rồi 1 (có %s)" % str(order))
	check(not cam_leaked, "t_cut_queue: không trả camera giữa 2 cảnh")
	check(vp.get_camera_3d() == d["pcam"] and not paused, "t_cut_queue: cuối cùng trả camera Foxy, bỏ dừng (%.1f s)" % t)
	check(_stones_risen(d["stones"]) and bool((d["rune"] as Node).get("is_open")), "t_cut_queue: đá trồi + cửa rune mở")
	await _free_director(d)

	# t_cut_final: cắt cảnh khi đủ 3 ấn → cảnh cuối quay lại cổng, vách chìm, cổng mở
	d = _make_director(true)
	await frames(3)
	dir = d["dir"]
	_hold_cluster(d["clusters"][0])
	_hold_cluster(d["clusters"][1])
	_hold_cluster(d["clusters"][2])
	await frames(2)
	t = 0.0
	while dir.get("playing") == true and t < 20.0:
		await create_timer(0.1, true).timeout
		t += 0.1
	await frames(2)
	check(dir.get("playing") != true and not paused and vp.get_camera_3d() == d["pcam"], "t_cut_final: xong 3 ấn, trả camera (%.1f s)" % t)
	check(_gate_fully_open(d), "t_cut_final: vách chìm, cổng mở, 3 đĩa sáng")
	check((d["hud"] as HudStub).msgs.has("Phong ấn vỡ – Cổng Đại Lò Rèn đã mở!"), "t_cut_final: HUD phá phong ấn")
	await _free_director(d)

	# t_seal_order: Ấn 3 khóa trước → chỉ thắp đĩa 2, chưa phá phong ấn; đủ 3 ấn mới chìm vách + mở cổng
	d = _make_director(false)
	await frames(3)
	hud = d["hud"]
	slab = d["slab"]
	_hold_cluster(d["clusters"][2])
	await frames(3)
	check(slab.call("lit_count") == 1 and float(slab.call("disc_energy", 2)) > float(slab.call("disc_energy", 0)), "t_seal_order: Ấn 3 sớm chỉ thắp đĩa 2")
	check(not bool((d["gate"] as Node).get("is_open")) and not bool(slab.get("is_sunk")) and _slab_collision_on(slab), "t_seal_order: cổng đóng, vách còn đứng")
	check(hud.msgs.has((d["gate"] as Node).get("locked_hint")) and not hud.msgs.has("Phong ấn vỡ – Cổng Đại Lò Rèn đã mở!"), "t_seal_order: HUD nhắc cần đủ 3 ấn")
	_hold_cluster(d["clusters"][0])
	_hold_cluster(d["clusters"][1])
	await create_timer(float((d["gate"] as Node).call("reveal_duration")) + 0.5).timeout
	check(_gate_fully_open(d), "t_seal_order: đủ 3 ấn → vách chìm + cổng mở")
	check(hud.msgs.has("Phong ấn vỡ – Cổng Đại Lò Rèn đã mở!"), "t_seal_order: HUD phá phong ấn")
	await _free_director(d)

	# t_exit_cleanup: gỡ director giữa cắt cảnh → bỏ dừng, trả camera, khôi phục process_mode
	d = _make_director(true)
	await frames(3)
	_hold_cluster(d["clusters"][0])
	await frames(2)
	check(paused, "t_exit_cleanup: đang cắt cảnh")
	var dnode: Node = d["dir"]
	dnode.get_parent().remove_child(dnode)
	await frames(1)
	check(not paused and vp.get_camera_3d() == d["pcam"], "t_exit_cleanup: bỏ dừng + trả camera Foxy")
	check((d["gate"] as Node).process_mode == Node.PROCESS_MODE_INHERIT and (d["hud"] as Node).process_mode == Node.PROCESS_MODE_INHERIT, "t_exit_cleanup: khôi phục process_mode")
	await create_timer(4.0).timeout
	check(bool((d["rune"] as Node).get("is_open")) and (d["slab"] as Node).call("lit_count") == 1, "t_exit_cleanup: ấn đang chiếu vẫn được áp tức thì (cổng rune mở, đĩa thắp)")
	check(dnode.get("playing") != true, "t_exit_cleanup: hàng đợi kết thúc")
	dnode.free()
	paused = false
	(d["holder"] as Node).queue_free()
	await frames(3)
	_clear_cleared_marks()

	# t_exit_reattach: gỡ director giữa cắt cảnh rồi gắn lại ngay → coroutine chạy tiếp không được
	# đổi sang camera cắt cảnh / dừng game; ấn vẫn có hiệu lực.
	d = _make_director(true)
	await frames(3)
	_hold_cluster(d["clusters"][0])
	await frames(2)
	dnode = d["dir"]
	var dparent := dnode.get_parent()
	dparent.remove_child(dnode)
	await frames(1)
	dparent.add_child(dnode)
	var cam_stolen := false
	var repaused := false
	t = 0.0
	while t < 5.0:
		var dc: Variant = dnode.get("_cam")
		if dc != null and vp.get_camera_3d() == dc:
			cam_stolen = true
		if paused:
			repaused = true
		await create_timer(0.1, true).timeout
		t += 0.1
	check(not cam_stolen and vp.get_camera_3d() == d["pcam"], "t_exit_reattach: không đổi sang camera cắt cảnh sau khi gắn lại")
	check(not repaused, "t_exit_reattach: không dừng game lại")
	check(bool((d["rune"] as Node).get("is_open")) and (d["slab"] as Node).call("lit_count") == 1, "t_exit_reattach: Ấn 1 vẫn có hiệu lực")
	check(dnode.get("playing") != true, "t_exit_reattach: hàng đợi kết thúc")
	paused = false
	(d["holder"] as Node).queue_free()
	await frames(3)
	_clear_cleared_marks()
