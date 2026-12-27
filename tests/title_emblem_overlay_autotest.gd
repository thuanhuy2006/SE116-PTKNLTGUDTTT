extends "res://tests/ui_autotest_base.gd"

## Kiểm tra lớp phủ biểu trưng vector trên màn hình tiêu đề qua nhiều tỉ lệ khung hình.
## Đặc tả: TitleScreen dùng chung nền hoàng hôn không logo `loading_bg.webp` (2000x1115,
## STRETCH_SCALE, `protect_logo = false`) và đặt biểu trưng vector `icon-title-emblem.svg`
## cắt qua AtlasTexture `(245, 55, 2355, 1335)` với `STRETCH_KEEP_ASPECT_CENTERED`, không méo hình,
## không cắt khỏi khung và không chồng lấn cột nút `TitleMenu/ButtonColumn`.
## Chạy: godotw --headless --fixed-fps 60 --path . --script res://tests/title_emblem_overlay_autotest.gd

const EXPECTED_BG := "res://assets/ui/loading/loading_bg.webp"
const EXPECTED_REGION := Rect2(245.0, 55.0, 2355.0, 1335.0)
const VIEWPORTS: Array[Vector2i] = [
	Vector2i(1152, 648),
	Vector2i(1920, 1080),
	Vector2i(1280, 800),
	Vector2i(2560, 1080),
	Vector2i(1152, 864),
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = Vector2i(1152, 648)

	var packed := load("res://ui/title/title_screen.tscn") as PackedScene
	check(packed != null, "load được ui/title/title_screen.tscn")
	if packed == null:
		_report_and_quit()
		return

	var screen := packed.instantiate() as Control
	check(screen != null, "instantiate được TitleScreen")
	if screen == null:
		_report_and_quit()
		return

	print("[1] Cấu trúc nền dùng chung, biểu trưng vector và dọn node ẩn thừa")
	check(screen.get_node_or_null("Silhouette") == null, "đã bỏ node ẩn thừa Silhouette")
	check(screen.get_node_or_null("Title") == null, "đã bỏ node ẩn thừa Title")
	check(screen.get_node_or_null("Subtitle") == null, "đã bỏ node ẩn thừa Subtitle")

	var backdrop := screen.get_node_or_null("Backdrop") as TextureRect
	check(backdrop != null and backdrop.stretch_mode == TextureRect.STRETCH_SCALE
		and backdrop.texture != null and backdrop.texture.resource_path == EXPECTED_BG,
		"Backdrop dùng loading_bg.webp (STRETCH_SCALE)")
	var bmat := backdrop.material as ShaderMaterial if backdrop != null else null
	check(bmat != null and bmat.get_shader_parameter("protect_logo") == false,
		"ShaderMaterial của Backdrop tắt protect_logo")

	var emblem := screen.get_node_or_null("Emblem") as TextureRect
	check(emblem != null, "TitleScreen có node Emblem (TextureRect)")
	if emblem == null:
		screen.free()
		_report_and_quit()
		return

	check(emblem.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Emblem bỏ qua chuột (MOUSE_FILTER_IGNORE)")
	check(emblem.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
		"Emblem dùng STRETCH_KEEP_ASPECT_CENTERED không méo tỉ lệ")
	var atlas := emblem.texture as AtlasTexture
	check(atlas != null and atlas.atlas != null
		and atlas.atlas.resource_path == "res://assets/ui/icon-title-emblem.svg",
		"Emblem dùng AtlasTexture từ assets/ui/icon-title-emblem.svg")
	check(atlas != null and atlas.region.is_equal_approx(EXPECTED_REGION),
		"AtlasTexture cắt đúng vùng biểu trưng (245, 55, 2355, 1335)")

	root.add_child(screen)
	await frames(2)

	var col := screen.get_node_or_null("TitleMenu/ButtonColumn") as Control
	check(col != null, "tra được TitleMenu/ButtonColumn")

	print("[2] Hiển thị gọn trong khung và không chồng cột nút ở nhiều tỉ lệ")
	for vp in VIEWPORTS:
		root.size = vp
		await frames(2)
		var vp_rect := Rect2(Vector2.ZERO, Vector2(vp))
		var em_rect := emblem.get_global_rect()
		check(em_rect.size.x > 0.0 and em_rect.size.y > 0.0,
			"%dx%d: Emblem có kích thước dương (%s)" % [vp.x, vp.y, em_rect.size])
		check(vp_rect.encloses(em_rect),
			"%dx%d: Emblem nằm gọn trong khung hình (%s)" % [vp.x, vp.y, em_rect])
		if col != null:
			var col_rect := col.get_global_rect()
			check(not em_rect.intersects(col_rect),
				"%dx%d: Emblem không chồng lấn cột nút (%s vs %s)" % [vp.x, vp.y, em_rect, col_rect])

	print("[3] Ẩn/hiện cùng TouchLayoutOverlay")
	screen.call("_on_touch_layout_visibility_changed", true)
	check(not emblem.visible, "mở tùy chỉnh nút cảm ứng -> ẩn Emblem")
	screen.call("_on_touch_layout_visibility_changed", false)
	check(emblem.visible, "đóng tùy chỉnh nút cảm ứng -> hiện lại Emblem")

	screen.free()
	_report_and_quit()
