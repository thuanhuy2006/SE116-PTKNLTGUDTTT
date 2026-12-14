extends Control

## Lưới phủ kín ô Control (UV 0..1, 24 × 12 ô) cho hiệu ứng màn hình tính ở ĐỈNH rồi nội suy – điểm ảnh chỉ việc lấy màu
## (`screen_vfx_overlay_lite.gdshader` trên điện thoại). Mesh dùng chung.

const COLS := 24
const ROWS := 12

static var _mesh: ArrayMesh = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_mesh(grid(), null, Transform2D(Vector2(size.x, 0.0), Vector2(0.0, size.y), Vector2.ZERO))


static func grid() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var v := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in ROWS + 1:
		for x in COLS + 1:
			v.append(Vector2(float(x) / COLS, float(y) / ROWS))
			if x < COLS and y < ROWS:
				var i := y * (COLS + 1) + x
				idx.append_array([i, i + 1, i + COLS + 2, i, i + COLS + 2, i + COLS + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = v
	arr[Mesh.ARRAY_INDEX] = idx
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _mesh
