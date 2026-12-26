extends SceneTree

## Giao diện Vô Tận "ít chữ, đủ thông tin": cỡ chữ tối thiểu trên màn 20:9, khung thẻ vũ khí đúng vùng của Boss, mũi tên
## thợ rèn có chân dung, máy tính hiện chiêu E / R (điện thoại thì không – đã có nút), bỏ cuộc phải xác nhận; thanh Boss
## trên điện thoại đọc được, đồng hồ không che Boss, mũi tên chỉ quái ngoài khung hình, từ ngữ thống nhất, bảng Cửa hàng theo tab.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_ui_clarity_autotest.gd

const F := preload("res://entities/endless/endless_ui_flow.gd")
const MIN_FONT := 16.0
const WEAPONS: Array[StringName] = [&"Sword", &"Fan", &"Gun", &"Hammer"]

var fails := 0
var erm: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("  PASS  " if ok else "  FAIL  ", label)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


## Chữ nhỏ nhất đang hiện trong `n` (điểm ảnh canvas cao 648)
func smallest_text(n: Node) -> Array:
	var out := [999.0, ""]
	for c: Control in n.find_children("*", "Control", true, false):
		if not (c is Label or c is Button) or not c.is_visible_in_tree() or String(c.get("text")).strip_edges() == "":
			continue
		var px: float = c.get_theme_font_size(&"font_size") * c.get_global_transform_with_canvas().get_scale().y
		if px < out[0]:
			out = [px, c.get("text")]
	return out


func check_text(n: Node, label: String) -> void:
	var s := smallest_text(n)
	check(s[1] != "" and s[0] >= MIN_FONT - 0.6, "%s: chữ nhỏ nhất %.1f (%s)" % [label, s[0], String(s[1]).left(24)])


func modal(name_part: String) -> Control:
	for c in current_scene.find_children("*", "Control", true, false):
		if c.has_method("close") and c.scene_file_path.contains(name_part):
			return c
	return null


func close_all() -> void:
	for m in current_scene.find_children("*", "Control", true, false):
		if m.has_method("close") and m.get("is_open"):
			m.close()


## Không còn từ lẫn tiếng Anh / viết tắt trong mọi chữ người chơi thấy
func t_words() -> void:
	var bad := RegEx.create_from_string("(?i)\\b(run|max|hp|atk|exp|proc|shop|skill|hold|dash)\\b|GĐ|\\bTP\\b|\\d+G\\b")
	var info: GDScript = load("res://ui/endless/shop/smith_shop_info.gd")
	var cat: GDScript = load("res://data/endless/endless_catalog.gd")
	var seen: Array[String] = []
	var texts: Array[String] = []
	for r in range(0, 6):
		for id: String in cat.item_ids_for_weapons(r, WEAPONS):
			for star in [1, 3]:
				texts.append(str(info.describe_item(id, star)))
	for w in WEAPONS:
		texts.append(str(info.describe_talent(w, 1)))
	for dir: String in ["augments", "echoes", "stat_cards"]:
		for f in DirAccess.get_files_at("res://data/endless/" + dir):
			var res: Resource = load("res://data/endless/%s/%s" % [dir, f.trim_suffix(".remap")])
			for k: String in ["description", "active_description", "passive_description"]:
				if k in res:
					texts.append(String(res.get(k)))
	for t in texts:
		var m := bad.search(t.replace("max_", "").replace("proc_", ""))
		if m != null:
			seen.append(m.get_string() + " ← " + t.substr(maxi(m.get_start() - 30, 0), 70))
	check(texts.size() > 60 and seen.is_empty(), "mô tả đồ / Lõi / Echo / thẻ không lẫn từ viết tắt (%d mục) %s" % [texts.size(), seen.slice(0, 4)])
	var panel: Control = load("res://ui/title/endless_entry_overlay.tscn").instantiate()
	var hit: Array[String] = []
	for c: Control in panel.find_children("*", "Control", true, false):
		var t: Variant = c.get("text")
		if t is String and bad.search(t) != null:
			hit.append(t)
	panel.free()
	check(hit.is_empty(), "bảng vào Vô Tận: từ ngữ thống nhất %s" % [hit])


## Mọi Echo (cả hai thứ tự) và mọi Lõi, ở 3 cỡ màn: chữ nằm trong vùng trống của khung, đủ to, thẻ + nút không ra ngoài màn
func t_every_card(em: Control) -> void:
	var state: int = erm.state
	var ids := {}
	for dir: String in ["augments", "echoes"]:
		ids[dir] = []
		for f in DirAccess.get_files_at("res://data/endless/" + dir):
			ids[dir].append(String(load("res://data/endless/%s/%s" % [dir, f.trim_suffix(".remap")]).id))
	var bad: Array[String] = []
	var seen := 0
	for sz: Vector2i in [Vector2i(1600, 720), Vector2i(1600, 900), Vector2i(1024, 768)]:
		root.size = sz
		await frames(2)
		for mode: Array in [["echoes", ""], ["echoes", "echo_gun"], ["augments", ""]]:
			var echo: bool = mode[0] == "echoes"
			erm.state = erm.RunState.SELECT_ECHO if echo else erm.RunState.SELECT_AUGMENT
			erm.main_echo = mode[1]
			var list: Array = ids[mode[0]]
			for i in range(0, list.size(), 3):
				var trio := [list[i], list[(i + 1) % list.size()], list[(i + 2) % list.size()]]
				erm.get("echo_choices" if echo else "augment_choices").assign(trio)
				erm.get("echo_rerolls_used" if echo else "augment_rerolls_used").assign([true, false, false])
				em.call("refresh")
				await frames(1)
				for k in 3:
					seen += 1
					var pick := em.find_child("Pick_%d" % k, true, false) as Control
					var again := em.find_child("Reroll_%d" % k, true, false) as Control
					var where := "%s %s" % [list[(i + k) % list.size()], sz]
					var r := pick.get_global_rect()
					if not root.get_visible_rect().encloses(r) or not root.get_visible_rect().encloses(again.get_global_rect()):
						bad.append(where + ": tràn màn")
					# mỗi Lõi / Echo một tranh riêng, không dùng hình nét dự phòng; tranh không đè lên chữ
					var art := pick.find_child("Emblem", true, false) as Control
					if not art is TextureRect:
						bad.append(where + ": chưa có tranh")
					elif pick.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.position.y < art.position.y + art.size.y * 0.9):
						bad.append(where + ": tranh đè lên chữ")
					# đo trong hệ của thẻ: lúc hiện ra thẻ còn đang phóng từ 95%
					var safe: float = pick.size.y * em.SAFE_BOTTOM / 640.0
					for l: Label in pick.find_children("*", "Label", true, false):
						if l.position.y + l.get_minimum_size().y > safe + 1.0:
							bad.append(where + ": chữ quá chân khung %.0f px (%.0f / %.0f)" % [l.position.y + l.get_minimum_size().y - safe, l.get_minimum_size().y, l.size.y])
	erm.main_echo = ""
	erm.state = state
	erm.echo_choices.assign(["echo_fan", "echo_striker", "echo_guardian"])
	root.size = Vector2i(1600, 720)
	await frames(2)
	em.call("refresh")
	check(seen >= 80 and bad.is_empty(), "mọi thẻ Lõi / Echo ở 3 cỡ màn gọn trong khung (%d thẻ) %s" % [seen, bad])


func t_pointers(a: Node, hud: Control) -> void:
	var ptr := hud.get_node_or_null("EnemyPointers")
	check(ptr != null, "có lớp mũi tên chỉ quái")
	if ptr == null:
		return
	var dir: Node = a.get_node("WaveDirector")
	# đợt quái ngẫu nhiên: chọn con không thuộc loại ẩn nấp (loại đó cố ý không có mũi tên)
	var e: Node3D = null
	for i in 900:
		for c in dir.alive_enemies():
			if not (c.has_method("is_ambush_hidden") and c.is_ambush_hidden()):
				e = c
		if e != null:
			break
		await process_frame
	if e == null:
		check(false, "có quái không ẩn nấp để thử")
		return
	ptr.set_process(false)
	var one := [e]
	var cam := root.get_camera_3d()
	e.visible = true
	e.global_position = a.player.global_position + Vector3(1, 0, 0)
	ptr.enemies = one
	check((ptr._collect() as Array).is_empty(), "quái trong khung hình → không có mũi tên")
	var base: Vector3 = a.player.global_position
	for d: Array in [[Vector3(60, 0, 0), 0.0, "phải"], [Vector3(-60, 0, 0), PI, "trái"], [Vector3(0, 0, -90), -PI / 2, "trên"], [Vector3(0, 0, 40), PI / 2, "dưới"]]:
		e.global_position = base + d[0]
		var m: Array = ptr._collect()
		check(m.size() == 1 and absf(angle_difference(m[0][0], d[1])) < 0.6, "quái ngoài màn bên %s → mũi tên đúng hướng %s" % [d[2], m])
	e.visible = false
	check((ptr._collect() as Array).is_empty(), "quái không hiện → không lộ")
	e.visible = true
	e.global_position = base + Vector3(3, 0, 0)
	ptr.set_process(true)
	check(cam != null, "có camera")


func t_boss_bar_phone(hud: Control) -> void:
	var gh := root.find_children("*", "GameHud", true, false)[0] as GameHud
	var panel := hud.get_node("OvertimePanel") as Control
	var phone_text := smallest_text(panel)
	check(phone_text[0] >= MIN_FONT - 0.6, "đồng hồ trận: chữ nhỏ nhất %.1f" % phone_text[0])
	check(panel.find_child("Skull", true, false) != null, "vạch thời gian có đầu lâu ở cuối")
	gh.set_touch_layout(true)
	gh.set_boss_title("Vua Đầm Lầy")
	gh.set_boss_health(700.0, 1000.0)
	gh.set_boss_active(true)
	await frames(4)
	var bar := gh.get_node("BossBar") as Control
	var title := bar.get_node("%Title") as Label
	check(title.get_theme_font_size(&"font_size") >= MIN_FONT, "điện thoại: tên Boss cỡ %d" % title.get_theme_font_size(&"font_size"))
	check(title.get_global_rect().position.y >= 0.0, "tên Boss không bị cắt mép trên (%.1f)" % title.get_global_rect().position.y)
	gh.set_boss_title("Vệ Thần Sa Thạch")   # tên dài nhất
	await frames(2)
	check(title.get_minimum_size().x <= title.size.x + 0.5 and title.get_theme_font(&"font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size(&"font_size")).x <= title.size.x,
		"tên Boss dài không bị cắt chữ")
	check(title.get_global_rect().end.x <= (bar.get_node("%StagePips") as Control).get_child(0).get_global_rect().position.x or not (bar.get_node("%StagePips") as Control).visible, "tên Boss không đè dấu giai đoạn")
	check(not bool(bar.get("show_value")), "điện thoại: bỏ con số bé trên vạch máu Boss")
	var r := panel.get_global_rect()
	var b := bar.get_global_rect()
	check(r.position.x >= b.end.x and r.position.y < b.end.y, "đồng hồ nằm cạnh thanh máu Boss, không ở dưới che Boss (%s / %s)" % [r, b])
	gh.set_boss_active(false)
	gh.set_touch_layout(false)
	await frames(3)
	check(bool(bar.get("show_value")), "máy tính: vẫn có số máu Boss")


## Giao diện lúc đánh: khung Foxy, chữ nổi, chí mạng, sổ tay
func t_combat_look(a: Node, hud: Control) -> void:
	var fx := root.find_children("HudFeedback", "", true, false)[0] as Control
	check((fx.get("bag") as Control).visible, "đang đánh: còn cuốn sổ (B mở Cửa hàng để xem)")
	var st := hud.get_node_or_null("StatusPanel") as Control
	check(st != null and st.is_visible_in_tree(), "có khung máu của Vô Tận")
	if st != null:
		check_text(st, "khung máu")
		var cl := root.find_children("*", "PlayerStatusCluster", true, false)[0] as Control
		check(cl.modulate.a < 0.01, "khung máu cũ không vẽ chồng")
		var hp: Node = a.player.health_node
		hp.hp = int(hp.max_hp * 0.2)
		hp.changed.emit(hp.hp, hp.max_hp)
		await frames(3)
		check((st.get_node("Hp/Value") as Label).text.begins_with(str(int(hp.hp))) and bool(st.get_node("Hp").get("danger")), "máu 20% → số đúng, thanh nhấp nháy")
		hp.hp = hp.max_hp
		hp.changed.emit(hp.hp, hp.max_hp)
	var hud_host := get_first_node_in_group("hud")
	var dn: Node = hud_host.get("_dn") if hud_host != null else null
	check(dn != null, "có lớp số sát thương thụ động dưới HudHost")
	if dn != null:
		await frames(2)
		for e: Dictionary in dn._entries:
			e.age = 99.0
		await frames(2)
		var at: Vector3 = a.player.global_position
		hud_host.call("pop_damage", at, 13.0, "", Color.WHITE, 20)
		hud_host.call("pop_damage", at, 48.0, "", Color.ORANGE, 26, 0, "!")
		var normal: Label = dn._entries[-2].label
		var big: Label = dn._entries[-1].label
		check(big.label_settings.font_size >= normal.label_settings.font_size * 1.2, "đòn mạnh: số to hơn hẳn")
		check(big.get_node_or_null("Burst") != null and (big.get_node("Burst") as CanvasItem).visible and not (normal.get_node("Burst") as CanvasItem).visible, "đòn mạnh có tia sau số, đòn thường không")
	# chí mạng đi trọn đường: HurtArea3D → modifier → quái → số nổi
	var e: Node3D = null
	for n: Node3D in get_nodes_in_group("enemy"):
		if n.has_method("take_hit") and not bool(n.call("is_dead")) and n.is_visible_in_tree() and not n.find_children("*", "Area3D", true, false).filter(func(x: Node) -> bool: return x.has_method("take_damage")).is_empty():
			e = n
			break
	var mod: Object = erm.combat_modifier
	var area := e.find_children("*", "Area3D", true, false).filter(func(x: Node) -> bool: return x.has_method("take_damage"))[0] as Node if e != null else null
	check(area != null, "có quái để đánh")
	if area != null:
		e.set("hp", 9999.0)
		e.set("max_hp", 9999.0)
		for k: float in [1.0, 0.0]:
			for x: Dictionary in dn._entries:
				x.age = 99.0
			await frames(2)
			mod.crit_chance = k
			area.call("take_damage", Vector3.FORWARD, 10.0)
			var bursts: Array = dn._entries.filter(func(x: Dictionary) -> bool: return (x.label.get_node("Burst") as CanvasItem).visible)
			check((not bursts.is_empty()) == (k > 0.5), "chí mạng %d%% → %s" % [k * 100, "số nổi bật" if k > 0.5 else "số thường"])


func t_shop_side(a: Node) -> void:
	var shop: Control = a.open_shop()
	await frames(2)
	shop.call("look", {"kind": "talent", "weapon": "Sword"})
	shop.call("set_center_tab", "echo")
	check(String(shop.focus.get("kind", "")) == "echo", "đang xem Thiên phú, sang tab Echo → bảng phải hiện Echo %s" % shop.focus)
	shop.call("set_center_tab", "weapons")
	check(shop.focus.is_empty(), "về tab Vũ khí → bảng phải trở lại tiền thưởng")
	shop.call("look", {"kind": "offer", "index": 0})
	shop.call("set_center_tab", "echo")
	check(String(shop.focus.get("kind", "")) == "offer", "đang xem món bán → giữ nguyên khi đổi tab")
	shop.call("set_center_tab", "weapons")
	close_all()
	paused = false
	await frames(2)


func _run() -> void:
	root.size = Vector2i(1600, 720)
	erm = root.get_node("EndlessRunManager")
	var w_script: GDScript = load("res://ui/endless/endless_weapon_select.gd")
	var shop: GDScript = load("res://ui/endless/shop/smith_shop_view.gd")
	for pair: Array in [[&"Sword", "forest_sword"], [&"Fan", "desert"], [&"Gun", "forest_swamp"], [&"Hammer", "lava"]]:
		check(w_script.WEAPON_META[pair[0]].frame == pair[1] and shop.FRAMES[pair[0]] == pair[1], "khung %s = vùng của Boss (%s)" % pair)

	t_words()
	erm.start_new_run(3)
	change_scene_to_file("res://levels/endless/endless_arena.tscn")
	await frames(60)
	var a: Node = current_scene
	check_text(modal("weapon_select"), "Chọn vũ khí")
	erm.choose_weapon(&"Sword")
	close_all()
	a._on_weapon_chosen(&"Sword")
	await frames(3)
	for i in 3:
		erm.augment_choices[i] = ["root_aegis", "weapon_master", "chain_crit"][i]   # mô tả dài nhất
	modal("augment_select").call("refresh")
	await frames(2)
	check_text(modal("augment_select"), "Chọn Lõi")
	erm.choose_augment(0)
	close_all()
	a._on_augment_chosen("")
	await frames(5)
	var arrow: GuideArrow = a.stall._arrow
	check(arrow.badge != null and arrow.caption != "", "lần đầu: mũi tên có chân dung thợ rèn + chữ")

	close_all()
	erm.stage = 4
	erm.round_index = 2
	erm.state = erm.RunState.SELECT_ECHO
	erm.echo_choices.assign(["echo_fan", "echo_striker", "echo_guardian"])
	erm.echo_rerolls_used.assign([false, false, false])
	a.open_state_ui()
	await frames(3)
	var em := modal("augment_select")
	check_text(em, "Chọn Echo")
	for i in 3:
		var card := em.find_child("Card_%d" % i, true, false) as Control
		var low := 0.0
		for l: Label in card.find_children("*", "Label", true, false):
			low = maxf(low, l.get_global_rect().end.y)
		check(low <= card.get_global_rect().end.y, "thẻ Echo %d: chữ không tràn khỏi thẻ" % i)
	await t_every_card(em)
	close_all()

	# --- lúc đánh (máy tính)
	erm.unlocked_weapons.assign([&"Sword", &"Fan"] as Array[StringName])
	erm.main_echo = "echo_gun"
	erm.unlocked_echoes.assign(["echo_gun", "echo_sword"])
	erm.sub_echoes.assign(["echo_sword"])
	a._sync_player_weapons()
	paused = false
	erm.state = erm.RunState.SHOP
	a.start_round()
	a.player.health_node._invuln = 99999.0
	await frames(60)
	var hud: Control = null
	for n in root.find_children("EchoHudBox", "", true, false):
		hud = n.get_parent()
	check_text(hud.get_node("EchoHudBox"), "cụm Echo lúc đánh")
	var skills := hud.get_node_or_null("SkillSlots") as Control
	check(skills != null and skills.is_visible_in_tree() and skills.get_child_count() == 2, "máy tính: hiện hai ô chiêu E, R")
	if skills != null:
		var e := skills.get_node("SkillE") as Control
		var r := skills.get_node("SkillR") as Control
		check((e.get_node("Key") as Label).text == "E" and (r.get_node("Key") as Label).text == "R", "ô chiêu ghi đúng phím")
		a.player.set_passive(0)
		a.player.ultimate_charge = 10.0
		await frames(2)
		check(bool(e.get("dimmed")) and bool(r.get("dimmed")), "chưa đủ năng lượng / Nộ → hai ô tối")
		a.player.set_passive(20)
		a.player.ultimate_charge = a.player.ultimate_charge_max
		await frames(2)
		check(not bool(e.get("dimmed")) and not bool(r.get("dimmed")) and bool(r.get("glow")), "đủ → hai ô sáng")
		var bar := root.find_children("*", "WeaponBar", true, false)[0] as WeaponBar
		var slots := bar.find_children("*", "WeaponSlot", true, false).filter(func(s: Control) -> bool: return s.visible)
		check(slots.size() == 2, "chỉ hiện vũ khí đã có (%d)" % slots.size())
		check(slots.all(func(s: Control) -> bool: return not s.get_global_rect().intersects(skills.get_global_rect())), "ô chiêu không đè ô vũ khí")

	await t_combat_look(a, hud)
	await t_pointers(a, hud)
	await t_boss_bar_phone(hud)
	await t_shop_side(a)

	# --- gục ngã
	erm.gold = 64
	F.handle_player_death(a, a.player)
	await frames(5)
	var rm := modal("revive")
	check_text(rm, "Hồi sinh")
	var ended := [0]
	rm.connect("end_chosen", func() -> void: ended[0] += 1)
	(rm.find_child("EndRunButton", true, false) as Button).pressed.emit()
	await frames(2)
	check(ended[0] == 0 and rm.find_child("ConfirmEndButton", true, false) != null, "đủ Vàng mà bấm Kết thúc → hỏi lại")
	var keep := rm.find_child("KeepButton", true, false) as Button
	check(keep != null, "có nút Chơi tiếp")
	if keep != null:
		keep.pressed.emit()
	await frames(2)
	erm.gold = 0
	rm.call("refresh")
	await frames(1)
	check((rm.find_child("ReviveButton", true, false) as Button).disabled, "không đủ Vàng → nút Hồi sinh mờ")
	(rm.find_child("EndRunButton", true, false) as Button).pressed.emit()
	await frames(5)
	check(ended[0] == 1, "không đủ Vàng → kết thúc luôn, không hỏi")
	var sum := modal("summary")
	check(sum != null and bool(sum.get("is_open")), "hiện Tổng kết")
	if sum != null:
		check_text(sum, "Tổng kết")
		# lượt dài: chỉ vẽ 3 Boss gần nhất, số còn lại gộp ở cờ xuất phát; bản lưu thiếu tên Boss vẫn mở được
		erm.last_summary.merge({"bosses_defeated": 7, "boss_log": ["elderroot", "pharaoh", "mire", "dragon", "", "mire", "golem"]}, true)
		sum.call("refresh")
		await frames(1)
		var older := sum.find_child("OlderBosses", true, false) as Label
		check(older != null and older.text == "+4" and sum.find_child("Beaten_2", true, false) != null and sum.find_child("FoxyHere", true, false) != null,
			"bản đồ lượt 7 Boss: 3 Boss gần nhất, cờ ghi +4, Foxy ở chặng kế")
	print("KẾT QUẢ: %d FAIL" % fails)
	quit(1 if fails > 0 else 0)
