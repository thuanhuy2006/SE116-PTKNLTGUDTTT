extends SceneTree

## Trình chạy CLI dựng scene Hang Động tổng hợp (`levels/mountain/mountain_caves.tscn`):
## Lệnh chạy: godot --path . -s tools/build_mountain_caves.gd --quit

func _initialize() -> void:
	call_deferred("_run_build")


func _run_build() -> void:
	print("=== BẮT ĐẦU DỰNG SCENE HANG ĐỘNG: MOUNTAIN CAVES ===")
	var builder_script: GDScript = ResourceLoader.load("res://tools/mountain_caves_builder.gd") as GDScript
	if builder_script == null:
		push_error("Không load được res://tools/mountain_caves_builder.gd")
		quit(1)
		return
	var builder = builder_script.new()
	var err: int = builder.build()
	if err != OK:
		push_error("Dựng Mountain Caves thất bại, mã lỗi: %d" % err)
		quit(1)
		return
	print("=== HOÀN TẤT DỰNG SCENE HANG ĐỘNG ===")
	quit(0)
