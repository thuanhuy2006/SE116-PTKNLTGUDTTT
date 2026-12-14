class_name ForestTerrainData
extends Resource

## Dữ liệu địa hình lưới mịn cho ForestTerrain (do tools/forest_v2_builder.gd sinh ra, lưu .res nhị phân).
## Lưới đỉnh `width` × `depth`, cách nhau `spacing` m; đỉnh (0, 0) ở `origin` (x, z thế giới).

@export var origin := Vector2.ZERO
@export var spacing := 0.5
@export var width := 0
@export var depth := 0
## Độ cao mặt đất (m) của từng đỉnh, theo hàng (z) rồi cột (x). NAN = lỗ: không có địa hình (map Núi bỏ phần
## không bao giờ lên hình) – ForestTerrain không dựng mesh / va chạm ô có đỉnh NAN, `height_at` ở đó trả về NAN
@export var heights := PackedFloat32Array()
## Bản đồ trộn lớp nền, 3 byte / đỉnh: R đất lộ, G lá khô, B rêu
@export var splat := PackedByteArray()
## Dữ liệu va chạm vuông đã chia spacing + đệm NaN (HeightMapShape3D) dựng sẵn để đỡ tính lúc vào màn
@export var collision_size := 0
@export var collision_heights := PackedFloat32Array()


func index(i: int, j: int) -> int:
	return j * width + i


## Độ cao tại điểm thế giới (nội suy song tuyến)
func height_at(x: float, z: float) -> float:
	var fx := clampf((x - origin.x) / spacing, 0.0, width - 1.001)
	var fz := clampf((z - origin.y) / spacing, 0.0, depth - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var a := heights[index(i, j)]
	var b := heights[index(i + 1, j)]
	var c := heights[index(i, j + 1)]
	var d := heights[index(i + 1, j + 1)]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)
