extends SceneTree

## Kiểm tra tự động Inventory UI (1440 x 800, scene-authored thụ động + GameManager host):
## - Lưới 4x4 (600x600) với 16 ô InventorySlot phẳng (138x138, gap 16), icon WebP, số lượng không va chạm góc.
## - Ô ảnh Preview (300x300) phẳng hoàn toàn, chỉ chứa duy nhất TextureRect PreviewArtwork.
## - Tiêu đề "TÚI ĐỒ", font đóng gói philosopher_bold / be_vietnam_pro_medium (không SystemFont).
## - Nền sách grimoire_spread.webp qua AtlasTexture trên %BookRoughPaper / %BookRoughPaperRight.
## - Pause, input, đồng bộ số lượng, click chuột thật và hoạt ảnh mở/đóng đều đi qua GameManager host.

var _fails := 0
var _checks := 0


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("  OK   ", msg)
	else:
		_fails += 1
		print("  FAIL ", msg)


func _initialize() -> void:
	_run.call_deferred()


func _has_system_font(node: Node) -> bool:
	if node is Control:
		var ctrl := node as Control
		for fn: StringName in [&"font", &"normal_font", &"bold_font"]:
			if ctrl.has_theme_font_override(fn):
				var f := ctrl.get_theme_font(fn)
				if f is SystemFont:
					return true
				if f is FontVariation and (f as FontVariation).base_font is SystemFont:
					return true
	for ch in node.get_children():
		if _has_system_font(ch):
			return true
	return false


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = Vector2i(1152, 648)
	var gm := root.get_node_or_null("GameManager")
	check(gm != null, "có autoload GameManager làm host")
	if gm == null:
		quit(1)
		return

	print("== Task 1: InventorySlot (.tscn)")
	var slot_packed: PackedScene = load("res://ui/inventory/inventory_slot.tscn")
	check(slot_packed != null, "load được ui/inventory/inventory_slot.tscn")
	if slot_packed == null:
		quit(1)
		return
	var slot := slot_packed.instantiate() as InventorySlot
	root.add_child(slot)
	await process_frame
	check(slot.custom_minimum_size == Vector2(138, 138), "ô slot đúng kích thước 138x138 (4x138 + 3x16 = 600)")
	var st := slot.get_theme_stylebox("normal") as StyleBoxFlat
	check(st != null and st.border_width_left == 0 and st.shadow_size == 0, "ô slot phẳng hoàn toàn, không viền nổi, không bóng đổ")
	slot.set_item({"id": "amber", "name": "Hổ Phách Rừng", "count": 24, "icon_type": "amber"})
	slot.set_selected(true)
	await process_frame
	check(slot.get_quantity_text() == "24", "số lượng chỉ hiện con số '24', không có chữ 'x'")
	var icon_rect := slot.get_node_or_null("Icon") as TextureRect
	check(icon_rect != null and icon_rect.visible and icon_rect.texture != null
		and icon_rect.texture.resource_path == "res://assets/ui/materials/mat_amber.webp",
		"ô slot dùng icon WebP mat_amber.webp")
	var qty_badge := slot.get_node_or_null("QuantityBadge") as PanelContainer
	var qty_label := slot.get_node_or_null("QuantityBadge/QuantityLabel") as Label
	check(qty_badge != null and qty_badge.visible, "có khung nền nhỏ (badge/pill) bo góc màu tối mờ sau con số số lượng")
	check(qty_label != null and qty_label.get_theme_font_size("font_size") >= 22, "cỡ chữ số lượng rõ nét trong badge")
	var brackets := slot.get_node_or_null("SelectionBrackets") as Control
	var collision := false
	if brackets != null and qty_badge != null:
		var badge_rect := qty_badge.get_global_rect()
		for ch in brackets.get_children():
			if ch is ColorRect and badge_rect.intersects((ch as ColorRect).get_global_rect()):
				collision = true
	check(brackets != null and brackets.visible and not collision, "badge '24' không đụng 8 mảnh góc vuông chọn ô")
	slot.set_item({})
	check(slot.get_quantity_text() == "" and (qty_badge == null or not qty_badge.visible), "ô trống ẩn khung badge và nhãn số lượng")
	slot.free()

	print("== Task 2: InventoryUI Grimoire Layout (1440 x 800)")
	var packed: PackedScene = load("res://ui/inventory/inventory_ui.tscn")
	check(packed != null, "load được ui/inventory/inventory_ui.tscn")
	if packed == null:
		quit(1)
		return
	GameMaterials.set_count(GameMaterials.AMBER, 24)
	GameMaterials.set_count(GameMaterials.SAND_GEM, 12)
	GameMaterials.set_count(GameMaterials.SWAMP_SCALE, 5)
	var inv := packed.instantiate() as InventoryUI
	root.add_child(inv)
	gm.call("bind_inventory", inv)
	gm.call("open_inventory", "items", 24)
	await process_frame
	await process_frame

	var book := inv.get_node_or_null("%BookFrame") as Control
	var grid := inv.get_node_or_null("%MaterialGrid") as GridContainer
	var preview := inv.get_node_or_null("%PreviewBox") as Panel
	var preview_art := inv.get_node_or_null("%PreviewBox/PreviewArtwork") as TextureRect
	var desc_box := inv.get_node_or_null("%DescriptionArea") as Control
	var item_title := inv.get_node_or_null("%ItemTitle") as Label
	var drop_badge := inv.get_node_or_null("%DropLocationBadge") as PanelContainer
	var drop_label := inv.get_node_or_null("%DropLocationLabel") as Label
	var effect_label := inv.get_node_or_null("%EffectLabel") as Label

	check(book != null and book.size == Vector2(1440, 800), "khung chính BookFrame đúng 1440x800")
	check(grid != null and grid.columns == 4 and grid.get_child_count() == 16, "lưới vật phẩm đúng 4x4 = 16 ô")
	check(grid != null and grid.size == Vector2(600, 600), "lưới vật phẩm đúng 600x600")
	check(preview != null and preview.size == Vector2(300, 300), "ô Preview bên phải đúng 300x300")
	var prev_style := preview.get_theme_stylebox("panel") as StyleBoxFlat if preview else null
	check(prev_style != null and prev_style.border_width_left == 0 and prev_style.shadow_size == 0, "ô Preview phẳng hoàn toàn")
	check(preview != null and preview.get_child_count() == 1 and preview_art != null
		and preview_art.texture != null
		and preview_art.texture.resource_path == "res://assets/ui/materials/mat_amber.webp",
		"ô Preview chỉ chứa duy nhất PreviewArtwork dùng mat_amber.webp")
	check(desc_box != null and not (desc_box is Panel) and not (desc_box is PanelContainer), "vùng mô tả không có khung bo")
	check(drop_badge != null and drop_label != null and drop_label.text.begins_with("Vị trí rơi:"), "vị trí rơi nằm trong một nhãn (badge)")
	check(effect_label != null and effect_label.text.length() > 10, "có hiển thị mô tả tác dụng của nguyên liệu")
	check(desc_box != null and desc_box.find_children("*", "Button", true, false).is_empty(), "không có nút Sử dụng / Trang bị")
	check(not _has_system_font(inv), "không còn SystemFont fallback trong toàn bộ InventoryUI và SkillTreePage")
	check(item_title != null and item_title.get_theme_font("font") is FontFile
		and item_title.get_theme_font("font").resource_path == "res://assets/fonts/philosopher_bold.ttf",
		"tiêu đề vật phẩm dùng philosopher_bold.ttf")
	check(effect_label != null and effect_label.get_theme_font("font") is FontFile
		and effect_label.get_theme_font("font").resource_path == "res://assets/fonts/be_vietnam_pro_medium.ttf",
		"mô tả tác dụng dùng be_vietnam_pro_medium.ttf")

	print("== Tinh chỉnh hoàn thiện (Grimoire, Close button, Typography, Footer hint)")
	var close_btn := inv.get_node_or_null("%CloseButton") as Button
	var inv_header := inv.get_node_or_null("%InventoryHeader") as Label
	var footer_hint := inv.get_node_or_null("%FooterHintLabel") as Label
	var left_paper := inv.get_node_or_null("%BookRoughPaper") as TextureRect
	var right_paper := inv.get_node_or_null("%BookRoughPaperRight") as TextureRect
	check(inv_header != null and inv_header.text == "TÚI ĐỒ", "tiêu đề trang trái là tiếng Việt 'TÚI ĐỒ'")
	check(left_paper != null and right_paper != null
		and left_paper.texture is AtlasTexture and right_paper.texture is AtlasTexture
		and (left_paper.texture as AtlasTexture).atlas != null
		and (left_paper.texture as AtlasTexture).atlas.resource_path == "res://assets/ui/inventory/grimoire_spread.webp"
		and (right_paper.texture as AtlasTexture).atlas.resource_path == "res://assets/ui/inventory/grimoire_spread.webp",
		"mặt giấy 2 trang dùng AtlasTexture từ grimoire_spread.webp")
	check(close_btn != null and inv_header != null and absf(close_btn.position.y - inv_header.position.y) <= 12.0,
		"có nút đóng X ở góc trên phải trang phải, ngang hàng tiêu đề TÚI ĐỒ")
	check(item_title.get_theme_font_size("font_size") == 48, "giữ cỡ chữ tên vật phẩm 48px")
	check(drop_label.get_theme_font_size("font_size") == 20, "giữ cỡ chữ nhãn vị trí rơi 20px")
	check(effect_label.get_theme_font_size("font_size") == 24 and effect_label.get_theme_color("font_color").is_equal_approx(Color("#4A3F35")),
		"giữ cỡ chữ đoạn mô tả 24px màu nâu sẫm #4A3F35")
	check(footer_hint != null and footer_hint.text.contains("[Chuột trái]") and (footer_hint.text.contains("[B]") or footer_hint.text.contains("[ESC]")),
		"có dòng gợi ý phím tắt ở sát đáy trang phải")

	if close_btn != null:
		close_btn.pressed.emit()
	await process_frame
	check(not inv.visible, "bấm nút X (%CloseButton) qua host đóng InventoryUI")
	gm.call("open_inventory", "items", 24)

	inv.select_slot(1)
	check(item_title.text == "Ngọc Sa Thạch", "chọn ô 2 -> đổi sang Ngọc Sa Thạch")
	inv.select_slot(15)
	check(item_title.text == "Ngọc Sa Thạch", "bấm vào ô trống vẫn giữ nguyên hiển thị nguyên liệu đang chọn")

	print("== Task 3: Đồng bộ Amber & Mở/Đóng qua GameManager host")
	gm.call("close_inventory")
	await process_frame
	check(not inv.visible, "close_inventory() ẩn InventoryUI")
	gm.call("open_inventory", "items", 37)
	check(inv.visible, "open_inventory('items', 37) hiện InventoryUI")
	var slot0 := grid.get_child(0) as InventorySlot
	check(slot0.get_quantity_text() == "37", "ô Hổ Phách Rừng đồng bộ đúng số lượng 37")
	check((grid.get_child(1) as InventorySlot).get_quantity_text() == "12"
		and (grid.get_child(2) as InventorySlot).get_quantity_text() == "5",
		"ô Ngọc Sa Thạch / Vảy Đầm đồng bộ đúng số lượng GameMaterials")
	gm.call("close_inventory")
	await process_frame
	check(not inv.visible, "đóng lại sau khi kiểm tra đồng bộ")

	print("== Task 5: Mouse click & Pause chặn điều khiển nhân vật khi mở Inventory")
	gm.call("open_inventory", "items", 24)
	await process_frame
	await process_frame
	var slot1 := grid.get_child(1) as Button
	var click_pos := slot1.get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = click_pos
	press.global_position = click_pos
	root.push_input(press)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release)
	await process_frame
	check(item_title.text == "Ngọc Sa Thạch", "click chuột trái thật vào ô 2 chọn được Ngọc Sa Thạch")
	check(paused, "khi mở InventoryUI qua host thì game tạm dừng (paused = true)")

	gm.call("close_inventory")
	await process_frame
	check(not paused, "sau khi đóng InventoryUI thì game tiếp tục bình thường (paused = false)")

	var foxy_packed := load("res://entities/player_3d/foxy_3d.tscn") as PackedScene
	if foxy_packed != null:
		var foxy := foxy_packed.instantiate() as Node3D
		var layer := CanvasLayer.new()
		layer.layer = 20
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(foxy)
		root.add_child(layer)
		inv.get_parent().remove_child(inv)
		layer.add_child(inv)
		gm.call("bind_inventory", inv, layer)
		await physics_frame
		await physics_frame
		gm.call("open_inventory", "items", 24)
		await process_frame
		await process_frame
		var s2_pos := (grid.get_child(2) as Button).get_global_rect().get_center()
		var p2 := InputEventMouseButton.new()
		p2.button_index = MOUSE_BUTTON_LEFT
		p2.pressed = true
		p2.position = s2_pos
		p2.global_position = s2_pos
		root.push_input(p2)
		var r2 := p2.duplicate() as InputEventMouseButton
		r2.pressed = false
		root.push_input(r2)
		await physics_frame
		await process_frame
		var fsm = foxy.get("fsm")
		var state_name := String(fsm.current_state.name).to_lower() if fsm and fsm.current_state else ""
		check(item_title.text == "Vảy Đầm", "trong CanvasLayer: click chuột trái vào ô 3 chọn được Vảy Đầm")
		check(state_name != "" and state_name != "attack", "trong CanvasLayer: click chuột trái khi mở Inventory không làm Foxy đánh (state = %s)" % state_name)
		gm.call("close_inventory")
		await process_frame
		layer.remove_child(inv)
		root.add_child(inv)
		gm.call("bind_inventory", inv, null)
		layer.free()
		foxy.free()

	print("== Task 4: Hiệu ứng hoạt ảnh Đóng / Mở sách (Book Open & Close Animation)")
	var flip_overlay := inv.get_node_or_null("%BookFlipOverlay") as Control
	var left_wing := inv.get_node_or_null("%LeftWing") as Control
	var right_wing := inv.get_node_or_null("%RightWing") as Control
	check(flip_overlay != null and left_wing != null and right_wing != null, "có đủ LeftWing, RightWing và BookFlipOverlay")
	gm.set("inv_force_animate_in_headless", true)
	gm.call("open_inventory", "items", 24)
	check(inv.visible and inv.get_open_progress() < 0.5, "bắt đầu mở sách: open_progress khởi đầu < 0.5")
	await create_timer(0.18, true).timeout
	var mid_open := inv.get_open_progress()
	check(mid_open > 0.1 and mid_open < 0.99 and left_wing.scale.x < 1.0, "giữa quá trình mở sách: cánh sách xòe dần (progress = %.2f)" % mid_open)
	await create_timer(0.38, true).timeout
	check(is_equal_approx(inv.get_open_progress(), 1.0) and left_wing.scale.is_equal_approx(Vector2.ONE) and right_wing.scale.is_equal_approx(Vector2.ONE),
		"mở sách hoàn tất: progress = 1.0, hai trang mở phẳng 100%")
	gm.call("close_inventory")
	await create_timer(0.14, true).timeout
	var mid_close := inv.get_open_progress()
	check(inv.visible and mid_close > 0.01 and mid_close < 0.95, "giữa quá trình đóng sách: sách vẫn hiện (progress = %.2f)" % mid_close)
	await create_timer(0.32, true).timeout
	check(not inv.visible and is_equal_approx(inv.get_open_progress(), 0.0), "đóng sách hoàn tất: progress = 0.0 và tự ẩn InventoryUI")
	gm.set("inv_force_animate_in_headless", false)

	inv.free()
	print("\nKẾT QUẢ: %d/%d đạt" % [_checks - _fails, _checks])
	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
