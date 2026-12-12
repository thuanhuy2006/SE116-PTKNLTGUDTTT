class_name RailLayout
extends Resource

## Bố cục một bàn ray đẩy bóng (12/2026). `PuzzleRailManager.layout` có giá trị → đọc bố cục từ đây thay cho 3 bàn
## viết cứng trong code. Ô 2 m, ô (0, 0) ở gốc node; x tăng về Đông, y tăng về Nam (+Z).
## Chuỗi ray là các điểm góc (đường gấp khúc thẳng hàng): (5,1)→(1,1)→(1,3) = đi Tây 4 ô rồi xuống Nam 2 ô.

@export var grid_size := Vector2i(7, 5)
@export var start_cell := Vector2i.ZERO
@export var goal_cell := Vector2i.ZERO
@export var stations: Array[Vector2i] = []
## Ô trụ xoay ray. (-1, -1) = bàn không có trụ (không đổi hướng ray được).
@export var totem_cell := Vector2i(-1, -1)
## Ô bệ đặt lại. (-1, -1) = cạnh ô xuất phát như bàn cũ (+2,5 m về Đông).
@export var reset_cell := Vector2i(-1, -1)
## Ray luôn nối
@export var fixed_chains: Array[PackedVector2Array] = []
## Ray chỉ nối khi trụ ở màu cam
@export var orange_chains: Array[PackedVector2Array] = []
## Ray chỉ nối khi trụ ở màu tím
@export var purple_chains: Array[PackedVector2Array] = []
@export var start_orange := true
@export var inactive_color := Color(0.76, 0.22, 0.96)
## Trụ xoay thứ 2 (12/2026): đổi cụm ray riêng của nó, độc lập với trụ 1. (-1, -1) = không có.
@export var totem2_cell := Vector2i(-1, -1)
## Ray chỉ nối khi trụ 2 ở màu cam / tím
@export var orange2_chains: Array[PackedVector2Array] = []
@export var purple2_chains: Array[PackedVector2Array] = []
@export var start_orange2 := true
## Đích phụ (bệ đỏ nhỏ): cầu dừng ở đó như ở trạm và bật nguồn riêng (vd. mở rương), đẩy đi tiếp được.
## Bàn có đích phụ thì đích chính cũng không giữ cầu lại – đi qua lại giữa các đích theo thứ tự nào cũng được.
@export var side_goals: Array[Vector2i] = []


func has_totem() -> bool:
	return totem_cell.x >= 0 and totem_cell.y >= 0


func has_totem2() -> bool:
	return totem2_cell.x >= 0 and totem2_cell.y >= 0


## Tách chuỗi điểm góc thành từng cặp ô kề nhau
static func expand_chain(chain: PackedVector2Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if chain.is_empty():
		return out
	var cur := Vector2i(chain[0])
	out.append(cur)
	for i in range(1, chain.size()):
		var target := Vector2i(chain[i])
		var step := Vector2i(signi(target.x - cur.x), signi(target.y - cur.y))
		if step.x != 0 and step.y != 0:
			push_error("RailLayout: đoạn ray chéo %s → %s" % [cur, target])
			return out
		while cur != target:
			cur += step
			out.append(cur)
	return out
