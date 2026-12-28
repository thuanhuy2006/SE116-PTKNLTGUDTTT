extends SceneTree
## Đo lượng nguyên liệu nhặt được ở từng map (để định giá Cây kỹ năng – `WeaponSkills`).
## Chạy: godot --headless --path . --script res://tools/material_budget.gd [-- chi_tiet]
## Đếm: quái đặt sẵn (GameMaterials.DROPS / material_drop), rương (TreasureChest.amber), viên đặt sẵn (AmberPickup.amount),
## hạt mầm đổi thành nguyên liệu (CollectibleSeed.material_amount), thưởng boss (BossArena.reward_amber, rương / quan tài
## Pharaoh). Node nằm dưới nhánh có tên chứa một mục trong HIDDEN_MARKS → tính là KHU ẨN.
## Quái sinh ra lúc chạy (trận bè Đầm lầy…) không đếm được ở đây – cộng tay theo EXTRA.

const MAPS := [
	["Rừng rậm", ["res://levels/forest/forest.tscn", "res://levels/forest/forest_boss.tscn"]],
	["Rừng đêm", ["res://levels/forest/forest_night.tscn", "res://levels/forest/forest_night_2.tscn", "res://levels/forest/forest_boss.tscn"]],
	["Sa mạc", ["res://levels/desert/desert.tscn", "res://levels/desert/pyramid_boss_room.tscn"]],
	["Đầm lầy", ["res://levels/swamp/swamp.tscn", "res://levels/swamp/swamp_boss.tscn"]],
	["Núi đá", ["res://levels/mountain/mountain_region.tscn", "res://levels/mountain/mountain_caves.tscn", "res://levels/mountain/mountain_boss.tscn"]],
]
const HIDDEN_MARKS := ["HiddenAreas", "Hidden", "KhuAn", "Secret"]
## Nguyên liệu sinh ra lúc chạy, không nằm sẵn trong scene: [map, loại, số, ghi chú]
const EXTRA := [
	["Đầm lầy", "swamp_scale", 22, "trận bè: hạ 20 quái (~16 Đỉa ×1 + ~4 Ếch ×2)"],
]
## Giá cả cây kỹ năng của vũ khí mỗi map (WeaponSkills) – để in % so với giá
const TREE := {"amber": "Sword", "sand_gem": "Fan", "swamp_scale": "Gun", "fire_stone": "Hammer"}

var detail := false


func _initialize() -> void:
	detail = OS.get_cmdline_user_args().has("chi_tiet")
	for m in MAPS:
		var tot := {}
		for path in m[1]:
			if not ResourceLoader.exists(path):
				print("  (không có %s)" % path)
				continue
			var root: Node = (load(path) as PackedScene).instantiate()
			_walk(root, root, tot, false)
			root.free()
		for e in EXTRA:
			if e[0] == m[0]:
				_add(tot, "main", str(e[1]), int(e[2]), "EXTRA " + str(e[3]))
		print("== %s" % m[0])
		for zone in ["main", "hidden"]:
			var d: Dictionary = tot.get(zone, {})
			var parts: Array = []
			for k in d:
				parts.append("%s %d" % [k, d[k]])
			print("   %s: %s" % ["Khu chính" if zone == "main" else "Khu ẩn", ", ".join(parts) if not parts.is_empty() else "0"])
		var all := {}
		for zone in tot:
			for k in tot[zone]:
				all[k] = int(all.get(k, 0)) + int(tot[zone][k])
		var pc: Array = []
		for k in all:
			var cost := 0
			for nd in WeaponSkills.TREES.get(StringName(TREE[k]), []):
				cost += int((nd.get("cost", {}) as Dictionary).get(k, 0))
			pc.append("%s %d = %d%% cây %s (%d)" % [k, all[k], roundi(100.0 * all[k] / maxf(cost, 1)), TREE[k], cost])
		print("   Tổng: " + " · ".join(pc))
	quit()


func _add(tot: Dictionary, zone: String, kind: String, n: int, what: String) -> void:
	if n <= 0:
		return
	if not tot.has(zone):
		tot[zone] = {}
	tot[zone][kind] = int(tot[zone].get(kind, 0)) + n
	if detail:
		print("    [%s] %s +%d  %s" % [zone, kind, n, what])


func _map_kind(root: Node) -> String:
	return GameMaterials.kind_for_scene(root.scene_file_path)


func _walk(n: Node, root: Node, tot: Dictionary, hidden: bool) -> void:
	for mk in HIDDEN_MARKS:
		if String(n.name).contains(mk):
			hidden = true
	var zone := "hidden" if hidden else "main"
	var path := str(root.get_path_to(n))
	if n is ForestEnemy:
		var e := n as ForestEnemy
		if e.drops_material:
			var d := GameMaterials.enemy_drop(e)
			var amt := e.material_drop if e.material_drop >= 0 else int(d[1])
			_add(tot, zone, str(d[0]), amt, "quái " + path)
	elif n.get_script() != null:
		var sp := (n.get_script() as Script).resource_path
		if sp.ends_with("treasure_chest.gd"):
			var k := str(n.get("material_kind"))
			_add(tot, zone, _map_kind(root) if k == "auto" or k == "" else k, int(n.get("amber")), "rương " + path)
		elif sp.ends_with("amber_pickup.gd"):
			var k2 := str(n.get("kind"))
			_add(tot, zone, _map_kind(root) if k2 == "amber" and bool(n.get("match_map")) else k2, int(n.get("amount")), "viên " + path)
		elif sp.ends_with("collectible_seed.gd") and bool(n.get("as_material")):
			_add(tot, zone, _map_kind(root), int(n.get("material_amount")), "hạt " + path)
		elif sp.ends_with("boss_arena.gd"):
			_add(tot, zone, _map_kind(root), int(n.get("reward_amber")), "thưởng boss " + path)
		elif sp.ends_with("boss_vault_chest_reward.gd"):
			_add(tot, zone, _map_kind(root), int(n.get("material_amount")), "rương kho báu boss " + path)
		elif sp.ends_with("shadow_bramble.gd"):
			_add(tot, zone, "amber", int(n.get("amber")), "gai cháy " + path)
		elif sp.ends_with("moth_arena.gd"):
			_add(tot, zone, "amber", int(n.get("reward_amber")), "thưởng Bướm đêm " + path)
		elif sp.ends_with("mountain_boss_controller.gd"):
			_add(tot, zone, "fire_stone", int(n.get("reward_material")), "thưởng boss " + path)
	for c in n.get_children():
		_walk(c, root, tot, hidden)
