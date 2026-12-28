extends SceneTree

## Quái thường (nhỏ, vừa) đánh trúng: Foxy mất máu nhưng không bị đẩy lùi, không khựng, không đứt đòn. Quái lớn / tinh anh / miniboss / boss: có.
## godot --headless --fixed-fps 60 --path . --script res://tests/light_hit_autotest.gd

const DIR := "res://entities/enemies/"
const LIGHT := ["forest/rabbit", "forest/bee", "forest/spider", "forest/boar", "forest/armored_beetle", "forest/bramble_warden", "desert/desert_scarab",
	"desert/desert_scorpion", "desert/desert_sand_lizard", "swamp/swamp_leech", "swamp/swamp_brood_mother", "mountain/mountain_bat", "mountain/mountain_pangolin"]
const HEAVY := ["forest/night_wolf", "forest/rhino_beetle", "desert/desert_sandstone_golem", "desert/desert_dune_cobra", "swamp/swamp_mud_croc",
	"mountain/mountain_crystal_golem", "mountain/mountain_lava_golem", "mountain/mountain_prism_tortoise"]

var fails := 0
var p: CharacterBody3D
var h: Node
var lvl: Node3D


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, msg: String) -> void:
	fails += int(not ok)
	print(("  OK   " if ok else "  FAIL ") + msg)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func state() -> String:
	return str(p.get("fsm").current_state.name).to_lower()


## Bị `hit` đánh: [máu mất, quãng văng (m), có vào state hurt, có đứng hình]
func strike(hit: Callable) -> Array:
	p.global_position = Vector3(140, 1.2, 157)
	p.velocity = Vector3.ZERO
	p.set("knockback_timer", 0.0)
	h.call("heal_full")
	await frames(40)
	var hp0: int = h.get("hp")
	var at := p.global_position
	var stops: int = p.get("combat_vfx").get("player_hurt_hitstop_count")
	hit.call()
	var hurt := false
	for i in 30:
		await physics_frame
		hurt = hurt or state() == "hurt"
	var d := p.global_position - at
	return [hp0 - int(h.get("hp")), Vector2(d.x, d.z).length(), hurt, int(p.get("combat_vfx").get("player_hurt_hitstop_count")) > stops]


func _run() -> void:
	lvl = load("res://levels/forest/forest_night.tscn").instantiate()
	load("res://components/firefly/night_debug_start.gd").call("clean", lvl)      # test: luôn bắt đầu từ đầu
	root.add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	h = p.get_node("Health")
	for e in get_nodes_in_group("enemy"):
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(90)
	for group: Array in [[LIGHT, false], [HEAVY, true]]:
		for n: String in group[0]:
			var e: Node3D = load(DIR + n + ".gd").new()
			lvl.add_child(e)
			e.global_position = Vector3(137.5, 1.2, 157)
			e.process_mode = Node.PROCESS_MODE_DISABLED
			e.set("_player", p)
			var r: Array = await strike(func() -> void: e.call("hurt_player", 7))
			if group[1]:
				check(r[0] == 7 and r[1] > 0.5 and r[2], "%s: đẩy lùi (%.1f m)" % [n.get_file(), r[1]])
			else:
				check(r[0] == 7 and r[1] < 0.1 and not r[2] and not r[3], "%s: mất máu, không văng / khựng (%.2f m)" % [n.get_file(), r[1]])
			e.free()
	# Thầy Gai: roi quất nhẹ (ở trên) nhưng phản đòn của giáp gai vẫn hất văng
	var bw: Node3D = load(DIR + "forest/bramble_warden.gd").new()
	lvl.add_child(bw)
	bw.global_position = Vector3(138.0, 1.2, 157)
	bw.process_mode = Node.PROCESS_MODE_DISABLED
	bw.set("_player", p)
	var rp: Array = await strike(func() -> void: bw.call("_parry", Vector3.RIGHT))
	check(rp[0] > 0 and rp[1] > 0.8 and rp[2], "Thầy Gai phản đòn: hất văng (%.1f m)" % rp[1])
	bw.free()
	# miniboss + bẫy vẫn đẩy
	var ar: Node = lvl.find_child("MothArena", true, false)
	ar.set_physics_process(false)
	ar.set("_player", p)
	ar.set("fighting", true)
	var r2: Array = await strike(func() -> void: ar.call("foxy_struck", p.global_position + Vector3(-2, 0, 0), 8, 0.0, 0.0))
	ar.set("fighting", false)
	check(r2[1] > 0.5 and r2[2], "Bướm đêm (miniboss): đẩy lùi (%.1f m)" % r2[1])
	r2 = await strike(func() -> void: h.call("damage", 5, p.global_position + Vector3(-1, 0, 0)))
	check(r2[1] > 0.5 and r2[2], "bẫy / địa hình: đẩy lùi (%.1f m)" % r2[1])
	# đỉa hút: êm
	r2 = await strike(func() -> void: h.call("drain", 2))
	check(r2[0] == 2 and r2[1] < 0.1 and not r2[2], "đỉa hút máu: không khựng")
	# đang chém mà bị quái thường đánh: đòn chém không đứt
	var rb: Node3D = load(DIR + "forest/rabbit.gd").new()
	lvl.add_child(rb)
	rb.global_position = Vector3(137.5, 1.2, 157)
	rb.process_mode = Node.PROCESS_MODE_DISABLED
	rb.set("_player", p)
	Input.action_press("attack")
	await frames(3)
	Input.action_release("attack")
	await frames(3)
	var before := state()
	h.set("_invuln", 0.0)
	var hp1: int = h.get("hp")
	rb.call("hurt_player", 5)
	await frames(3)
	check(before.begins_with("attack") and state() == before and int(h.get("hp")) == hp1 - 5, "đang chém bị Thỏ cắn: đòn chém không đứt (%s → %s)" % [before, state()])
	print("DONE fails=%d" % fails)
	quit(1 if fails else 0)
