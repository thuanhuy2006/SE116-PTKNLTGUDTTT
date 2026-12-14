extends SceneTree
## Đo vẽ trước shader khi vào màn (ShaderWarmup – B1 trong PROCESS.md): thời gian vẽ trước, rồi các khung > 25 ms
## trong `frames` khung đầu sau khi màn hiện. Cần cửa sổ (không --headless – headless không biên dịch shader).
## Muốn đo như bản web (bộ đệm shader trống) thì xóa / đổi tên thư mục
## `%APPDATA%/Godot/app_userdata/Foxy_Echo of the wild/shader_cache` trước khi chạy (nhớ trả lại sau).
##
## godot --path . --windowed --resolution 1280x720 --script res://tools/perf/warmup_probe.gd -- <màn .tscn> [tùy chọn]
## Tùy chọn: frames=N (mặc định 150) · noomni (bỏ khung có đèn điểm) · noscripts (bỏ hằng số script) ·
##   scriptinst (vẽ cả bản instancing cho hằng số script) · profile (lô 1 mục, in 60 vật liệu tốn nhất)
## Lưu ý: màn chạy thật (Foxy nhặt đồ, đổi vũ khí…) → sao lưu user://save.cfg trước.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("Thiếu đường dẫn màn")
		quit(1)
		return
	var path: String = args[0]
	var frames := 150
	set_meta("warmup_test", true)
	for a: String in args.slice(1):
		if a == "noomni":
			ShaderWarmup.opt_omni = false
		elif a == "noscripts":
			ShaderWarmup.opt_scripts = false
		elif a == "scriptinst":
			ShaderWarmup.opt_script_instanced = true
		elif a == "profile":
			ShaderWarmup.opt_profile = true
		elif a.begins_with("frames="):
			frames = int(a.get_slice("=", 1))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await process_frame
	var t0 := Time.get_ticks_usec()
	var inst := (load(path) as PackedScene).instantiate()
	var t1 := Time.get_ticks_usec()
	root.add_child(inst)
	current_scene = inst
	var t2 := Time.get_ticks_usec()
	await process_frame
	var w0 := Time.get_ticks_usec()
	while ShaderWarmup.is_running():
		await process_frame
	var w1 := Time.get_ticks_usec()
	var last := w1
	var big: Array[String] = []
	var total_big := 0.0
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1000.0
		last = now
		if dt > 25.0:
			big.append("%d:%.0f" % [i, dt])
			total_big += dt
	var stats := ShaderWarmup.last_stats.duplicate()
	stats.erase("profile")
	print("WARM %s | nạp %.0f ms | _ready %.0f ms | vẽ trước %.0f ms %s | sau khi hiện: khung > 25 ms tổng %.0f ms: %s" % [
		path.get_file(), (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (w1 - w0) / 1000.0, str(stats), total_big, " ".join(big)])
	if ShaderWarmup.last_stats.has("profile"):
		var pr: Array = ShaderWarmup.last_stats["profile"]
		pr.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var sum := 0.0
		for e: Array in pr:
			sum += e[0]
		print("PROFILE tổng %.0f ms, %d mục" % [sum, pr.size()])
		for e: Array in pr.slice(0, 60):
			print("  %7.0f  %s" % [e[0], e[1]])
	quit()
