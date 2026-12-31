@tool
class_name EnemyStats
extends Resource

## Thông số cân bằng của MỘT loại quái (GDD 9.4 – số liệu cân bằng để trong Resource).
## Mỗi loại quái có một file `res://data/enemies/<tên script>.tres` (ví dụ `rabbit.tres`, `desert_scorpion.tres`).
## Mở file trong Godot → chỉnh ở Inspector → lưu: MỌI con quái loại đó trong mọi màn dùng số mới
## (không cần sửa scene). Một con riêng lẻ muốn giữ số đặt tay trong scene thì tắt `use_type_stats` của con đó.
##
## Tốc độ tấn công = báo đòn + đánh + hồi sau đòn + chờ trước đòn kế. Muốn quái đánh chậm / nhanh hơn:
##   - chỉnh nhanh cả bộ: `attack_speed` (0,8 = chậm hơn 20%, 1,25 = nhanh hơn 25%);
##   - chỉnh từng khâu: `windup_time`, `recover_time`, `attack_cooldown` (giây, tính trước khi chia `attack_speed`).

## Tên hiển thị (chỉ để dễ nhận ra file, không đổi tên quái trong game)
@export var display_name := ""

@export_group("Sức chiến đấu")
## Máu (thang 100: 1 nhát kiếm cơ bản = 10)
@export var max_hp := 20.0
## Sát thương mỗi đòn lên Foxy (Foxy có 100 máu)
@export var damage := 5
## Tốc độ di chuyển (m/s)
@export var move_speed := 3.5

@export_group("Tốc độ tấn công")
## Hệ số tốc độ đánh tổng: mọi thời gian bên dưới được CHIA cho số này. 1 = đúng như bảng, < 1 = chậm hơn.
@export_range(0.25, 3.0, 0.05) var attack_speed := 1.0
## Thời gian báo đòn (giây) – dấu "!" + vòng / vệt đỏ. GDD: 0,4 – 1,0 s.
@export_range(0.1, 3.0, 0.05) var windup_time := 0.6
## Nhịp KHÓA (giây, nằm trong `windup_time`): quái chốt hướng / chốt chỗ đánh, đứng khựng, gồng mạnh rồi mới ra đòn – đây là
## lúc người chơi né. Luật chung: từ lúc khóa tới lúc trúng ≥ 0,45 s, nên thường đặt 0,3–0,4 (đòn còn mất ~0,1 s để tới nơi).
## 0 = kiểu cũ (khóa hướng 0,15 s cuối, không có nhịp khựng). KHÔNG chia cho `attack_speed`: đánh nhanh hơn vẫn né được.
@export_range(0.0, 1.0, 0.01) var lock_time := 0.0
## Thời gian đứng hồi sau đòn (giây) – lúc người chơi phản đòn.
@export_range(0.0, 5.0, 0.05) var recover_time := 1.0
## Chờ thêm bấy nhiêu giây trước khi được báo đòn tiếp (vẫn đuổi / vây trong lúc chờ).
@export_range(0.0, 10.0, 0.05) var attack_cooldown := 0.8

@export_group("Phát hiện")
## Thấy Foxy trong bán kính này (m) thì đuổi
@export var detect_radius := 7.0

@export_group("Kích thước")
## Phóng to cả con quái (hình + va chạm + vùng nhận đòn + tầm đánh). 0 = giữ `visual_scale` đặt trong scene / _init.
## Tinh anh còn nhân thêm `ForestEnemy.ELITE_SIZE_BOOST`. Mốc 12/2026: Foxy cao ~2,3 m, quái nhỏ ~1,2–1,6 m,
## quái vừa ~1,7–1,9 m, quái lớn ~2,7–3 m, tinh anh ~3,5–3,9 m.
@export_range(0.0, 4.0, 0.05) var size_scale := 0.0


## Thời gian thực tế trong game (đã chia attack_speed)
func real_windup() -> float:
	return windup_time / maxf(attack_speed, 0.01)

func real_recover() -> float:
	return recover_time / maxf(attack_speed, 0.01)

func real_cooldown() -> float:
	return attack_cooldown / maxf(attack_speed, 0.01)
