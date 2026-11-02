@tool
extends EditorScript

## Dựng màn Rừng rậm (1-1) ra levels/forest/jungle.tscn – bố cục trong tools/jungle_builder.gd.
## Cách chạy: mở file này trong Script Editor → File → Run (Ctrl+Shift+X).
## GHI ĐÈ jungle.tscn: mọi chỉnh tay trong scene sẽ mất.


func _run() -> void:
	var err := JungleBuilder.new().build()
	if err == OK:
		EditorInterface.get_resource_filesystem().scan()
		EditorInterface.open_scene_from_path(JungleBuilder.OUTPUT)
