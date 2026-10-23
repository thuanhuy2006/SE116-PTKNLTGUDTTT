@tool
extends EditorScript

## Dựng màn thử đèn đảo nghịch ra levels/test/lantern_test.tscn (bố cục trong tools/lantern_test_builder.gd).
## Cách chạy: mở file này trong Script Editor → File → Run (Ctrl+Shift+X). Ghi đè file cũ.


func _run() -> void:
	var err := LanternTestBuilder.new().build()
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.open_scene_from_path(LanternTestBuilder.OUTPUT)
	else:
		push_error("Dựng màn thử đèn lỗi: %s" % error_string(err))
