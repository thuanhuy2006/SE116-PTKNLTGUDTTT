extends SceneTree

## Kiểm tra tự động hệ 3 Ấn Núi theo nhóm.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/mountain_seals_autotest.gd -- <nhóm|all>

const STAKE_SCENE := "res://entities/objects/mountain/mountain_resonance_stake.tscn"
const FAKE_PLAYER := "res://tests/mountain_seal_fake_player.gd"
const GROUPS := ["stake"]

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
	for s: MountainResonanceStake in st:
		s.on_hammer_wave_hit(s.global_position, &"hammer_hold")
	check(not st[2].is_on, "t_stake_cover: cọc bị che không sáng")
	check(not st[0].is_latched and not st[1].is_latched and not st[2].is_latched, "t_stake_cover: chưa cọc nào khóa")
	check(not st[2].can_highlight(), "t_stake_cover: bị che không sáng viền")
	cover.set("is_on", true)
	check(st[2].can_highlight(), "t_stake_cover: gỡ che → sáng viền")
	for s: MountainResonanceStake in st:
		s.on_hammer_wave_hit(s.global_position, &"hammer_hold")
	check(st[0].is_latched and st[1].is_latched and st[2].is_latched, "t_stake_cover: gỡ che → cả 3 khóa")
	(d["holder"] as Node).queue_free()
	await frames(2)
