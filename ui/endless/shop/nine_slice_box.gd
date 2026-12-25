extends StyleBox

## Khung co giãn 9 ô có tỉ lệ: StyleBoxTexture vẽ góc đúng cỡ điểm ảnh của hình nên màn nhỏ thì góc phình to,
## khung co lại. Ở đây cả khung được vẽ trong hệ trục đã thu nhỏ `scale`, góc luôn đúng cỡ thiết kế.

var texture: Texture2D
var region: Rect2
var margin := 0.0 # điểm ảnh trong hình
var spill := 0.0 # phần bóng tràn ra ngoài khung (điểm ảnh trên màn hình)
var scale := 1.0
var tint := Color.WHITE


func _draw(item: RID, rect: Rect2) -> void:
	var r := rect.grow(spill)
	var m := Vector2.ONE * minf(margin, minf(r.size.x, r.size.y) * 0.5 / scale)
	RenderingServer.canvas_item_add_set_transform(item, Transform2D(0.0, Vector2(scale, scale), 0.0, r.position))
	RenderingServer.canvas_item_add_nine_patch(item, Rect2(Vector2.ZERO, r.size / scale), region, texture.get_rid(), m, m,
		RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, tint)
	RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)
