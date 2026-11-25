extends SceneTree

## Trình chạy CLI cho DesertV3Builder:
## Lệnh chạy: godot --path . -s tools/build_desert_v3.gd --quit
## LƯU Ý: Chạy kèm renderer (KHÔNG dùng --headless) để MultiMeshInstance3D tuần tự hóa buffer đầy đủ vào file .scn.

func _initialize() -> void:
	call_deferred("_run_build")


func _run_build() -> void:
	print("=== BẮT ĐẦU DỰNG MAP DESERT REGION V3 ===")
	var builder_script: GDScript = ResourceLoader.load("res://tools/desert_v3_builder.gd") as GDScript
	if builder_script == null:
		push_error("Không load được res://tools/desert_v3_builder.gd")
		quit(1)
		return
	var builder = builder_script.new()
	var err: int = builder.build()
	if err != OK:
		push_error("Dựng Desert V3 thất bại, mã lỗi: %d" % err)
		quit(1)
		return
	print("=== HOÀN TẤT DỰNG MAP DESERT REGION V3 ===")
	quit(0)
