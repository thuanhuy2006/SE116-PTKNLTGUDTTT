extends SceneTree

## Đo phía render ở điểm xuất phát từng map: thời gian khung, khung khựng lâu nhất lúc vào màn (shader biên dịch
## lần đầu…), draw call, số vật, số tam giác, bộ nhớ GPU / texture. Cần cửa sổ (KHÔNG chạy --headless).
## Chạy (xem PROCESS.md – "Công cụ đo"):
##   godot --path . --windowed --resolution 1280x720 --script res://tools/perf/render_probe.gd -- [lọc] [q=0|1|2]
##   lọc: chỉ đo map có đường dẫn chứa chuỗi này (vd "swamp"); q: mức đồ họa Thấp / Vừa / Cao (không lưu vào save).
## Project để toàn màn hình nên --resolution thường không có tác dụng: cỡ cửa sổ thật in ở dòng đầu – so sánh số đo
## chỉ khi cùng máy, cùng cỡ cửa sổ, cùng mức đồ họa.

const LEVELS := [
	"res://levels/forest/forest.tscn",
	"res://levels/desert/desert.tscn",
	"res://levels/swamp/swamp.tscn",
	"res://levels/mountain/mountain_region.tscn",
	"res://levels/mountain/mountain_caves.tscn",
	"res://levels/forest/forest_boss.tscn",
	"res://levels/mountain/mountain_boss.tscn",
	"res://levels/desert/pyramid_boss_room.tscn",
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := ""
	var quality := -1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("q="):
			quality = int(a.substr(2))
		else:
			only = a
	var settings := root.get_node_or_null("SettingsManager")
	if settings and quality >= 0:
		# đặt thẳng biến, không qua set_graphics_quality để khỏi ghi vào save của người chơi
		settings.set("graphics_quality", clampi(quality, 0, 2))
		settings.call("_apply_graphics_global")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("renderer: ", RenderingServer.get_current_rendering_method(), " | ", RenderingServer.get_video_adapter_name(),
		" | window ", DisplayServer.window_get_size(),
		" | mức đồ họa ", settings.call("graphics_quality_name") if settings else "?")
	for path: String in LEVELS:
		if only != "" and not path.contains(only):
			continue
		var inst := (load(path) as PackedScene).instantiate()
		root.add_child(inst)
		# chờ ổn định – ghi lại khung chậm nhất trong lúc này
		var warm_max := 0.0
		var last := Time.get_ticks_usec()
		for i in 90:
			await process_frame
			var now := Time.get_ticks_usec()
			warm_max = maxf(warm_max, (now - last) / 1000.0)
			last = now
		var n := 120
		var sum := 0.0
		var mx := 0.0
		var dc := 0.0
		var obj := 0.0
		var prim := 0.0
		last = Time.get_ticks_usec()
		for i in n:
			await process_frame
			var now := Time.get_ticks_usec()
			var dt := (now - last) / 1000.0
			last = now
			sum += dt
			mx = maxf(mx, dt)
			dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			obj += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
			prim += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		print("%s\n  khung TB %.2f ms (max %.2f) | khựng lúc vào %.1f ms | draw call %d | vật %d | tam giác %.0fk | VRAM %.0f MB | texture %.0f MB" % [
			path, sum / n, mx, warm_max, dc / n, obj / n, prim / n / 1000.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
		inst.queue_free()
		await process_frame
		await process_frame
	quit()
