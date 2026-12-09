extends Resource

## Thẻ Chỉ số cơ bản của Cửa hàng Endless (GDD Endless 4.3.A): 7 loại × 4 phẩm chất.
## values: stat_key -> [Trắng, Xanh, Tím, Vàng]; costs: giá theo phẩm chất (3 / 5 / 8 / 12 Vàng).

@export var id: String = ""
@export var display_name: String = ""
@export var values: Dictionary = {}
@export var costs: PackedInt32Array = PackedInt32Array([3, 5, 8, 12])
@export_multiline var description: String = ""


## Chỉ số cộng thêm của thẻ ở phẩm chất `rarity` (stat_key -> giá trị).
func stats_for(rarity: int) -> Dictionary:
	var out := {}
	for key in values:
		var arr: Array = values[key]
		out[key] = arr[clampi(rarity, 0, arr.size() - 1)]
	return out


func cost_for(rarity: int) -> int:
	return costs[clampi(rarity, 0, costs.size() - 1)]
