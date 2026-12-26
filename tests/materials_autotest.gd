extends SceneTree

## Kiểm tra nguyên liệu rơi (GameMaterials): mỗi loại quái rơi cố định 1 loại theo vùng gốc (sang map khác vẫn vậy),
## rương / viên đặt sẵn rơi nguyên liệu của MAP chứa nó, quái rơi xong viên tự bay về Foxy, túi đồ hiện đúng số.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/materials_autotest.gd

var _fails := 0
var p: Node3D


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## Màn giả: gốc mang scene_file_path của map (để `kind_for_node` nhận ra map)
func fake_map(path: String) -> Node3D:
	var r := Node3D.new()
	r.name = "Map_" + path.get_file().get_basename()
	r.scene_file_path = path
	root.add_child(r)
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = Vis.box_shape(Vector3(60, 1, 60))
	cs.position.y = -0.5
	floor_body.add_child(cs)
	r.add_child(floor_body)
	return r


func kill(map: Node3D, script_path: String, at: Vector3) -> void:
	var e := CharacterBody3D.new()
	e.set_script(load(script_path))
	e.position = at
	map.add_child(e)
	await frames(5)
	e.call("_die", Vector3.FORWARD)


func _run() -> void:
	var sm := root.get_node_or_null("SaveManager")
	# rương đã mở / đồ đã nhặt được nhớ trong bản lưu → cất đi, không thì chạy test lần 2 không rơi gì; trả lại ở cuối
	var kept := {}
	for sec in [["progress_chests", "opened"], ["progress_world", "cleared_nodes"]]:
		if sm != null:
			kept[sec] = sm.call("get_value", sec[0], sec[1], null)
			sm.call("set_value", sec[0], sec[1], null)
	for k in GameMaterials.KINDS:
		GameMaterials.set_count(k, 0)
	# --- bảng: mỗi loại quái 1 nguyên liệu theo vùng gốc; SỐ LƯỢNG đọc từ GameMaterials.DROPS (nhóm cân bằng ở đó)
	var expect := {
		"res://entities/enemies/forest/rabbit.gd": "amber",
		"res://entities/enemies/forest/night_wolf.gd": "amber",
		"res://entities/enemies/forest/beetle_larva.gd": "amber",
		"res://entities/enemies/desert/desert_scarab.gd": "sand_gem",
		"res://entities/enemies/desert/desert_sandstone_golem.gd": "sand_gem",
		"res://entities/enemies/desert/pharaoh_mummy_boss.gd": "sand_gem",
		"res://entities/enemies/mountain/mountain_pangolin.gd": "fire_stone",
		"res://entities/enemies/swamp/swamp_leech.gd": "swamp_scale",
		"res://entities/enemies/swamp/swamp_mud_croc.gd": "swamp_scale",
	}
	var tbl_ok := true
	for path in expect:
		var e := CharacterBody3D.new()
		e.set_script(load(path))
		var d := GameMaterials.enemy_drop(e)
		var key: String = path.get_file().get_basename()
		if d[0] != expect[path] or not GameMaterials.DROPS.has(key) or int(d[1]) != int(GameMaterials.DROPS[key]):
			tbl_ok = false
			print("  ", path, " → ", d)
		e.free()
	check("drop_table", tbl_ok)
	# mọi script quái (ForestEnemy) thuộc đúng 1 vùng
	var all_ok := true
	for region in ["forest", "desert", "swamp", "mountain"]:
		for f in DirAccess.get_files_at("res://entities/enemies/%s" % region):
			if not f.ends_with(".gd"):
				continue
			var sc := load("res://entities/enemies/%s/%s" % [region, f]) as Script
			if sc == null or not _is_enemy(sc):
				continue
			var e := CharacterBody3D.new()
			e.set_script(sc)
			var d := GameMaterials.enemy_drop(e)
			if d[0] != GameMaterials.REGION_KIND[region]:
				all_ok = false
				print("  sai vùng: ", f, " → ", d)
			e.free()
	check("every_enemy_has_region_material", all_ok)

	# --- Đầm lầy: quái đầm rơi Vảy đầm, Ong (quái rừng) vẫn rơi Hổ phách; viên tự bay về Foxy
	var swamp := fake_map("res://levels/swamp/swamp.tscn")
	p = load("res://entities/player_3d/foxy_3d.tscn").instantiate()
	swamp.add_child(p)
	p.global_position = Vector3(0, 0.2, 0)
	p.add_to_group("player")
	await frames(10)
	await kill(swamp, "res://entities/enemies/swamp/swamp_leech.gd", Vector3(6, 0.5, 0))
	await kill(swamp, "res://entities/enemies/forest/bee.gd", Vector3(-6, 0.5, 3))
	await kill(swamp, "res://entities/enemies/swamp/swamp_poison_frog.gd", Vector3(9, 0.5, -4))
	await frames(240)
	check("swamp_enemy_drops_scale", GameMaterials.count("swamp_scale") == 3, "scale=%d" % GameMaterials.count("swamp_scale"))
	check("forest_enemy_in_swamp_drops_amber", GameMaterials.count("amber") == 1, "amber=%d" % GameMaterials.count("amber"))
	check("drops_saved", sm == null or int(sm.call("get_value", "progress", "mat_swamp_scale", 0)) == 3)
	# rương trong Đầm lầy → Vảy đầm
	var ch := StaticBody3D.new()
	ch.set_script(load("res://components/pickups/treasure_chest.gd"))
	ch.set("amber", 12)
	ch.position = Vector3(0, 0, 2.5)
	swamp.add_child(ch)
	await frames(5)
	ch.call("open")
	await frames(90)
	# viên rương không tự bay về (khác quái) – Foxy bước tới chỗ viên rơi
	for n in swamp.get_children():
		if n is Area3D and n.get("kind") != null:
			p.global_position = (n as Node3D).global_position + Vector3.DOWN * 0.3
			await frames(10)
	await frames(30)
	check("swamp_chest_gives_scale", GameMaterials.count("swamp_scale") == 15, "scale=%d amber=%d" % [GameMaterials.count("swamp_scale"), GameMaterials.count("amber")])
	swamp.queue_free()
	await frames(3)

	# --- Sa mạc: viên đặt sẵn đổi sang Ngọc sa thạch; quái rừng ở Sa mạc vẫn rơi Hổ phách
	var desert := fake_map("res://levels/desert/desert.tscn")
	p = load("res://entities/player_3d/foxy_3d.tscn").instantiate()
	desert.add_child(p)
	p.global_position = Vector3(0, 0.2, 0)
	p.add_to_group("player")
	var placed := Area3D.new()
	placed.set_script(load("res://components/pickups/amber_pickup.gd"))
	placed.set("amount", 5)
	placed.position = Vector3(0, 0.3, 0.6)
	desert.add_child(placed)
	await frames(30)
	check("placed_pickup_matches_map", str(placed.get("kind")) == "sand_gem" if is_instance_valid(placed) else GameMaterials.count("sand_gem") == 5)
	await frames(30)
	check("placed_gem_collected", GameMaterials.count("sand_gem") == 5, "gem=%d" % GameMaterials.count("sand_gem"))
	await kill(desert, "res://entities/enemies/forest/rabbit.gd", Vector3(5, 0.5, 0))
	await kill(desert, "res://entities/enemies/desert/desert_scarab.gd", Vector3(-5, 0.5, 0))
	await frames(240)
	check("desert_mix", GameMaterials.count("sand_gem") == 6 and GameMaterials.count("amber") == 2, "gem=%d amber=%d" % [GameMaterials.count("sand_gem"), GameMaterials.count("amber")])
	desert.queue_free()
	await frames(3)

	# --- Rừng: rương rơi Hổ phách
	var forest := fake_map("res://levels/forest/forest.tscn")
	var ch2 := StaticBody3D.new()
	ch2.set_script(load("res://components/pickups/treasure_chest.gd"))
	ch2.set("amber", 4)
	forest.add_child(ch2)
	await frames(5)
	ch2.call("open")
	var got := false
	await frames(60)
	for n in forest.get_children():
		if n is Area3D and str(n.get("kind")) == "amber" and int(n.get("amount")) == 4:
			got = true
	check("forest_chest_gives_amber", got)

	# --- túi đồ: đúng 3 nguyên liệu, đúng số lượng
	var gm := root.get_node("GameManager")
	var inv := (load("res://ui/inventory/inventory_ui.tscn") as PackedScene).instantiate() as InventoryUI
	root.add_child(inv)
	await frames(2)
	gm.set("inv_animate_transitions", false)
	gm.call("bind_inventory", inv)
	gm.call("open_inventory", "items", GameMaterials.count("amber"))
	var grid := inv.find_child("MaterialGrid", true, false)
	var q := []
	if grid:
		for i in 3:
			q.append(str((grid.get_child(i) as Node).call("get_quantity_text")))
	check("inventory_counts", q == ["2", "6", "15"], str(q))
	gm.call("close_inventory")
	for sec in kept:
		sm.call("set_value", sec[0], sec[1], kept[sec])
	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)


func _is_enemy(sc: Script) -> bool:
	var s := sc
	while s:
		if s.resource_path == "res://entities/enemies/forest/forest_enemy.gd":
			return true
		s = s.get_base_script()
	return false
