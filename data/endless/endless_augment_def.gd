extends Resource

## Định nghĩa 1 Lõi Nâng Cấp của Chế độ Vô Tận (GDD Endless Redesign mục 6.1).
## Xuất hiện ở GĐ 1–3; mỗi Lõi mang `biome_frame` ("forest_swamp", "desert", "lava") để bọc khung thiên nhiên tương ứng.

enum Pool { STANDARD, ADVANCED, INFINITE }

@export var id: String = ""
@export var display_name: String = ""
@export var pool: int = Pool.STANDARD
## Nhóm: economy, combat.
@export var category: String = ""
## Khung viền thiên nhiên: "forest_swamp" (Sinh mệnh/Thể lực/Hồi phục), "desert" (Kinh tế/Vàng), "lava" (Sát thương/Đột biến).
@export var biome_frame: String = "forest_swamp"
@export var effect_id: String = ""
@export var effect_params: Dictionary = {}
@export var stackable: bool = false
@export_multiline var description: String = ""
