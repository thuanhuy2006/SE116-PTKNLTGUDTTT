extends Resource

## Định nghĩa 1 Echo Linh Ảnh của Chế độ Vô Tận (mở ở GĐ 4–6, tối đa 1 Chính tự tung chiêu + 2 Dự Bị [Bị động]).
## Không khai báo class_name: nạp bằng preload / load để chạy CLI --headless --script ổn định.

@export var id: String = ""
@export var display_name: String = ""
@export var weapon_hint: String = ""
@export var color: Color = Color(0.25, 0.95, 0.9)
@export var active_cooldown: float = 8.0
@export var active_params: Dictionary = {}
@export_multiline var active_description: String = ""
@export var passive_cooldown: float = 3.5
@export var passive_stats: Dictionary = {}
@export var passive_params: Dictionary = {}
@export_multiline var passive_description: String = ""
