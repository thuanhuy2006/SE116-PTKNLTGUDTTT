@tool
extends EditorScript

## Sinh các kiểu cây mới (keo xòe, thông tầng, cây hoa, cây thu) từ khuôn cây của nhóm –
## xem tools/tree_variant_builder.gd – và cổ thụ (thân xoắn có hốc, trụi lá, rêu rủ – tools/gnarled_tree_builder.gd). Cách chạy: File → Run (Ctrl+Shift+X).


func _run() -> void:
	if TreeVariantBuilder.build_all() == OK and GnarledTreeBuilder.build() == OK:
		EditorInterface.get_resource_filesystem().scan()
