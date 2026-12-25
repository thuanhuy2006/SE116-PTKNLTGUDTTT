@tool
class_name EndlessStageRow
extends Resource

## Một dòng của bảng Giai đoạn trong file cân bằng Vô Tận (dòng 1 = Giai đoạn 1).
## Số nhân (×) tính so với quái / Boss gốc.

## Máu quái thường × (nhân thêm hệ số của từng trận).
@export var enemy_hp: float = 1.0
## Sát thương quái thường ×.
@export var enemy_dmg: float = 1.0
## Tốc độ chạy / đánh của quái ×.
@export var enemy_speed: float = 1.0
## Máu Boss ×.
@export var boss_hp: float = 1.0
## Sát thương Boss ×.
@export var boss_dmg: float = 1.0
## Lương cơ bản mỗi trận thường (Vàng).
@export var round_reward: int = 5
## Lương cơ bản khi hạ Boss (Vàng).
@export var boss_reward: int = 12
## Thêm bao nhiêu quái vào mỗi trận (cộng vào số quái gốc của trận).
@export var extra_enemies: int = 0
## Thêm bao nhiêu tinh anh ở những trận vốn có tinh anh.
@export var extra_elites: int = 0
