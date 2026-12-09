extends Resource

## Thanh Thiên Phú 5 mốc (0 → 5) của 1 vũ khí trong Chế độ Vô Tận (GDD Endless mục 5).
## tier_costs[i] = giá nâng từ mốc i lên i + 1 (4 / 6 / 8 / 10 / 14 Vàng).

@export var weapon: String = ""
@export var display_name: String = ""
@export var tier_costs: PackedInt32Array = PackedInt32Array([4, 6, 8, 10, 14])
## Phẩm chất hiển thị của thẻ Thiên Phú theo mốc sắp nâng (0 Trắng … 3 Vàng).
@export var tier_rarities: PackedInt32Array = PackedInt32Array([0, 1, 1, 2, 3])
@export var tier_names: PackedStringArray = PackedStringArray()
@export var tier_descriptions: PackedStringArray = PackedStringArray()


## Giá nâng từ mốc `current_level` lên mốc kế; -1 khi đã đạt 5/5.
func cost_for(current_level: int) -> int:
	if current_level < 0 or current_level >= tier_costs.size():
		return -1
	return tier_costs[current_level]
