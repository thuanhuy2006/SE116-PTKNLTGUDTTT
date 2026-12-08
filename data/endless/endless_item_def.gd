extends Resource

## Định nghĩa 1 Trang bị hoàn chỉnh của Chế độ Vô Tận (GDD Endless 4.3.B).
## Dữ liệu thuần, không logic. `base_stats` và `effect_params` là giá trị ở 1★; tham số hiệu ứng
## dạng mảng 3 phần tử là giá trị ở 1★ / 2★ / 3★ (EndlessCombatModifier đọc ở TICKET-02).
## Không khai báo class_name: nạp bằng preload / load để chạy CLI --headless --script ổn định.

enum Rarity { COMMON, RARE, EPIC, LEGENDARY }

@export var id: String = ""
@export var display_name: String = ""
## Rarity: 0 Thường (Trắng), 1 Hiếm (Xanh), 2 Sử Thi (Tím), 3 Huyền Thoại (Vàng).
@export var rarity: int = Rarity.COMMON
## Giá mua bản 1★ (3 / 5 / 8 / 12 Vàng theo phẩm chất).
@export var cost: int = 3
## Chỉ số nền 1★: max_hp, atk_pct, atk_speed_pct, move_speed_pct, crit_rate, crit_dmg...
@export var base_stats: Dictionary = {}
@export var effect_id: String = ""
@export var effect_params: Dictionary = {}
@export_multiline var description: String = ""
