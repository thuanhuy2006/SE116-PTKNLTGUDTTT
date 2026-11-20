@tool
extends EditorScript

## Dựng model đống lá khô (khu ẩn H1 – Quạt) ra assets/models/jungle/leaf_pile/leaf_pile.tscn – xem tools/leaf_pile_builder.gd.
## Chạy: mở file này trong Script Editor → File → Run (Ctrl+Shift+X).

func _run() -> void:
	var err := LeafPileBuilder.new().build()
	print("Đống lá: ", "xong" if err == OK else "lỗi %d" % err)
