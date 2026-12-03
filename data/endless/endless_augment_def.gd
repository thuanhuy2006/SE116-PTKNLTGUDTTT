extends Resource

## Định nghĩa 1 Lõi Công Nghệ của Chế độ Vô Tận (GDD Endless mục 6).
## Bể: STANDARD (GĐ 1–4), ADVANCED (GĐ 5+), INFINITE (dự phòng GĐ 9+ khi hai bể kia đã cạn).
## `stackable` = có thể chọn nhiều lần (Lõi Vô Tận, Lõi Triệu hồi Echo tới khi đủ 4 Echo).

enum Pool { STANDARD, ADVANCED, INFINITE }

@export var id: String = ""
@export var display_name: String = ""
@export var pool: int = Pool.STANDARD
## Nhóm: economy, combat, echo_summon, mutation, infinite.
@export var category: String = ""
@export var effect_id: String = ""
@export var effect_params: Dictionary = {}
@export var stackable: bool = false
@export_multiline var description: String = ""
