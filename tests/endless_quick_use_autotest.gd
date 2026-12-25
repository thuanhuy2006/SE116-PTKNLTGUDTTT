extends SceneTree

## Góp ý người chơi (24/12/2026): [1] mua trang bị là vào thẳng ô đồ, không phải kéo; [2] vũ khí chọn đầu Giai đoạn
## được cầm ngay; [3] giá trên thẻ hàng nhìn ra ngay là Vàng (đồng vàng + số, cùng kiểu ô Vàng góc trên).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_quick_use_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const SHOP_SCENE := "res://ui/endless/endless_shop_overlay.tscn"

var passes := 0
var fails := 0
var erm: Node


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	passes += int(cond)
	fails += int(not cond)
	print("  PASS  " if cond else "  FAIL  ", label)


func _run() -> void:
	erm = root.get_node("EndlessRunManager")
	t_auto_equip()
	t_split_merge()
	t_new_weapon()
	await t_shop_screen()
	await t_shop_speed()
	erm.leave_run()
	erm.clear_saved_run()
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, fails])
	quit(0 if fails == 0 else 1)


func _shop(weapons: Array, held: StringName) -> void:
	erm.start_new_run(11)
	erm.unlocked_weapons.assign(weapons)
	erm.weapon_items = {}
	for w in weapons:
		erm.weapon_items[w] = []
		erm.weapon_talents[w] = 0
	erm.current_weapon = held
	erm.bench_items = []
	erm.state = erm.RunState.SHOP
	erm.gold = 500


func _buy(id: String) -> bool:
	erm.locked_shop_offers = [{"kind": "item", "id": id, "rarity": 0, "cost": 3, "sold": false, "locked": false}]
	return erm.buy_offer(0)


func _ids(w: StringName) -> Array:
	return (erm.weapon_items.get(w, []) as Array).map(func(i: Dictionary) -> String: return i.id)


func t_auto_equip() -> void:
	print("[1] Mua là lắp luôn")
	_shop([&"Sword", &"Gun"], &"Sword")
	check(_buy("whetstone") and _ids(&"Sword") == ["whetstone"] and erm.bench_items.is_empty(), "món chung: vào vũ khí đang cầm")
	check(_buy("gun_powder_pouch") and _ids(&"Gun") == ["gun_powder_pouch"] and erm.bench_items.is_empty(),
		"món riêng của Súng: vào Súng dù đang cầm Kiếm")
	_buy("fire_ring")
	_buy("storm_eye")
	check(_ids(&"Sword").size() == 3, "Kiếm đủ 3 ô")
	check(_buy("energy_core") and _ids(&"Gun").has("energy_core") and _ids(&"Sword").size() == 3, "vũ khí đang cầm đầy: sang vũ khí còn ô trống")
	_buy("frost_shard")
	check(_buy("swift_feather") and erm.bench_items.size() == 1, "mọi ô đều đầy: vào túi")
	erm.main_echo = "echo_gun"
	erm.echo_item = null
	check(_buy("phoenix_heart") and erm.echo_item != null and String(erm.echo_item.id) == "phoenix_heart", "vũ khí đầy, ô Echo trống: món chung vào Echo")
	for i in 9:
		erm.bench_items.append(Rules.make_item("badge_endurance", 3))
	check(not _buy("lightning_gauntlet") and erm.gold > 0, "kín hết ô lẫn túi: không mua được")
	erm.weapon_items[&"Gun"].pop_back()
	check(_buy("lightning_gauntlet") and _ids(&"Gun").has("lightning_gauntlet") and erm.bench_items.size() == 10, "túi đầy mà vũ khí còn ô: vẫn mua và lắp thẳng")
	_shop([&"Sword"], &"Sword")
	check(_buy("gun_powder_pouch") and erm.bench_items.size() == 1 and _ids(&"Sword").is_empty(), "món của vũ khí chưa có: nằm trong túi, không chiếm ô")
	_shop([&"Sword"], &"Sword")
	_buy("whetstone")
	_buy("whetstone")
	check(_buy("whetstone") and _ids(&"Sword") == ["whetstone"] and int(erm.weapon_items[&"Sword"][0].star) == 2 and erm.bench_items.is_empty(),
		"ba bản giống nhau vẫn gộp lên 2 sao, nằm trên vũ khí")


## Hai bản giống nhau đang ở hai vũ khí khác nhau, mua bản thứ ba.
func t_split_merge() -> void:
	print("[1b] Ghép sao từ hai vũ khí khác nhau")
	var one := func(id: String, star: int = 1) -> Dictionary: return Rules.make_item(id, star)
	var seen: Array = []
	var on_place := func(id: String, loc: Dictionary) -> void: seen.append([id, loc])
	erm.connect("item_placed", on_place)
	_shop([&"Sword", &"Gun"], &"Sword")
	erm.weapon_items[&"Sword"] = [one.call("whetstone")]
	erm.weapon_items[&"Gun"] = [one.call("whetstone"), one.call("fire_ring")]
	check(_buy("whetstone") and _ids(&"Sword").is_empty() and _ids(&"Gun") == ["fire_ring"] and erm.bench_items.size() == 1
			and int(erm.bench_items[0].star) == 2, "ghép thành 2 sao, nằm trong túi để người chơi chọn vũ khí")
	check(seen.size() == 1 and String(seen[0][1].zone) == "bench" and int(seen[0][1].index) == 0 and bool(seen[0][1].get("choose", false)),
		"báo cho Cửa hàng: món nằm ở ô túi nào, chờ người chơi chọn (%s)" % [seen])
	erm.start_combat()
	check(_ids(&"Sword") == ["whetstone"] and int(erm.weapon_items[&"Sword"][0].star) == 2 and erm.bench_items.is_empty(), "quên lắp mà ra sân: tự vào vũ khí đang cầm")
	_shop([&"Sword", &"Gun"], &"Sword")
	erm.weapon_items[&"Sword"] = [one.call("whetstone")]
	erm.weapon_items[&"Gun"] = [one.call("whetstone")]
	_buy("whetstone")
	erm.equip_from_bench(0, &"Gun")
	erm.start_combat()
	check(_ids(&"Gun") == ["whetstone"] and _ids(&"Sword").is_empty(), "đã tự lắp vào Súng: ra sân không bị dời")
	_shop([&"Sword", &"Gun"], &"Sword")
	erm.weapon_items[&"Sword"] = [one.call("whetstone")]
	erm.weapon_items[&"Gun"] = [one.call("whetstone")]
	for i in 10:
		erm.bench_items.append(one.call("badge_endurance", 3))
	check(_buy("whetstone") and erm.bench_items.size() == 10 and _ids(&"Sword") == ["whetstone"] and int(erm.weapon_items[&"Sword"][0].star) == 2
			and _ids(&"Gun").is_empty(), "túi đầy: món ghép lên ô của vũ khí đang cầm")
	_shop([&"Sword", &"Gun"], &"Sword")
	erm.weapon_items[&"Gun"] = [one.call("whetstone")]
	erm.bench_items = [one.call("whetstone")]
	check(_buy("whetstone") and _ids(&"Gun") == ["whetstone"] and erm.bench_items.is_empty(), "một bản ở Súng, một bản trong túi: ghép ngay trên Súng")
	_shop([&"Sword", &"Gun"], &"Sword")
	erm.weapon_items[&"Sword"] = [one.call("gun_powder_pouch")]
	erm.weapon_items[&"Gun"] = [one.call("gun_powder_pouch")]
	check(_buy("gun_powder_pouch") and _ids(&"Gun") == ["gun_powder_pouch"] and _ids(&"Sword").is_empty() and erm.bench_items.is_empty(),
		"đồ riêng của Súng: chỉ hợp Súng nên ghép luôn trên Súng")
	_shop([&"Sword", &"Gun"], &"Sword")
	erm.main_echo = "echo_gun"
	erm.weapon_items[&"Sword"] = [one.call("whetstone")]
	erm.echo_item = one.call("whetstone")
	check(_buy("whetstone") and erm.bench_items.size() == 1 and erm.echo_item == null, "một bản ở Kiếm, một bản ở Echo: cũng vào túi để chọn")
	erm.disconnect("item_placed", on_place)


func t_new_weapon() -> void:
	print("[2] Chọn vũ khí là cầm luôn")
	_shop([&"Sword"], &"Sword")
	erm.bench_items = [Rules.make_item("gun_powder_pouch", 1), Rules.make_item("fan_gale_charm", 1)]
	erm.stage = 2
	erm.state = erm.RunState.SELECT_WEAPON
	erm.weapon_choices.assign([&"Fan", &"Gun", &"Hammer"])
	check(erm.choose_weapon(&"Gun") and erm.current_weapon == &"Gun", "Giai đoạn 2 chọn Súng: cầm Súng ngay")
	check(_ids(&"Gun") == ["gun_powder_pouch"] and erm.bench_items.size() == 1, "đồ Súng đang nằm trong túi tự lắp vào Súng, đồ Quạt để yên")


func t_shop_screen() -> void:
	print("[3] Nhãn giá + món vừa mua hiện trên ô")
	_shop([&"Sword"], &"Sword")
	erm.gold = 5
	erm.locked_shop_offers = [{"kind": "item", "id": "whetstone", "rarity": 0, "cost": 3, "sold": false, "locked": false},
		{"kind": "item", "id": "phoenix_heart", "rarity": 3, "cost": 12, "sold": false, "locked": false}]
	var host := SubViewport.new()
	host.size = Vector2i(1152, 648)
	root.add_child(host)
	var shop: Control = load(SHOP_SCENE).instantiate()
	host.add_child(shop)
	shop.call("open")
	for i in 4:
		await process_frame
	for i in 2:
		var tag := shop.find_child("PriceTag_%d" % i, true, false) as Control
		check(tag != null and tag.find_child("Coin", true, false) != null, "thẻ %d: nhãn giá có đồng vàng" % i)
		if tag == null:
			continue
		var card := (shop.find_child("Offer_%d" % i, true, false) as Control).get_global_rect()
		var num := tag.find_child("Cost", true, false) as Label
		check(num != null and num.text == str([3, 12][i]) and num.get_theme_font_size(&"font_size") >= 16, "thẻ %d: số vàng đủ lớn" % i)
		check(tag.get_global_rect().size.x < card.size.x * 0.62, "thẻ %d: nhãn không che tranh" % i)
	var a := shop.find_child("PriceTag_0", true, false)
	var b := shop.find_child("PriceTag_1", true, false)
	if a != null and b != null:
		check(a.find_child("Cost", true, false).get_theme_color(&"font_color") != b.find_child("Cost", true, false).get_theme_color(&"font_color"),
			"thiếu vàng: số giá đổi màu")
	erm.unlocked_weapons.assign([&"Sword", &"Fan"])
	erm.weapon_items[&"Fan"] = []
	(shop.find_child("Offer_0", true, false) as Button).pressed.emit()
	await process_frame
	var hints := shop.find_children("WantMark*", "TextureRect", true, false).size()
	check(hints == 1, "đang xem món trên quầy: dấu + chỉ ở đúng ô nó sẽ vào (%d)" % hints)
	(shop.find_child("BuyButton", true, false) as Button).pressed.emit()
	for i in 3:
		await process_frame
	check(shop.find_children("Slot_Sword_*", "Button", true, false).any(func(s: Node) -> bool: return String(s.get_meta("item_id", "")) == "whetstone"),
		"mua xong món nằm ngay trên ô của Kiếm")
	shop.call("close")
	host.queue_free()


## Tháo món cộng máu trong Cửa hàng: máu tối đa giảm không phải là trúng đòn – game không được khựng / chạy chậm.
func t_shop_speed() -> void:
	print("[4] Tháo đồ cộng máu lúc mở Cửa hàng")
	_shop([&"Sword"], &"Sword")
	erm.weapon_items[&"Sword"] = [Rules.make_item("phoenix_heart", 3)]
	var foxy: Node3D = load("res://entities/player_3d/foxy_3d.tscn").instantiate()
	root.add_child(foxy)
	for i in 5:
		await process_frame
	var mod = foxy.get("combat_modifier")
	check(mod != null and int(foxy.health_node.max_hp) > 100, "Foxy đang đeo Tim Phượng Hoàng (%d máu)" % int(foxy.health_node.max_hp))
	paused = true
	erm.unequip_to_bench(&"Sword", 0)
	mod.refresh_stats()
	for i in 5:
		await process_frame
	check(is_equal_approx(Engine.time_scale, 1.0), "Cửa hàng vẫn chạy đúng tốc độ (%.3f)" % Engine.time_scale)
	paused = false
	Engine.time_scale = 1.0
	foxy.queue_free()
