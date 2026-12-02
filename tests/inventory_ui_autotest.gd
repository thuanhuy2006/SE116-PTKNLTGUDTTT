extends SceneTree

## Kiểm tra tự động Inventory UI (1440 x 800):
## - Lưới 4x4 (600x600) với 16 ô phẳng (138x138, gap 16), số lượng to rõ ở góc dưới phải (không có chữ x).
## - Ô ảnh Preview (300x300) phẳng hoàn toàn, chỉ chứa hình nguyên liệu.
## - Vùng mô tả không có khung bo, vị trí rơi hiển thị dạng nhãn (badge), có mô tả tác dụng, không có nút bấm.
## - Font tiếng Việt không lỗi dấu và đồng bộ số lượng với AmberPickup.total.

var _fails := 0
var _checks := 0


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("  OK   ", msg)
	else:
		_fails += 1
		print("  FAIL ", msg)


## Lấy nguyên khối khai báo của một node trong file .tscn (từ dòng [node ...] tới dòng [ kế tiếp).
func _scene_block(text: String, node_name: String) -> String:
	var start := text.find("[node name=\"%s\"" % node_name)
	if start < 0:
		return ""
	var end := text.find("\n[", start + 1)
	return text.substr(start, (end if end >= 0 else text.length()) - start)


## Node phải được viết trong scene (ADR 0004): đúng cha, và có cờ unique name khi cần.
func _scene_node_authored(text: String, node_name: String, parent: String, unique: bool) -> bool:
	var block := _scene_block(text, node_name)
	if block.is_empty() or not block.contains("parent=\"%s\"" % parent):
		return false
	return not unique or block.contains("unique_name_in_owner = true")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = Vector2i(1152, 648)
	print("== Task 1: InventorySlot")
	var slot_script: GDScript = load("res://ui/inventory/inventory_slot.gd")
	check(slot_script != null, "load được ui/inventory/inventory_slot.gd")
	if slot_script == null:
		quit(1)
		return
	var slot: Button = slot_script.new()
	root.add_child(slot)
	await process_frame
	check(slot.custom_minimum_size == Vector2(138, 138), "ô slot đúng kích thước 138x138 (4x138 + 3x16 = 600)")
	var st := slot.get_theme_stylebox("normal") as StyleBoxFlat
	check(st != null and st.border_width_left == 0 and st.shadow_size == 0, "ô slot phẳng hoàn toàn, không viền nổi, không bóng đổ")
	slot.call("set_item", {"id": "amber", "name": "Hổ Phách Rừng", "count": 24, "icon_type": "amber"})
	check(slot.call("get_quantity_text") == "24", "số lượng chỉ hiện con số '24', không có chữ 'x'")
	var qty_badge := slot.get_node_or_null("QuantityBadge") as PanelContainer
	var qty_label := slot.get_node_or_null("QuantityBadge/QuantityLabel") as Label
	check(qty_badge != null and qty_badge.visible, "có khung nền nhỏ (badge/pill) bo góc màu tối mờ sau con số số lượng")
	check(qty_label != null and qty_label.get_theme_font_size("font_size") >= 22, "cỡ chữ số lượng rõ nét trong badge")
	slot.call("set_item", {})
	check(slot.call("get_quantity_text") == "" and (qty_badge == null or not qty_badge.visible), "ô trống ẩn khung badge và nhãn số lượng")
	slot.free()

	print("== Task 2: InventoryUI Book Layout (1440 x 800)")
	var packed: PackedScene = load("res://ui/inventory/inventory_ui.tscn")
	check(packed != null, "load được ui/inventory/inventory_ui.tscn")
	if packed == null:
		quit(1)
		return

	print("== Task 0: Khung sách nằm trong scene (ADR 0004)")
	var scene_text := FileAccess.get_file_as_string("res://ui/inventory/inventory_ui.tscn")
	check(not scene_text.is_empty(), "đọc được nội dung inventory_ui.tscn")
	check(_scene_node_authored(scene_text, "DimLayer", ".", false), "lớp phủ mờ DimLayer được viết trong scene")
	check(_scene_node_authored(scene_text, "BookFrame", ".", true), "khung sách %BookFrame được viết trong scene")
	var book_block := _scene_block(scene_text, "BookFrame")
	check(book_block.contains("offset_left = -144.0") and book_block.contains("offset_top = -76.0") and book_block.contains("offset_right = 1296.0") and book_block.contains("offset_bottom = 724.0"), "BookFrame 1440x800 đặt giữa canvas chuẩn 1152x648 trong scene")
	check(_scene_node_authored(scene_text, "LeftWing", "BookFrame", true), "cánh trái %LeftWing được viết trong scene")
	check(_scene_node_authored(scene_text, "RightWing", "BookFrame", true), "cánh phải %RightWing được viết trong scene")
	check(_scene_node_authored(scene_text, "PageLeft", "BookFrame/LeftWing", false), "xấp giấy trái PageLeft được viết trong scene")
	check(_scene_node_authored(scene_text, "PageRight", "BookFrame/RightWing", false), "xấp giấy phải PageRight được viết trong scene")
	check(_scene_node_authored(scene_text, "BookSpine", "BookFrame", false), "gáy sách BookSpine được viết trong scene")
	check(_scene_node_authored(scene_text, "LeftContent", "BookFrame/LeftWing", false), "vùng nội dung trái LeftContent được viết trong scene")
	check(_scene_node_authored(scene_text, "RightContent", "BookFrame/RightWing", false), "vùng nội dung phải RightContent được viết trong scene")
	check(_scene_node_authored(scene_text, "CloseButton", "BookFrame/RightWing/RightContent", true), "nút đóng %CloseButton được viết trong scene")
	check(_scene_node_authored(scene_text, "BookFlipOverlay", "BookFrame", true), "lớp lật trang %BookFlipOverlay được viết trong scene")
	check(_scene_node_authored(scene_text, "BookRoughPaper", "BookFrame/LeftWing", true), "lớp vân giấy %BookRoughPaper được viết trong scene")
	check(_scene_node_authored(scene_text, "BookPageEdges", "BookFrame/LeftWing", true), "lớp mép giấy %BookPageEdges được viết trong scene")

	# túi đồ chỉ hiện nguyên liệu đang có: Hổ phách 24, Ngọc sa thạch 12, Vảy đầm 5
	GameMaterials.set_count(GameMaterials.AMBER, 24)
	GameMaterials.set_count(GameMaterials.SAND_GEM, 12)
	GameMaterials.set_count(GameMaterials.SWAMP_SCALE, 5)
	var inv: Control = packed.instantiate()
	root.add_child(inv)
	await process_frame
	await process_frame

	var book := inv.get_node_or_null("%BookFrame") as Control
	var grid := inv.get_node_or_null("%MaterialGrid") as GridContainer
	var preview := inv.get_node_or_null("%PreviewBox") as Panel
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
	check(preview != null and preview.get_child_count() == 1, "ô Preview chỉ chứa duy nhất node vẽ ảnh nguyên liệu")
	check(desc_box != null and not (desc_box is Panel) and not (desc_box is PanelContainer), "vùng mô tả không có khung bo")
	check(drop_badge != null and drop_label != null and drop_label.text.begins_with("Vị trí rơi:"), "vị trí rơi nằm trong một nhãn (badge)")
	check(effect_label != null and effect_label.text.length() > 10, "có hiển thị mô tả tác dụng của nguyên liệu")
	check(desc_box != null and desc_box.find_children("*", "Button", true, false).is_empty(), "không có nút Sử dụng / Trang bị")
	check(item_title != null and item_title.get_theme_font("font") != null and effect_label.get_theme_font("font") != null, "đã gắn font hỗ trợ tiếng Việt")

	print("== Tinh chỉnh hoàn thiện (Close button, Typography, Footer hint, Book edges, Rough paper)")
	var close_btn := inv.get_node_or_null("%CloseButton") as Button
	var inv_header := inv.get_node_or_null("%InventoryHeader") as Label
	var footer_hint := inv.get_node_or_null("%FooterHintLabel") as Label
	var page_edges := inv.get_node_or_null("%BookPageEdges") as Control
	var rough_paper := inv.get_node_or_null("%BookRoughPaper") as Control
	check(book.get_node_or_null("BookCover") == null and book.get_node_or_null("CoverShadow") == null and book.get_node_or_null("SoftDropShadow") == null, "đã bỏ hoàn toàn viền đen/bìa tối ngoài cùng của sổ")
	check(rough_paper != null, "có lớp chất liệu giấy hơi sần sùi / vết giấy cũ nhẹ (%BookRoughPaper)")
	check(close_btn != null and inv_header != null and absf(close_btn.position.y - inv_header.position.y) <= 12.0, "có nút đóng X ở góc trên phải trang phải, ngang hàng tiêu đề INVENTORY")
	check(item_title.get_theme_font_size("font_size") == 48, "giữ cỡ chữ tên vật phẩm 48px Bold bạn đã chỉnh")
	check(drop_label.get_theme_font_size("font_size") == 20, "giữ cỡ chữ nhãn vị trí rơi 20px SemiBold Sans-Serif bạn đã chỉnh")
	check(effect_label.get_theme_font_size("font_size") == 24 and effect_label.get_theme_color("font_color").is_equal_approx(Color("#4A3F35")), "giữ cỡ chữ đoạn mô tả 24px màu nâu sẫm #4A3F35 bạn đã chỉnh")
	check(footer_hint != null and footer_hint.text.contains("[Chuột trái]") and footer_hint.text.contains("[ESC]"), "có dòng gợi ý phím tắt ở sát đáy trang phải")
	check(page_edges != null, "có lớp đường kẻ mảnh mô phỏng độ dày trang giấy hai bên sổ")
	inv.call("open", 24)
	if close_btn != null:
		close_btn.pressed.emit()
	check(not inv.visible, "bấm nút X (%CloseButton) đóng InventoryUI")
	inv.call("open", 24)

	inv.call("select_slot", 1)
	check(item_title.text == "Ngọc Sa Thạch", "chọn ô 2 -> đổi sang Ngọc Sa Thạch")
	inv.call("select_slot", 15)
	check(item_title.text == "Ngọc Sa Thạch", "bấm vào ô trống vẫn giữ nguyên hiển thị nguyên liệu đang chọn")

	print("== Task 3: Đồng bộ Amber & Mở/Đóng Inventory")
	inv.call("close")
	check(not inv.visible, "close() ẩn InventoryUI")
	inv.call("open", 37)
	check(inv.visible, "open(37) hiện InventoryUI")
	var slot0 := grid.get_child(0) as Button
	check(slot0.call("get_quantity_text") == "37", "ô Hổ Phách Rừng đồng bộ đúng số lượng 37")
	inv.call("open", 37)
	check((grid.get_child(1) as Button).call("get_quantity_text") == "12" and (grid.get_child(2) as Button).call("get_quantity_text") == "5", "ô Ngọc Sa Thạch / Vảy Đầm đồng bộ đúng số lượng GameMaterials")
	inv.call("toggle", 37)
	check(not inv.visible, "toggle() khi đang mở -> đóng InventoryUI")

	print("== Task 5: Mouse click & Pause chặn điều khiển nhân vật khi mở Inventory")
	# Test click chuột trái thật vào Slot_01 (trang trái) và CloseButton (trang phải)
	inv.call("open", 24)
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
	check(item_title.text == "Ngọc Sa Thạch", "click chuột trái thật vào ô 2 chọn được Ngọc Sa Thạch (không bị _right_wing chặn)")
	check(paused, "khi mở InventoryUI thì game phải tạm dừng (get_tree().paused = true) để không điều khiển nhân vật đánh/di chuyển")

	inv.call("close")
	await process_frame
	check(not paused, "sau khi đóng InventoryUI thì game tiếp tục bình thường (paused = false)")

	# Test với Foxy3D + CanvasLayer thật: mở Inventory rồi click chuột trái vào ô vật phẩm, Foxy không được đánh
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
		await physics_frame
		await physics_frame
		inv.call("open", 24)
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
		inv.call("close")
		await process_frame
		layer.remove_child(inv)
		root.add_child(inv)
		layer.free()
		foxy.free()

	print("== Task 4: Hiệu ứng hoạt ảnh Đóng / Mở sách (Book Open & Close Animation)")
	var flip_overlay := inv.get_node_or_null("%BookFlipOverlay") as Control
	var left_wing := inv.get_node_or_null("%LeftWing") as Control
	var right_wing := inv.get_node_or_null("%RightWing") as Control
	check(flip_overlay != null and left_wing != null and right_wing != null, "có đủ LeftWing, RightWing và BookFlipOverlay cho hiệu ứng lật mở sách")
	inv.set("force_animate_in_headless", true)
	inv.call("open", 24)
	check(inv.visible and float(inv.call("get_open_progress")) < 0.5, "bắt đầu mở sách: tiến trình open_progress khởi đầu từ mức khép (< 0.5)")
	await create_timer(0.18, true).timeout
	var mid_open := float(inv.call("get_open_progress"))
	check(mid_open > 0.1 and mid_open < 0.99 and left_wing.scale.x < 1.0, "giữa quá trình mở sách: cánh sách đang xòe dần (progress = %.2f)" % mid_open)
	await create_timer(0.38, true).timeout
	check(is_equal_approx(float(inv.call("get_open_progress")), 1.0) and left_wing.scale.is_equal_approx(Vector2.ONE) and right_wing.scale.is_equal_approx(Vector2.ONE), "mở sách hoàn tất: progress = 1.0, hai trang mở phẳng 100%")
	inv.call("close")
	await create_timer(0.14, true).timeout
	var mid_close := float(inv.call("get_open_progress"))
	check(inv.visible and mid_close > 0.01 and mid_close < 0.95, "giữa quá trình đóng sách: sách vẫn hiện để diễn hoạt khép trang (progress = %.2f)" % mid_close)
	await create_timer(0.32, true).timeout
	check(not inv.visible and is_equal_approx(float(inv.call("get_open_progress")), 0.0), "đóng sách hoàn tất: progress = 0.0 và tự ẩn InventoryUI")
	inv.set("force_animate_in_headless", false)

	inv.free()
	print("\nKẾT QUẢ: %d/%d đạt" % [_checks - _fails, _checks])
	quit(1 if _fails > 0 else 0)
