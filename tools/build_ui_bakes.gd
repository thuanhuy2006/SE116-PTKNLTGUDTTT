extends SceneTree

## Vẽ sẵn phần hình tĩnh của UI thành ảnh (assets/ui/baked/) – trong game mỗi ảnh 1 lần vẽ thay cho hàng trăm / nghìn lệnh draw_*:
##   book_page_left / right.webp  ← InventoryUI.make_live_page (xấp giấy + giấy sần + thớ giấy + mép trang)
##   skills/<vũ khí>_<basic|e|ult>.webp ← SkillIcons.draw (biểu tượng cây kỹ năng) – nút Đánh thường / E / R cảm ứng
## Chạy (CÓ renderer, không --headless), rồi mở editor / `--import` để nhập lại:
##   godot --path . --script res://tools/build_ui_bakes.gd [-- skills]

const OUT := "res://assets/ui/baked/"
const ICONS := preload("res://ui/inventory/skill_icons.gd")
const SKILL_PX := 160.0
## Chừa mép: nét vẽ của SkillIcons lấn ra ngoài ô một chút
const SKILL_INSET := 12.0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "skills"))
	for w: StringName in ICONS.WEAPON_GLOW:
		for id: String in ["basic", "e", "ult"]:
			var c := Control.new()
			var box := Rect2(Vector2.ZERO, Vector2(SKILL_PX, SKILL_PX))
			c.draw.connect(func() -> void: ICONS.draw(c, box.grow(-SKILL_INSET), w, id))
			await _bake(c, box.size, Vector2.ZERO, 1.0, "skills/%s_%s" % [String(w).to_lower(), id])
	quit()


func _bake(node: Control, area: Vector2, from: Vector2, k: float, file: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i((area * k).ceil())
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, -from * k)
	root.add_child(vp)
	vp.add_child(node)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	# nền trong suốt: màu đọc về đã nhân sẵn độ trong → chia lại, không thì mép bị viền tối
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			if p.a > 0.0 and p.a < 1.0:
				img.set_pixel(x, y, Color(minf(p.r / p.a, 1.0), minf(p.g / p.a, 1.0), minf(p.b / p.a, 1.0), p.a))
	img.fix_alpha_edges()
	var path := OUT + file + ".webp"
	img.save_webp(path, true, 0.92)
	print("%s %s · %.0f KB" % [path, img.get_size(), FileAccess.get_file_as_bytes(path).size() / 1024.0])
	vp.queue_free()
