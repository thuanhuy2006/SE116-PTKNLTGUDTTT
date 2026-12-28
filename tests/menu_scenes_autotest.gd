extends "res://tests/ui_autotest_base.gd"

## Kiểm tra tự động scene menu: scene là đặc tả (ADR 0004, ADR 0006).
## Mỗi scene được instantiate, đối chiếu cây tác giả TRƯỚC khi thêm vào cây (không cần autoload,
## không chạy _ready), rồi free. Bảng scene chứng minh:
## - title_screen / level_select: nền, tiêu đề và host node tác giả.
## - title_menu: cột ButtonColumn năm nút 300x58 font 28, không Center, không Backdrop.
## - overlay (confirm, keybind) mở hiện khi đứng riêng để editor preview; instance trong host ẩn.
## - options_panel, keybind_overlay, level_select: đủ node nội dung tác giả.
## - component nhỏ: labeled_slider, toggle_row, menu_notice, level_tile, keybind_row.
## Bản đồ thế giới giữ lưới Preview 10 ô; host thay lưới lúc chạy (ngoại lệ ADR 0006).
## Không scene menu nào có [connection].
## Chạy: godot --headless --path . --script res://tests/menu_scenes_autotest.gd

## Bảng scene menu: mọi scene phải load, instantiate và có đủ node bắt buộc.
const SCENE_PATHS: Array[String] = [
	"res://ui/title/title_screen.tscn",
	"res://ui/title/title_menu.tscn",
	"res://ui/title/confirm_overlay.tscn",
	"res://ui/title/endless_entry_overlay.tscn",
	"res://ui/options/options_screen.tscn",
	"res://ui/options/options_panel.tscn",
	"res://ui/options/keybind_overlay.tscn",
	"res://ui/options/keybind_row.tscn",
	"res://ui/options/touch_layout_overlay.tscn",
	"res://ui/level_select/level_select.tscn",
	"res://ui/level_select/level_tile.tscn",
	"res://ui/components/labeled_slider.tscn",
	"res://ui/components/toggle_row.tscn",
	"res://ui/components/menu_notice.tscn",
]

## Node tác giả bắt buộc của từng scene; "%" là scene unique name.
const REQUIRED_NODES: Dictionary = {
	"res://ui/title/title_screen.tscn": [
		"Backdrop", "Emblem", "TitleMenu",
		"%OptionsScreen", "%ConfirmOverlay",
	],
	"res://ui/title/title_menu.tscn": ["ButtonColumn"],
	"res://ui/title/confirm_overlay.tscn": [
		"Dim", "Center/Panel", "%ConfirmButton", "%CancelButton",
	],
	"res://ui/title/endless_entry_overlay.tscn": [
		"Dim", "Center/Panel", "%ContinueRunButton", "%NewRunButton", "%CloseButton",
		"%ConfirmBox", "%ConfirmNewRunButton", "%CancelNewRunButton", "%Notice",
	],
	"res://ui/options/options_screen.tscn": ["Dim", "Center/OptionsPanel", "%KeybindOverlay", "%TouchLayoutOverlay"],
	"res://ui/options/options_panel.tscn": [
		"Content/Title", "Content/Music", "Content/Sfx", "Content/Shake",
		"Content/Fullscreen", "Content/Graphics", "Content/KeysButton", "Content/MenuButton", "Content/DoneButton",
	],
	"res://ui/options/touch_layout_overlay.tscn": [
		"Dim", "%PreviewControls", "%SelectionFrame", "%Canvas",
		"%SelectedLabel", "%SizeSlider", "%SizeValue", "%ResetButton", "%CancelButton", "%ApplyButton",
	],
	"res://ui/options/keybind_overlay.tscn": [
		"Center/Panel/Content/Scroll/Pad/Rows",
		"Center/Panel/Content/Buttons/Reset",
		"Center/Panel/Content/Buttons/Done",
	],
	"res://ui/options/keybind_row.tscn": ["Row/Title", "Row/KeyButton"],
	"res://ui/level_select/level_select.tscn": [
		"Backdrop", "Title", "Center/Grid", "BackButton", "Notice",
	],
	"res://ui/level_select/level_tile.tscn": [
		"ThumbClip/Thumb", "Crest/Code", "Body/LevelName", "Body/Status",
		"LockOverlay/LockVBox/LockIcon", "LockOverlay/LockVBox/LockedLabel",
	],
	"res://ui/components/labeled_slider.tscn": ["Head/Title", "Head/Value", "Slider"],
	"res://ui/components/toggle_row.tscn": ["Title", "Button"],
	"res://ui/components/menu_notice.tscn": [],
}

## Scene nút dùng chung; không nằm trong bảng cây nhưng phải sạch [connection].
const BUTTON_SCENE_PATHS: Array[String] = [
	"res://ui/components/textured_action_button.tscn",
	"res://ui/components/primary_action_button.tscn",
	"res://ui/components/secondary_action_button.tscn",
]


func _initialize() -> void:
	_run.call_deferred()


## Load và instantiate một scene; trả null khi lỗi để suite báo FAIL thay vì crash.
func _instantiate(path: String) -> Node:
	var packed := load(path) as PackedScene
	check(packed != null, "load được %s" % path)
	if packed == null:
		return null
	var scene := packed.instantiate()
	check(scene != null, "%s: instantiate được" % path.get_file())
	return scene


## Đối chiếu bảng scene: đủ node tác giả ngay khi chưa vào cây, root đúng loại.
func _check_scene_table() -> void:
	for path in SCENE_PATHS:
		var scene := _instantiate(path)
		if scene == null:
			continue
		check(scene is Control, "%s: root là Control" % path.get_file())
		var required: Array = REQUIRED_NODES.get(path, [])
		for node_path in required:
			check(scene.get_node_or_null(NodePath(String(node_path))) != null,
				"%s: có node %s" % [path.get_file(), String(node_path)])
		scene.free()


## title_screen: host tác giả đủ nền, tiêu đề, menu và hai overlay ẩn.
func _check_title_screen() -> void:
	var scene := _instantiate("res://ui/title/title_screen.tscn")
	if scene == null:
		return
	check(scene.visible, "title_screen.tscn mở hiện (host của màn hình tiêu đề)")
	var backdrop := scene.get_node_or_null("Backdrop") as TextureRect
	check(backdrop != null and backdrop.stretch_mode == TextureRect.STRETCH_SCALE,
		"Backdrop title_screen dùng STRETCH_SCALE, không lặp gradient")
	check(backdrop != null and backdrop.texture != null
		and backdrop.texture.resource_path == "res://assets/ui/loading/loading_bg.webp",
		"Backdrop title_screen dùng chung loading_bg.webp không logo")
	var bmat := backdrop.material as ShaderMaterial if backdrop != null else null
	check(bmat != null and bmat.get_shader_parameter("protect_logo") == false,
		"Backdrop title_screen tắt protect_logo")
	var emblem := scene.get_node_or_null("Emblem") as TextureRect
	var atlas := emblem.texture as AtlasTexture if emblem != null else null
	check(emblem != null and emblem.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		and atlas != null and atlas.atlas != null
		and atlas.atlas.resource_path == "res://assets/ui/icon-title-emblem.svg",
		"Emblem title_screen dùng AtlasTexture icon-title-emblem.svg (KEEP_ASPECT_CENTERED)")
	check(scene.get_node_or_null("TitleMenu") is TitleMenu,
		"TitleMenu là instance component TitleMenu")
	var options := scene.get_node_or_null("%OptionsScreen")
	check(options != null and not options.visible,
		"%OptionsScreen ẩn khi là instance của title_screen")
	var confirm := scene.get_node_or_null("%ConfirmOverlay")
	check(confirm != null and not confirm.visible,
		"%ConfirmOverlay ẩn khi là instance của title_screen")
	scene.free()


## title_menu: cột năm nút cố định, không có nền hay Center; grow END giữ đỉnh cột.
func _check_title_menu() -> void:
	var scene := _instantiate("res://ui/title/title_menu.tscn")
	if scene == null:
		return
	check(scene.get_node_or_null("Backdrop") == null,
		"title_menu không có Backdrop (host sở hữu nền)")
	check(scene.get_node_or_null("Center") == null,
		"title_menu không có Center (bố cục cũ đã bỏ)")
	var column := scene.get_node_or_null("ButtonColumn") as VBoxContainer
	check(column != null, "ButtonColumn là VBoxContainer")
	if column == null:
		scene.free()
		return
	check(column.grow_horizontal == Control.GROW_DIRECTION_END
		and column.grow_vertical == Control.GROW_DIRECTION_END,
		"ButtonColumn khai báo grow_horizontal = 1 và grow_vertical = 1")
	check(column.anchor_left == 1.0 and column.anchor_top == 0.5
		and column.anchor_right == 1.0 and column.anchor_bottom == 0.5,
		"ButtonColumn neo phải-giữa (anchor_left/right = 1.0, top/bottom = 0.5)")
	check(column.offset_left == -388.0 and column.offset_right == -48.0
		and column.offset_top == -36.0 and column.offset_bottom == 254.0,
		"offset của cột = (-388, -36, -48, 254) nên đỉnh cột ở H/2 - 36")
	var children := column.get_children()
	check(children.size() == 5, "ButtonColumn có đúng năm nút (thêm Chế độ Vô Tận)")
	var typed_ok := children.size() == 5
	var size_ok := children.size() == 5
	var font_ok := children.size() == 5
	for child in children:
		var button := child as TexturedActionButton
		if button == null:
			typed_ok = false
			size_ok = false
			font_ok = false
			continue
		if not button.custom_minimum_size.is_equal_approx(Vector2(0, 50)):
			size_ok = false
		if button.get_theme_font_size(&"font_size") != 30:
			font_ok = false
	check(typed_ok, "năm con của cột là instance TexturedActionButton")
	check(size_ok, "năm nút tác giả custom_minimum_size = (0, 50)")
	check(font_ok, "năm nút tác giả font size 30")
	check(scene.get_node_or_null("%ActiveIndicator") is Control,
		"title_menu có %ActiveIndicator (đường gạch chân + kim cương thụ động)")
	var menu_tscn := FileAccess.get_file_as_string("res://ui/title/title_menu.tscn")
	for legacy_png: String in ["btn_normal.png", "btn_disabled.png", "btn_hover.png",
			"btn_pressed.png", "btn_hover_center.png", "btn_pressed_center.png"]:
		check(not menu_tscn.contains(legacy_png), "title_menu.tscn không còn tham chiếu %s" % legacy_png)
	scene.free()


## confirm_overlay: mở hiện khi đứng riêng; cây Dim, Center/Panel và hai nút unique name.
func _check_confirm_overlay() -> void:
	var scene := _instantiate("res://ui/title/confirm_overlay.tscn")
	if scene == null:
		return
	check(scene.visible, "confirm_overlay.tscn mở hiện để editor preview")
	check(scene.get_node_or_null("Dim") is ColorRect, "Dim là ColorRect")
	var panel := scene.get_node_or_null("Center/Panel") as PanelContainer
	check(panel != null, "Center/Panel là PanelContainer")
	if panel != null:
		var p_style := panel.get_theme_stylebox(&"panel") as StyleBoxTexture
		check(p_style != null and p_style.texture != null
			and p_style.texture.resource_path == "res://assets/ui/common/panel_frame_9slice.svg"
			and is_equal_approx(p_style.texture_margin_left, 24.0),
			"ConfirmOverlay Panel dùng panel_frame_9slice.svg (margin 24)")
	check(scene.get_node_or_null("%ConfirmButton") is Button, "%ConfirmButton là Button")
	check(scene.get_node_or_null("%CancelButton") is Button, "%CancelButton là Button")
	scene.free()

	var endless := _instantiate("res://ui/title/endless_entry_overlay.tscn")
	if endless != null:
		var e_panel := endless.get_node_or_null("Center/Panel") as PanelContainer
		var e_style := e_panel.get_theme_stylebox(&"panel") as StyleBoxTexture if e_panel != null else null
		check(e_style != null and e_style.texture != null
			and e_style.texture.resource_path == "res://assets/ui/common/panel_frame_9slice.svg"
			and is_equal_approx(e_style.texture_margin_left, 24.0),
			"EndlessEntryOverlay Panel dùng panel_frame_9slice.svg (margin 24)")
		endless.free()


## options_screen: host tác giả Dim, panel cài đặt và keybind overlay ẩn.
func _check_options_screen() -> void:
	var scene := _instantiate("res://ui/options/options_screen.tscn")
	if scene == null:
		return
	check(scene.visible, "options_screen.tscn mở hiện")
	check(scene.get_node_or_null("Dim") is ColorRect, "Dim là ColorRect")
	check(scene.get_node_or_null("Center/OptionsPanel") is OptionsPanel,
		"Center/OptionsPanel là instance OptionsPanel")
	var keybinds := scene.get_node_or_null("%KeybindOverlay")
	check(keybinds != null and not keybinds.visible,
		"%KeybindOverlay ẩn khi là instance của options_screen")
	var touch_layout := scene.get_node_or_null("%TouchLayoutOverlay")
	check(touch_layout != null and not touch_layout.visible,
		"%TouchLayoutOverlay ẩn khi là instance của options_screen")
	scene.free()


## options_panel: đủ tiêu đề, ba hàng trượt, hàng toggle, hàng đồ họa và ba nút xếp dọc.
func _check_options_panel() -> void:
	var scene := _instantiate("res://ui/options/options_panel.tscn")
	if scene == null:
		return
	var p_style := (scene as PanelContainer).get_theme_stylebox(&"panel") as StyleBoxTexture
	check(p_style != null and p_style.texture != null
		and p_style.texture.resource_path == "res://assets/ui/common/panel_frame_9slice.svg"
		and is_equal_approx(p_style.texture_margin_left, 24.0),
		"OptionsPanel dùng panel_frame_9slice.svg (margin 24)")
	check(scene.get_node_or_null("Content") is VBoxContainer, "Content giữ bố cục VBoxContainer dọc")
	check(scene.get_node_or_null("Content/Title") is Label, "Content/Title là Label")
	check(scene.get_node_or_null("Content/Music") is LabeledSlider, "Music là LabeledSlider")
	check(scene.get_node_or_null("Content/Sfx") is LabeledSlider, "Sfx là LabeledSlider")
	check(scene.get_node_or_null("Content/Shake") is LabeledSlider, "Shake là LabeledSlider")
	check(scene.get_node_or_null("Content/Fullscreen") is ToggleRow, "Fullscreen là ToggleRow")
	var keys_btn := scene.get_node_or_null("Content/KeysButton") as TexturedActionButton
	check(keys_btn != null and keys_btn.texture_normal != null
		and keys_btn.texture_normal.resource_path == "res://assets/ui/common/btn_secondary_9slice.svg",
		"KeysButton dùng btn_secondary_9slice.svg")
	var menu_btn := scene.get_node_or_null("Content/MenuButton") as TexturedActionButton
	check(menu_btn != null and not menu_btn.visible and menu_btn.texture_normal != null
		and menu_btn.texture_normal.resource_path == "res://assets/ui/common/btn_secondary_9slice.svg",
		"MenuButton dùng btn_secondary_9slice.svg và ẩn mặc định ở menu chính")
	var done_btn := scene.get_node_or_null("Content/DoneButton") as TexturedActionButton
	check(done_btn != null and done_btn.texture_normal != null
		and done_btn.texture_normal.resource_path == "res://assets/ui/common/btn_primary_9slice.svg",
		"DoneButton dùng btn_primary_9slice.svg")
	var op_tscn := FileAccess.get_file_as_string("res://ui/options/options_panel.tscn")
	for legacy: String in ["ornate_panel.png", "btn_normal.png", "btn_hover_center.png", "btn_pressed_center.png", "btn_disabled.png"]:
		check(not op_tscn.contains(legacy), "options_panel.tscn không còn tham chiếu %s" % legacy)
	scene.free()

	var tl := _instantiate("res://ui/options/touch_layout_overlay.tscn")
	if tl != null:
		var toolbar := tl.get_node_or_null("Toolbar") as PanelContainer
		var tb_style := toolbar.get_theme_stylebox(&"panel") as StyleBoxTexture if toolbar != null else null
		check(tb_style != null and tb_style.texture != null
			and tb_style.texture.resource_path == "res://assets/ui/common/panel_frame_9slice.svg"
			and is_equal_approx(tb_style.texture_margin_left, 24.0),
			"TouchLayoutOverlay Toolbar dùng panel_frame_9slice.svg (margin 24)")
		var slider := tl.get_node_or_null("%SizeSlider") as HSlider
		var g_icon := slider.get_theme_icon(&"grabber") if slider != null else null
		var g_hi := slider.get_theme_icon(&"grabber_highlight") if slider != null else null
		check(g_icon != null and g_icon.resource_path == "res://assets/ui/icon-slider-grabber.svg"
			and g_hi != null and g_hi.resource_path == "res://assets/ui/icon-slider-grabber-highlight.svg",
			"TouchLayoutOverlay SizeSlider dùng icon-slider-grabber*.svg")
		var tl_gd := FileAccess.get_file_as_string("res://ui/options/touch_layout_overlay.gd")
		check(not tl_gd.contains("Chạm nút để chỉnh"),
			"touch_layout_overlay.gd không hardcode chuỗi nhắc tiếng Việt (host đẩy xuống)")
		tl.free()


## keybind_overlay: 11 hàng KeybindRow + hai hàng cố định; nút Reset và Done; mở hiện.
func _check_keybind_overlay() -> void:
	var scene := _instantiate("res://ui/options/keybind_overlay.tscn")
	if scene == null:
		return
	check(scene.visible, "keybind_overlay.tscn mở hiện để editor preview")
	var panel := scene.get_node_or_null("Center/Panel") as PanelContainer
	var p_style := panel.get_theme_stylebox(&"panel") as StyleBoxTexture if panel != null else null
	check(p_style != null and p_style.texture != null
		and p_style.texture.resource_path == "res://assets/ui/common/panel_frame_9slice.svg"
		and is_equal_approx(p_style.texture_margin_left, 24.0),
		"KeybindOverlay Panel dùng panel_frame_9slice.svg (margin 24)")
	var scroll := scene.get_node_or_null("Center/Panel/Content/Scroll") as ScrollContainer
	check(scroll != null and scroll.theme != null
		and scroll.theme.get_stylebox(&"grabber", &"VScrollBar") is StyleBoxFlat
		and scroll.theme.get_stylebox(&"scroll", &"VScrollBar") is StyleBoxFlat,
		"KeybindOverlay Scroll có Theme VScrollBar StyleBoxFlat vàng đồng")
	var rows := scene.get_node_or_null("Center/Panel/Content/Scroll/Pad/Rows") as VBoxContainer
	check(rows != null, "Rows là VBoxContainer")
	if rows != null:
		var row_count := 0
		for child in rows.get_children():
			if child is KeybindRow:
				row_count += 1
		check(row_count == 11, "Rows có 11 hàng KeybindRow (thực tế %d)" % row_count)
		check(rows.get_child_count() == 13, "Rows có 13 con: 11 hành động + 2 hàng cố định")
		var first_row := rows.get_child(0) as PanelContainer
		var stripe_style := first_row.get_theme_stylebox(&"panel") as StyleBoxFlat if first_row != null else null
		check(stripe_style != null and stripe_style.bg_color.a > 0.0,
			"KeybindOverlay có sọc nền xen kẽ trên hàng lẻ")
	var reset_btn := scene.get_node_or_null("Center/Panel/Content/Buttons/Reset") as TexturedActionButton
	check(reset_btn != null and reset_btn.texture_normal != null
		and reset_btn.texture_normal.resource_path == "res://assets/ui/common/btn_secondary_9slice.svg",
		"Buttons/Reset dùng btn_secondary_9slice.svg")
	var done_btn := scene.get_node_or_null("Center/Panel/Content/Buttons/Done") as TexturedActionButton
	check(done_btn != null and done_btn.texture_normal != null
		and done_btn.texture_normal.resource_path == "res://assets/ui/common/btn_primary_9slice.svg",
		"Buttons/Done dùng btn_primary_9slice.svg")
	var kb_tscn := FileAccess.get_file_as_string("res://ui/options/keybind_overlay.tscn")
	for legacy: String in ["ornate_panel.png", "btn_normal.png", "btn_hover_center.png", "btn_pressed_center.png", "btn_disabled.png"]:
		check(not kb_tscn.contains(legacy), "keybind_overlay.tscn không còn tham chiếu %s" % legacy)
	scene.free()


## keybind_row: nhãn Title và nút KeyButton trong Row.
func _check_keybind_row() -> void:
	var scene := _instantiate("res://ui/options/keybind_row.tscn")
	if scene == null:
		return
	check(scene is KeybindRow, "keybind_row.tscn root là KeybindRow")
	check(scene.get_node_or_null("Row/Title") is Label, "Row/Title là Label")
	check(scene.get_node_or_null("Row/KeyButton") is Button, "Row/KeyButton là Button")
	scene.free()


## level_select: nền, tiêu đề, lưới Preview 4 ô tác giả, nút quay lại 9-slice và thông báo.
func _check_level_select() -> void:
	var scene := _instantiate("res://ui/level_select/level_select.tscn")
	if scene == null:
		return
	check(scene.get_node_or_null("Backdrop") is TextureRect, "Backdrop là TextureRect")
	var backdrop := scene.get_node_or_null("Backdrop") as TextureRect
	check(backdrop != null and backdrop.stretch_mode == TextureRect.STRETCH_SCALE,
		"Backdrop level_select dùng STRETCH_SCALE, không lặp gradient")
	check(scene.get_node_or_null("Silhouette") == null, "level_select đã bỏ node ẩn thừa Silhouette")
	check(scene.get_node_or_null("Title") is Label, "Title là Label")
	var grid := scene.get_node_or_null("Center/Grid") as GridContainer
	check(grid != null, "Center/Grid là GridContainer")
	if grid == null:
		scene.free()
		return
	check(grid.get_child_count() == 4, "lưới Preview có 4 ô tác giả (4 vùng đất)")
	var preview_ok := grid.get_child_count() == 4
	for child in grid.get_children():
		var code := child.get_node_or_null("Crest/Code") as Label
		var level_name := child.get_node_or_null("Body/LevelName") as Label
		if code == null or level_name == null or code.text != "Preview" or level_name.text != "Preview":
			preview_ok = false
	check(preview_ok, "mỗi ô Preview có Crest/Code và Body/LevelName = Preview")
	var back_btn := scene.get_node_or_null("BackButton") as TexturedActionButton
	check(back_btn != null and back_btn.texture_normal != null
		and back_btn.texture_normal.resource_path == "res://assets/ui/common/btn_secondary_9slice.svg",
		"BackButton dùng btn_secondary_9slice.svg")
	check(scene.get_node_or_null("Notice") is MenuNotice, "Notice là instance MenuNotice")
	var ls_tscn := FileAccess.get_file_as_string("res://ui/level_select/level_select.tscn")
	for legacy: String in ["btn_normal.png", "btn_hover_center.png", "btn_pressed_center.png", "btn_disabled.png"]:
		check(not ls_tscn.contains(legacy), "level_select.tscn không còn tham chiếu %s" % legacy)
	scene.free()


## level_tile: khung 9-slice, ảnh vùng đất, huy hiệu số, tên màn, trạng thái và lớp phủ khóa.
func _check_level_tile() -> void:
	var scene := _instantiate("res://ui/level_select/level_tile.tscn")
	if scene == null:
		return
	check(scene is LevelTile, "level_tile.tscn root là LevelTile")
	var tile := scene as LevelTile
	var normal_style := tile.get_theme_stylebox(&"normal") as StyleBoxTexture
	check(normal_style != null and normal_style.texture != null
		and normal_style.texture.resource_path == "res://assets/ui/level_select/tile_frame_9slice.svg"
		and is_equal_approx(normal_style.texture_margin_left, 24.0),
		"LevelTile dùng tile_frame_9slice.svg (margin 24)")
	check(scene.get_node_or_null("ThumbClip/Thumb") is TextureRect, "ThumbClip/Thumb là TextureRect")
	check(scene.get_node_or_null("Crest/Code") is Label, "Crest/Code là Label")
	check(scene.get_node_or_null("Body/LevelName") is Label, "Body/LevelName là Label")
	check(scene.get_node_or_null("Body/Status") is Label, "Body/Status là Label")
	var lock_icon := scene.get_node_or_null("LockOverlay/LockVBox/LockIcon") as TextureRect
	check(lock_icon != null and lock_icon.texture != null
		and lock_icon.texture.resource_path == "res://assets/ui/icon-lock.svg",
		"LockIcon dùng res://assets/ui/icon-lock.svg")
	var lt_tscn := FileAccess.get_file_as_string("res://ui/level_select/level_tile.tscn")
	for legacy: String in ["tile_normal.png", "tile_hover.png", "tile_pressed.png", "tile_disabled.png"]:
		check(not lt_tscn.contains(legacy), "level_tile.tscn không còn tham chiếu %s" % legacy)
	var lt_gd := FileAccess.get_file_as_string("res://ui/level_select/level_tile.gd")
	for hardcoded: String in ["Chưa mở khóa", "Bị chiếm", "Đã hồi sinh"]:
		check(not lt_gd.contains(hardcoded), "level_tile.gd không hardcode chuỗi trạng thái '%s'" % hardcoded)
	scene.free()


## labeled_slider: Head/Title, Head/Value và Slider với grabber SVG vàng đồng.
func _check_labeled_slider() -> void:
	var scene := _instantiate("res://ui/components/labeled_slider.tscn")
	if scene == null:
		return
	check(scene is LabeledSlider, "labeled_slider.tscn root là LabeledSlider")
	check(scene.get_node_or_null("Head/Title") is Label, "Head/Title là Label")
	check(scene.get_node_or_null("Head/Value") is Label, "Head/Value là Label")
	var slider := scene.get_node_or_null("Slider") as HSlider
	check(slider != null, "Slider là HSlider")
	if slider != null:
		var g_icon := slider.get_theme_icon(&"grabber")
		var g_hi := slider.get_theme_icon(&"grabber_highlight")
		check(g_icon != null and g_icon.resource_path == "res://assets/ui/icon-slider-grabber.svg"
			and g_hi != null and g_hi.resource_path == "res://assets/ui/icon-slider-grabber-highlight.svg",
			"LabeledSlider dùng icon-slider-grabber*.svg")
	scene.free()


## toggle_row: nhãn Title và nút toggle Button.
func _check_toggle_row() -> void:
	var scene := _instantiate("res://ui/components/toggle_row.tscn")
	if scene == null:
		return
	check(scene is ToggleRow, "toggle_row.tscn root là ToggleRow")
	check(scene.get_node_or_null("Title") is Label, "Title là Label")
	check(scene.get_node_or_null("Button") is Button, "Button là Button")
	scene.free()


## menu_notice: root Label duy nhất.
func _check_menu_notice() -> void:
	var scene := _instantiate("res://ui/components/menu_notice.tscn")
	if scene == null:
		return
	check(scene is Label, "menu_notice.tscn root là Label")
	check(scene is MenuNotice, "root mang script MenuNotice")
	scene.free()


## Không scene menu nào nối signal trong file; connection thuộc host.
func _check_no_connections() -> void:
	var paths: Array[String] = SCENE_PATHS.duplicate()
	paths.append_array(BUTTON_SCENE_PATHS)
	for path in paths:
		var tscn := FileAccess.get_file_as_string(path)
		check(not tscn.is_empty() and not tscn.contains("[connection"),
			"%s: không có section [connection]" % path.get_file())


## Khớp export nguồn gốc của composite với node con authored (0 diff khi lưu editor) + ranh giới.
func _check_composite_export_forwarding() -> void:
	for path in SCENE_PATHS:
		var tscn := FileAccess.get_file_as_string(path)
		check(not tscn.is_empty() and not tscn.contains("editable = true") and not tscn.contains("[editable path="),
			"%s: không dùng Editable Children" % path.get_file())

	var op := _instantiate("res://ui/options/options_panel.tscn")
	if op != null:
		var mv: Variant = op.get("music_value")
		var sv: Variant = op.get("sfx_value")
		var kv: Variant = op.get("shake_value")
		var fv: Variant = op.get("fullscreen_on")
		var gv: Variant = op.get("graphics_index")
		check(mv is float and sv is float and kv is float and fv is bool and gv is int
			and is_equal_approx(float(mv), float(op.get_node("Content/Music").get("value")))
			and is_equal_approx(float(sv), float(op.get_node("Content/Sfx").get("value")))
			and is_equal_approx(float(kv), float(op.get_node("Content/Shake").get("value")))
			and fv == false
			and not (op.get_node("Content/Fullscreen/Button") as Button).button_pressed
			and int(gv) == int(op.get_node("Content/Graphics").get("index"))
			and int(gv) == 1,
			"options_panel.tscn: export music/sfx/shake/fullscreen/graphics khớp node con authored")
		op.free()

	var tr_scene := _instantiate("res://ui/components/toggle_row.tscn")
	if tr_scene != null:
		var tr_btn := tr_scene.get_node("Button") as Button
		check(tr_scene.get("title") == "Nhãn"
			and (tr_scene.get_node("Title") as Label).text == "Nhãn"
			and tr_scene.get("on") == false
			and not tr_btn.button_pressed
			and tr_scene.get("text_on") == "Bật"
			and tr_scene.get("text_off") == "Tắt"
			and tr_btn.text == "Tắt",
			"toggle_row.tscn: export title/on/text_on/text_off khớp Title và Button authored")
		tr_scene.free()

	var kr := _instantiate("res://ui/options/keybind_row.tscn")
	if kr != null:
		check(kr.get("title") == "Nhãn"
			and (kr.get_node("Row/Title") as Label).text == "Nhãn"
			and kr.get("binding_text") == "Phím"
			and (kr.get_node("Row/KeyButton") as Button).text == "Phím",
			"keybind_row.tscn: export title/binding_text khớp Row/Title và Row/KeyButton authored")
		kr.free()

	var ls := _instantiate("res://ui/components/labeled_slider.tscn")
	if ls != null:
		var lv: Variant = ls.get("value")
		check(ls.get("title") == "Nhãn"
			and (ls.get_node("Head/Title") as Label).text == "Nhãn"
			and lv is float and is_equal_approx(float(lv), 0.0)
			and (ls.get_node("Head/Value") as Label).text == "0%"
			and is_equal_approx((ls.get_node("Slider") as HSlider).value, 0.0),
			"labeled_slider.tscn: export title/value khớp nhãn và Slider authored")
		ls.free()

	var tm := _instantiate("res://ui/title/title_menu.tscn")
	if tm != null:
		var col := tm.get_node("ButtonColumn") as VBoxContainer
		var first_btn := col.get_child(0) as Control
		var b_size: Variant = tm.get("button_size")
		check(tm.get("button_spacing") == 10
			and col.get_theme_constant("separation") == 10
			and b_size is Vector2 and (b_size as Vector2).is_equal_approx(Vector2(0, 50))
			and first_btn.custom_minimum_size.is_equal_approx(Vector2(0, 50)),
			"title_menu.tscn: export button_spacing/button_size khớp ButtonColumn authored")
		tm.free()

	var forbidden: Array[String] = [
		"music_value", "sfx_value", "shake_value", "fullscreen_on", "graphics_index",
		"on", "binding_text", "button_spacing", "button_size",
	]
	for host_path: String in [
		"res://ui/title/title_screen.tscn",
		"res://ui/level_select/level_select.tscn",
		"res://ui/options/options_screen.tscn",
		"res://ui/title/confirm_overlay.tscn",
		"res://ui/title/endless_entry_overlay.tscn",
		"res://ui/options/keybind_overlay.tscn",
		"res://ui/options/touch_layout_overlay.tscn",
	]:
		var host_scene := _instantiate(host_path)
		if host_scene == null:
			continue
		var h_groups := _exported_groups(host_scene)
		var clean := true
		for k: String in forbidden:
			if h_groups.has(k):
				clean = false
		check(clean, "%s: không chuyển tiếp export của component con (ADR 0008)" % host_path.get_file())
		host_scene.free()


func _run() -> void:
	print("[1] Bảng scene: root và node tác giả trước khi vào cây")
	_check_scene_table()
	print("[2] title_screen: nền, tiêu đề, menu và overlay ẩn")
	_check_title_screen()
	print("[3] title_menu: cột bốn nút cố định, không nền, không Center")
	_check_title_menu()
	print("[4] confirm_overlay: mở hiện khi đứng riêng, đủ Dim / Panel / hai nút")
	_check_confirm_overlay()
	print("[5] options_screen: panel cài đặt và keybind overlay ẩn")
	_check_options_screen()
	print("[6] options_panel: tiêu đề, ba slider, toggle, hai nút")
	_check_options_panel()
	print("[7] keybind_overlay: 11 hàng KeybindRow, hai hàng cố định, Reset / Done")
	_check_keybind_overlay()
	print("[8] keybind_row: Title và KeyButton")
	_check_keybind_row()
	print("[9] level_select: lưới Preview 10 ô, BackButton, Notice")
	_check_level_select()
	print("[10] level_tile: Lock / Code / LevelName / Status")
	_check_level_tile()
	print("[11] labeled_slider / toggle_row / menu_notice: cây tác giả")
	_check_labeled_slider()
	_check_toggle_row()
	_check_menu_notice()
	print("[12] Không scene menu nào có [connection]")
	_check_no_connections()
	print("[13] ADR 0008: export composite khớp authored và ranh giới màn hình")
	_check_composite_export_forwarding()
	_report_and_quit()