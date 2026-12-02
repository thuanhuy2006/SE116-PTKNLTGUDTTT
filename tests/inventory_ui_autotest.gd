extends SceneTree

## Kiểm tra tự động Inventory UI (1440 x 800):
## - Lưới 4x4 (600x600) với 16 ô phẳng (138x138, gap 16) nằm trong scene, không dựng lúc chạy.
## - Ô nguyên liệu là component authored trong inventory_slot.tscn (nền, badge số lượng, bóng dập lõm, dấu góc).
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


## Gửi một phím thật qua viewport (nhấn + nhả) để kiểm tra điều hướng focus bằng bàn phím.
func _press_key(code: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = code
	down.physical_keycode = code
	down.pressed = true
	root.push_input(down)
	var up := down.duplicate() as InputEventKey
	up.pressed = false
	root.push_input(up)


## Tên control đang giữ focus của viewport (rỗng khi không có).
func _focus_name() -> String:
	var owner := root.gui_get_focus_owner()
	return String(owner.name) if owner != null else ""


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


## Mã nguyên liệu mà PreviewArtwork đang vẽ ("" khi node không có API đó hoặc trang trống) —
## dùng `has_method` để một node cũ chưa chuyển vào scene ghi FAIL chứ không làm đứt lượt chạy.
func _drawn_item_id(node: Node) -> String:
	if node == null or not node.has_method("get_drawn_item_id"):
		return ""
	return String(node.call("get_drawn_item_id"))


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = Vector2i(1152, 648)
	print("== Task 1: InventorySlot (component authored trong scene)")
	var slot_packed: PackedScene = load("res://ui/inventory/inventory_slot.tscn")
	check(slot_packed != null, "load được ui/inventory/inventory_slot.tscn")
	if slot_packed == null:
		quit(1)
		return
	var slot_text := FileAccess.get_file_as_string("res://ui/inventory/inventory_slot.tscn")
	var slot_src := FileAccess.get_file_as_string("res://ui/inventory/inventory_slot.gd")
	check(not slot_src.is_empty(), "đọc được ui/inventory/inventory_slot.gd")
	check(_scene_node_authored(slot_text, "InnerShadow", ".", false), "bóng dập lõm InnerShadow được viết trong scene")
	check(_scene_node_authored(slot_text, "CornerMarkers", ".", false), "dấu góc CornerMarkers được viết trong scene")
	check(_scene_node_authored(slot_text, "QuantityBadge", ".", false), "badge số lượng QuantityBadge được viết trong scene")
	check(_scene_node_authored(slot_text, "QuantityLabel", "QuantityBadge", false), "nhãn số lượng nằm trong badge trong scene")
	var slot_root_block := _scene_block(slot_text, "InventorySlot")
	check(slot_root_block.contains("custom_minimum_size = Vector2(138, 138)")
		and slot_root_block.contains("theme_override_styles/normal = SubResource(")
		and slot_root_block.contains("theme_override_styles/focus = SubResource("),
		"kích thước 138x138 + nền phẳng + viền focus được authored trong inventory_slot.tscn")
	check(not slot_src.contains("add_child(") and not slot_src.contains("PanelContainer.new")
		and not slot_src.contains("Label.new") and not slot_src.contains("ColorRect.new"),
		"InventorySlot không dựng node lúc chạy")
	var slot: Button = slot_packed.instantiate()
	root.add_child(slot)
	await process_frame
	check(slot.custom_minimum_size == Vector2(138, 138), "ô slot đúng kích thước 138x138 (4x138 + 3x16 = 600)")
	var st := slot.get_theme_stylebox("normal") as StyleBoxFlat
	check(st != null and st.border_width_left == 0 and st.shadow_size == 0, "ô slot phẳng hoàn toàn, không viền nổi, không bóng đổ")
	var inner_shadow := slot.get_node_or_null("InnerShadow") as Control
	var corners := slot.get_node_or_null("CornerMarkers") as Control
	check(inner_shadow != null and inner_shadow.get_child_count() == 6,
		"bóng dập lõm 4 mép authored thành 6 dải sáng/tối")
	check(corners != null and corners.get_child_count() == 8 and not corners.visible, "8 dấu góc authored, ẩn khi ô chưa chọn")
	var shadow_rects: Array[Rect2] = []
	if inner_shadow != null:
		for child in inner_shadow.get_children():
			shadow_rects.append(Rect2((child as Control).position, (child as Control).size))
	check(shadow_rects == [
		Rect2(2, 0, 134, 3), Rect2(0, 2, 3, 134), Rect2(3, 3, 132, 3),
		Rect2(3, 3, 3, 132), Rect2(3, 136, 132, 2), Rect2(136, 3, 2, 132),
	], "bóng dập lõm giữ đúng 6 dải như bản vẽ cũ (mép trên/trái tối, mép dưới/phải sáng)")
	var corner_rects: Array[Rect2] = []
	if corners != null:
		for child in corners.get_children():
			corner_rects.append(Rect2((child as Control).position, (child as Control).size))
	check(corner_rects == [
		Rect2(5, 5, 18, 4), Rect2(5, 5, 4, 18), Rect2(115, 5, 18, 4), Rect2(129, 5, 4, 18),
		Rect2(5, 129, 18, 4), Rect2(5, 115, 4, 18), Rect2(115, 129, 18, 4), Rect2(129, 115, 4, 18),
	], "8 dấu góc giữ đúng vị trí 18x4 cách mép 5 px như bản vẽ cũ")
	var qty_badge := slot.get_node_or_null("QuantityBadge") as PanelContainer
	var qty_label := slot.get_node_or_null("QuantityBadge/QuantityLabel") as Label
	check(qty_badge != null and not qty_badge.visible and slot.call("get_quantity_text") == "",
		"ô mới khởi đầu ở trạng thái trống authored (badge ẩn, không có số)")
	slot.call("set_item", {"id": "amber", "name": "Hổ Phách Rừng", "count": 24, "icon_type": "amber"})
	check(slot.call("get_quantity_text") == "24", "số lượng chỉ hiện con số '24', không có chữ 'x'")
	check(qty_badge != null and qty_badge.visible, "có khung nền nhỏ (badge/pill) bo góc màu tối mờ sau con số số lượng")
	check(qty_label != null and qty_label.get_theme_font_size("font_size") >= 22, "cỡ chữ số lượng rõ nét trong badge")
	slot.call("set_selected", true)
	check(corners != null and corners.visible, "ô đang chọn hiện dấu góc (corner brackets)")
	slot.call("set_selected", false)
	check(corners != null and not corners.visible, "bỏ chọn ẩn dấu góc")
	slot.call("set_item", {})
	check(slot.call("get_quantity_text") == "" and (qty_badge == null or not qty_badge.visible), "ô trống ẩn khung badge và nhãn số lượng")
	slot.free()

	# Hợp đồng cũ: cấu hình ô trước khi gắn vào cây vẫn đúng sau _ready.
	var pre_slot: Button = slot_packed.instantiate()
	pre_slot.call("set_item", {"id": "amber", "name": "Hổ Phách Rừng", "count": 3, "icon_type": "amber"})
	root.add_child(pre_slot)
	await process_frame
	check(pre_slot.call("get_quantity_text") == "3", "đặt item trước khi vào cây vẫn hiện số lượng sau _ready")
	pre_slot.free()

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
	check(_scene_node_authored(scene_text, "MaterialGrid", "BookFrame/LeftWing/LeftContent", true), "lưới %MaterialGrid được viết trong scene (không dựng lúc chạy)")
	var grid_block := _scene_block(scene_text, "MaterialGrid")
	check(grid_block.contains("columns = 4"), "lưới khai báo 4 cột trong scene")
	check(grid_block.contains("h_separation = 16") and grid_block.contains("v_separation = 16"), "khoảng cách 16 px giữa các ô được viết trong scene")
	check(grid_block.contains("custom_minimum_size = Vector2(600, 600)"), "lưới khai báo 600x600 trong scene")
	check(scene_text.contains("path=\"res://ui/inventory/inventory_slot.tscn\""), "lưới instance component ui/inventory/inventory_slot.tscn")
	var authored_slots := 0
	for i in 16:
		if _scene_node_authored(scene_text, "Slot_%02d" % i, "BookFrame/LeftWing/LeftContent/MaterialGrid", false):
			authored_slots += 1
	check(authored_slots == 16, "16 ô Slot_00..Slot_15 được viết trong scene (được %d)" % authored_slots)
	var ui_src := FileAccess.get_file_as_string("res://ui/inventory/inventory_ui.gd")
	check(not ui_src.is_empty() and not ui_src.contains("GridContainer.new") and not ui_src.contains("SLOT_SCRIPT.new"),
		"InventoryUI không dựng lưới / ô lúc chạy")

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
	var grid_order_ok := grid != null and grid.get_child_count() == 16
	var grid_cell_ok := grid_order_ok
	if grid_order_ok:
		for i in 16:
			var cell := grid.get_child(i) as Control
			if String(cell.name) != "Slot_%02d" % i:
				grid_order_ok = false
			# Bước 154 = 138 (ô) + 16 (khe); vị trí theo hàng ngang trước (row-major).
			var expected := Vector2(float(i % 4) * 154.0, float(i / 4) * 154.0)
			if cell.size != Vector2(138, 138) or cell.position.distance_to(expected) > 0.5:
				grid_cell_ok = false
	check(grid_order_ok, "16 ô xếp đúng thứ tự hàng ngang Slot_00..Slot_15 (row-major)")
	check(grid_cell_ok, "mỗi ô 138x138 và cách nhau 16 px (bước 154) theo row-major")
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

	print("== Task 6: Trang phải (Preview + Mô tả + Footer) authored trong scene (ADR 0004)")
	var right_page := "BookFrame/RightWing/RightContent"
	var desc_column := right_page + "/DescriptionArea/DescriptionColumn"
	var badge_row := desc_column + "/BadgeCenter/DropLocationBadge/BadgeRow"
	check(_scene_node_authored(scene_text, "PreviewBox", right_page, true),
		"ô Preview %PreviewBox được viết trong scene")
	check(_scene_node_authored(scene_text, "PreviewArtwork", right_page + "/PreviewBox", true),
		"node vẽ hình %PreviewArtwork được viết trong ô Preview")
	check(scene_text.contains("path=\"res://ui/inventory/preview_artwork.gd\""),
		"PreviewArtwork dùng script riêng ui/inventory/preview_artwork.gd (host không tự vẽ)")
	check(_scene_node_authored(scene_text, "DescriptionArea", right_page, true),
		"vùng mô tả %DescriptionArea được viết trong scene")
	check(_scene_node_authored(scene_text, "DescriptionColumn", right_page + "/DescriptionArea", false),
		"cột mô tả DescriptionColumn được viết trong scene")
	check(_scene_node_authored(scene_text, "ItemTitle", desc_column, true),
		"tên vật phẩm %ItemTitle được viết trong cột mô tả")
	check(_scene_node_authored(scene_text, "BadgeCenter", desc_column, false),
		"khung căn giữa nhãn BadgeCenter được viết trong scene")
	check(_scene_node_authored(scene_text, "DropLocationBadge", desc_column + "/BadgeCenter", true),
		"nhãn vị trí rơi %DropLocationBadge được viết trong scene")
	check(_scene_node_authored(scene_text, "BadgeRow", desc_column + "/BadgeCenter/DropLocationBadge", false),
		"hàng nội dung của nhãn BadgeRow được viết trong scene")
	check(_scene_node_authored(scene_text, "DropLocationLabel", badge_row, true),
		"chữ nhãn vị trí rơi %DropLocationLabel được viết trong scene")
	check(_scene_node_authored(scene_text, "EffectLabel", desc_column, true),
		"đoạn mô tả tác dụng %EffectLabel được viết trong cột mô tả")
	check(_scene_node_authored(scene_text, "FooterHintLabel", right_page, true),
		"dòng gợi ý chân trang %FooterHintLabel được viết trong scene")
	var preview_block := _scene_block(scene_text, "PreviewBox")
	check(preview_block.contains("offset_left = 928.0") and preview_block.contains("offset_top = 74.0")
		and preview_block.contains("offset_right = 1228.0") and preview_block.contains("offset_bottom = 374.0"),
		"ô Preview giữ đúng 300x300 tại (928, 74) trong scene")
	var desc_block := _scene_block(scene_text, "DescriptionArea")
	check(desc_block.contains("offset_left = 788.0") and desc_block.contains("offset_top = 404.0")
		and desc_block.contains("offset_right = 1368.0") and desc_block.contains("offset_bottom = 694.0"),
		"vùng mô tả giữ đúng 580x290 tại (788, 404) trong scene")
	var footer_block := _scene_block(scene_text, "FooterHintLabel")
	check(footer_block.contains("offset_left = 778.0") and footer_block.contains("offset_top = 720.0")
		and footer_block.contains("offset_right = 1378.0") and footer_block.contains("offset_bottom = 752.0"),
		"dòng gợi ý chân trang giữ đúng 600x32 tại (778, 720) trong scene")
	for token: String in ["Panel.new", "PanelContainer.new", "VBoxContainer.new", "HBoxContainer.new",
			"CenterContainer.new", "Label.new", "_build_remaining_content", "PreviewArtworkCanvas"]:
		check(not ui_src.contains(token), "InventoryUI không còn dựng trang phải lúc chạy ('%s')" % token)

	var artwork := preview.get_node_or_null("PreviewArtwork") as Control
	check(artwork != null and artwork is PreviewArtwork,
		"ô Preview chứa đúng component PreviewArtwork của scene")
	check(artwork != null and preview.get_child_count() == 1,
		"ô Preview chỉ có duy nhất node vẽ hình, không thêm node lúc chạy")
	inv.call("select_slot", 1)
	check(_drawn_item_id(artwork) == "sand_gem",
		"chọn ô 2 -> PreviewArtwork nhận đúng Ngọc Sa Thạch để vẽ")
	inv.call("select_slot", 0)
	check(_drawn_item_id(artwork) == "amber",
		"chọn ô 1 -> PreviewArtwork nhận đúng Hổ Phách Rừng để vẽ")
	var no_materials: Array[Dictionary] = []
	inv.call("set_materials", no_materials)
	check(item_title.text == "" and not drop_badge.visible and effect_label.text == ""
		and _drawn_item_id(artwork) == "",
		"không còn nguyên liệu: trang phải trống authored (không tên, không nhãn, không hình)")
	inv.call("open", 24)

	# Trang phải bố cục tuyệt đối trong khung sách 1440x800: canvas đổi thì sách co giãn
	# quanh tâm, còn vị trí / bề rộng chữ trong trang giữ nguyên nên không bị cắt.
	for canvas: Vector2i in [Vector2i(1152, 648), Vector2i(1024, 768), Vector2i(2560, 1080)]:
		root.size = canvas
		await process_frame
		await process_frame
		check(preview.position == Vector2(928, 74) and preview.size == Vector2(300, 300)
			and desc_box.position == Vector2(788, 404) and desc_box.size == Vector2(580, 290),
			"canvas %s: ô Preview và vùng mô tả giữ đúng vị trí / kích thước authored" % str(canvas))
		check(effect_label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART
			and effect_label.custom_minimum_size.x == 520.0
			and effect_label.position.x >= 0.0
			and effect_label.position.x + effect_label.size.x <= desc_box.size.x + 0.5,
			"canvas %s: đoạn mô tả tự xuống dòng trong bề rộng 520 px của vùng mô tả" % str(canvas))
		check(absf(book.get_global_rect().get_center().x - float(canvas.x) * 0.5) <= 0.5,
			"canvas %s: khung sách vẫn căn giữa ngang sau khi đổi canvas" % str(canvas))
	root.size = Vector2i(1152, 648)
	await process_frame
	await process_frame
	inv.call("open", 24)
	if close_btn != null:
		close_btn.pressed.emit()
	check(not inv.visible, "bấm nút X (%CloseButton) đóng InventoryUI")
	inv.call("open", 24)

	# Điều hướng focus bằng bàn phím thật: mũi tên đi theo đúng thứ tự row-major của lưới.
	var first_slot := grid.get_child(0) as Control
	first_slot.grab_focus()
	await process_frame
	check(root.gui_get_focus_owner() == first_slot, "ô đầu tiên Slot_00 nhận focus")
	var focus_path: Array[String] = []
	for i in 3:
		_press_key(KEY_RIGHT)
		await process_frame
		focus_path.append(_focus_name())
	_press_key(KEY_DOWN)
	await process_frame
	focus_path.append(_focus_name())
	check(focus_path == ["Slot_01", "Slot_02", "Slot_03", "Slot_07"],
		"mũi tên đi row-major: 00 -> 01 -> 02 -> 03, xuống 07 (%s)" % str(focus_path))
	var selected := grid.get_child(0) as InventorySlot
	var other := grid.get_child(1) as InventorySlot
	inv.call("select_slot", 0)
	check(selected != null and selected.is_selected() and selected.get_node("CornerMarkers").visible,
		"ô đang chọn hiện dấu góc authored")
	check(other != null and not other.is_selected() and not other.get_node("CornerMarkers").visible,
		"ô khác không có dấu góc")
	var emitted: Array = []
	var on_selected := func(index: int, data: Dictionary) -> void:
		emitted.append({"index": index, "id": String(data.get("id", ""))})
	inv.slot_selected.connect(on_selected)
	inv.call("select_slot", 0)
	inv.slot_selected.disconnect(on_selected)
	check(emitted.size() == 1 and int(emitted[0]["index"]) == 0 and String(emitted[0]["id"]) == "amber",
		"chọn ô phát slot_selected đúng index + dữ liệu nguyên liệu")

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
	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
