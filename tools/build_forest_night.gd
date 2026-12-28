@tool
extends EditorScript

## Dựng map Rừng đêm: NỬA ĐẦU levels/forest/forest_night.tscn (bố cục tools/forest_night_layout.gd) và NỬA SAU
## levels/forest/forest_night_2.tscn (tools/forest_night_2_layout.gd). Cách dựng tools/forest_night_builder.gd, cơ chế / quái
## tools/forest_night_gameplay.gd. GHI ĐÈ scene – chỉnh tay phải ghi vào HAND_EDITS của bố cục trước.
## Cách chạy: mở file này trong Script Editor → File → Run (Ctrl+Shift+X). Chỉ dựng một nửa thì sửa `PARTS`.

const PARTS := [1, 2]


func _run() -> void:
	for part: int in PARTS:
		var bd := ForestNightBuilder.new(part)
		if bd.build() == OK:
			EditorInterface.get_resource_filesystem().scan()
			EditorInterface.open_scene_from_path(bd.L.OUTPUT)
