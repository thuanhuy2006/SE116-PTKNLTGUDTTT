extends SceneTree

## Trình chạy CLI dựng Map 4 (MountainRegion):
## Lệnh chạy: godot --path . -s tools/build_mountain.gd --quit

func _initialize() -> void:
	call_deferred("_run_build")


func _run_build() -> void:
	print("=== BẮT ĐẦU DỰNG MAP 4: MOUNTAIN REGION ===")
	var builder_script: GDScript = ResourceLoader.load("res://tools/mountain_builder.gd") as GDScript
	if builder_script == null:
		push_error("Không load được res://tools/mountain_builder.gd")
		quit(1)
		return
	var builder = builder_script.new()
	var err: int = builder.build()
	if err != OK:
		push_error("Dựng Mountain Region thất bại, mã lỗi: %d" % err)
		quit(1)
		return
	print("=== HOÀN TẤT DỰNG MAP 4: MOUNTAIN REGION ===")
	quit(0)
