@tool
class_name EndlessRoundRow
extends Resource

## Một dòng của bảng trận trong file cân bằng Vô Tận: dòng 1–4 = trận thường, dòng 5 = trận Boss.

## Số quái gốc của trận (cộng thêm "Thêm quái" của Giai đoạn). Trận Boss bỏ qua.
@export var wave_size: int = 6
## Tỉ lệ quái nhỏ (0–1); phần còn lại là quái vừa. Trận Boss bỏ qua.
@export_range(0.0, 1.0, 0.01) var small_ratio: float = 0.7
## Số tinh anh gốc của trận (0 = không có, khi đó "Thêm tinh anh" của Giai đoạn cũng không cộng).
@export var elites: int = 0
## Chia quái thành từng đợt nhỏ (mỗi đợt "Quái mỗi đợt nhỏ" con).
@export var sub_waves: bool = false
## Thời gian chuẩn (giây): đánh lâu hơn thì quái mạnh dần theo Đồng hồ.
@export var par_time: float = 45.0
## Máu quái × riêng của trận này (nhân với máu × của Giai đoạn).
@export var enemy_hp: float = 1.0
