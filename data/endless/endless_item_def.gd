extends Resource

## Định nghĩa 1 Trang bị hoàn chỉnh của Chế độ Vô Tận (GDD Endless Redesign mục 5).
## `tags`: ["universal"] hoặc ["sword" | "fan" | "gun" | "hammer"]. Lắp tự do vào bất kỳ vũ khí / Echo nào,
## luôn nhận 100% base_stats; nội tại chuyên biệt theo vũ khí chỉ kích hoạt khi lắp đúng vũ khí trùng Tag.

enum Rarity { COMMON, RARE, EPIC, LEGENDARY }

@export var id: String = ""
@export var display_name: String = ""
## Rarity: 0 Thường (Trắng), 1 Hiếm (Xanh), 2 Sử Thi (Tím), 3 Huyền Thoại (Vàng).
@export var rarity: int = Rarity.COMMON
## Giá mua bản 1★ (3 / 5 / 8 / 12 Vàng theo phẩm chất).
@export var cost: int = 3
## Tag vũ khí: "universal" (Đa dụng), "sword", "fan", "gun", "hammer".
@export var tags: PackedStringArray = PackedStringArray(["universal"])
## Chỉ số nền 1★: max_hp, atk_pct, atk_speed_pct, move_speed_pct, crit_rate, crit_dmg...
@export var base_stats: Dictionary = {}
@export var effect_id: String = ""
@export var effect_params: Dictionary = {}
@export_multiline var description: String = ""
