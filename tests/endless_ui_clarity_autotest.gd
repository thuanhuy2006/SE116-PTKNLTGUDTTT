extends SceneTree

## Giao diện Vô Tận "ít chữ, đủ thông tin": cỡ chữ tối thiểu trên màn 20:9, khung thẻ vũ khí đúng vùng của Boss, mũi tên
## thợ rèn có chân dung, máy tính hiện chiêu E / R (điện thoại thì không – đã có nút), bỏ cuộc phải xác nhận.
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


func _run() -> void:
	root.size = Vector2i(1600, 720)
	erm = root.get_node("EndlessRunManager")
	var w_script: GDScript = load("res://ui/endless/endless_weapon_select.gd")
	var shop: GDScript = load("res://ui/endless/shop/smith_shop_view.gd")
	for pair: Array in [[&"Sword", "forest_sword"], [&"Fan", "desert"], [&"Gun", "forest_swamp"], [&"Hammer", "lava"]]:
		check(w_script.WEAPON_META[pair[0]].frame == pair[1] and shop.FRAMES[pair[0]] == pair[1], "khung %s = vùng của Boss (%s)" % pair)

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
		var e := skills.get_node("SkillE") as TouchButton
		var r := skills.get_node("SkillR") as TouchButton
		check((e.get_node("Key") as Label).text == "E" and (r.get_node("Key") as Label).text == "R", "ô chiêu ghi đúng phím")
		a.player.set_passive(0)
		a.player.ultimate_charge = 10.0
		await frames(2)
		check(bool(e.get("_dimmed")) and bool(r.get("_dimmed")), "chưa đủ năng lượng / Nộ → hai ô tối")
		a.player.set_passive(20)
		a.player.ultimate_charge = a.player.ultimate_charge_max
		await frames(2)
		check(not bool(e.get("_dimmed")) and not bool(r.get("_dimmed")) and bool(r.get("_glow")), "đủ → hai ô sáng")
		var bar := root.find_children("*", "WeaponBar", true, false)[0] as WeaponBar
		var slots := bar.find_children("*", "WeaponSlot", true, false).filter(func(s: Control) -> bool: return s.visible)
		check(slots.size() == 2, "chỉ hiện vũ khí đã có (%d)" % slots.size())
		check(slots.all(func(s: Control) -> bool: return not s.get_global_rect().intersects(skills.get_global_rect())), "ô chiêu không đè ô vũ khí")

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
	print("KẾT QUẢ: %d FAIL" % fails)
	quit(1 if fails > 0 else 0)
